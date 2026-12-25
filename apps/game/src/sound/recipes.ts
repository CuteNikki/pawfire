import { between } from '@campfire/shared';

import { owl } from './animals';
import {
  add,
  crackle,
  filter,
  finish,
  goAround,
  hit,
  noise,
  shape,
  silence,
  slide,
  swell,
  tone,
  type Curve,
  type Samples,
} from './dsp';
import { recordings } from './recordings';
import { drops, splash, stroke, wade } from './water';

export type Random = () => number;

/** What the player sets the volume of. */
export const SOUND_GROUPS = ['nature', 'world', 'menus', 'messages'] as const;
export type SoundGroup = (typeof SOUND_GROUPS)[number];

interface Sound {
  group: SoundGroup;
  /** How loud it is, from 0 to 1. */
  level: number;
  /** How many different ones there are, so it isn't always the very same. */
  variants?: number;
  /** How much higher or lower it may be every time, where 1 is an octave. */
  varies?: number;
  /** Whether it goes on for as long as it's needed. */
  loops?: boolean;
}
/** One for both ears, or one for each. */
interface Made extends Sound {
  make: (random: Random, variant: number) => Samples | [Samples, Samples];
}
/** For what's too hard to make. */
interface Recorded extends Sound {
  /** One for every variant. */
  files: readonly string[];
}

const { PI, sin } = Math;

/** What messages are made of. Nothing in the world has notes, so that they stand out from all of it. */
const NOTES = {
  e5: 659,
  g5: 784,
  a5: 880,
  b5: 988,
  cis6: 1109,
  d6: 1175,
  e6: 1319,
  fis6: 1480,
  g6: 1568,
};
const MESSAGES = [
  [NOTES.a5, NOTES.e6],
  [NOTES.b5, NOTES.e6],
  [NOTES.g5, NOTES.d6],
  [NOTES.a5, NOTES.d6],
];
const WHISPERS = [
  [NOTES.e6, NOTES.b5],
  [NOTES.d6, NOTES.a5],
];

/** A clear, soft note that fades to about a third every `decay` seconds. */
function note(pitch: number, decay: number) {
  const samples = tone(decay * 7, pitch, hit(0.005, decay));
  add(samples, tone(decay * 5, pitch * 2, hit(0.004, decay * 0.6)), 0, 0.3);
  return add(samples, tone(decay * 3, pitch * 3, hit(0.003, decay * 0.3)), 0, 0.14);
}
/** One note after the other, `apart` seconds, with the last one the loudest. */
function tune(apart: number, decay: number, pitches: readonly number[]) {
  const last = pitches.length - 1;
  const samples = silence(last * apart + decay * 7);
  pitches.forEach((pitch, i) => add(samples, note(pitch, decay), i * apart, i === last ? 1 : 0.8));
  return samples;
}

/** Something soft goes over fur, the loudest at `peak` of the way through it. */
const fur = (random: Random, seconds: number, pitch: number, peak: number) =>
  shape(filter(filter(noise(seconds, random), 'low', pitch), 'high', 220), swell(seconds, peak));

/** A small round pop, as of a finger out of a bottle: up if it ends higher, down if it ends lower. */
function pop(from: number, to: number, seconds: number) {
  const samples = tone(seconds * 7, slide(from, to, seconds * 1.4), hit(0.003, seconds));
  return filter(samples, 'low', 2200);
}
/** Like a bubble that comes up in something soft: glides from one pitch to another, and swells on its way. */
function bloop(from: number, to: number, seconds: number) {
  const glide = (time: number) => from + (to - from) * (time / seconds) ** 0.7;
  const round = (time: number) => Math.max(0, sin((PI * time) / seconds)) ** 0.8;
  return add(
    tone(seconds, glide, round),
    tone(seconds, (time) => glide(time) * 2, round),
    0,
    0.18,
  );
}
/** Two of them, `apart` seconds, the second one a bit louder. */
function twice(apart: number, first: Parameters<typeof pop>, second: Parameters<typeof pop>) {
  const samples = silence(apart + second[2] * 7);
  return add(add(samples, pop(...first), 0, 0.75), pop(...second), apart);
}
const thud = (pitch: number, seconds: number) =>
  tone(seconds * 5, slide(pitch * 1.6, pitch, 0.03), hit(0.004, seconds));

/** A step on something soft: what's pushed aside, what cracks in it, and the weight on it. */
interface Step {
  push: { at: number; q: number; attack: number; decay: number; volume: number };
  cracks?: { at: number; count: number; volume: number };
  weight: number;
}
function step(random: Random, { push, cracks, weight }: Step) {
  const seconds = push.attack + push.decay * 5;
  const samples = shape(
    filter(noise(seconds, random), 'band', push.at * between(random, 0.85, 1.15), push.q),
    hit(push.attack, push.decay),
  );
  for (let i = 0; i < samples.length; i++) samples[i]! *= push.volume * 3;
  if (cracks) {
    const spread = swell(seconds, 0.25);
    const all = crackle(seconds, random, cracks.count, 0.0018, spread);
    add(samples, filter(all, 'band', cracks.at * between(random, 0.8, 1.2), 0.5), 0, cracks.volume * 3);
  }
  return add(samples, thud(between(random, 78, 96), 0.028), 0, weight);
}

/** Fabric rubs over fabric: it catches and lets go all the time, so it's rough and uneven, and never a whoosh. */
function rub(random: Random, seconds: number) {
  const samples = filter(filter(noise(seconds, random), 'band', between(random, 1100, 1500), 0.5), 'low', 3000);
  // How hard it rubs jumps around about 60 times a second
  const grip: number[] = Array.from({ length: Math.ceil(seconds * 60) + 2 }, () => random() ** 2.2);
  return shape(samples, (time) => {
    const at = Math.floor(time * 60);
    const part = time * 60 - at;
    const rough = (grip[at] ?? 0) * (1 - part) + (grip[at + 1] ?? 0) * part;
    return rough * Math.min(1, time / 0.006) * (1 - time / seconds) ** 0.7;
  });
}

/** A bird takes off: every beat of its wings claps down on the air and rustles back up, quick at first, and then it's gone. */
function flutter(random: Random) {
  const seconds = 1.15;
  const samples = silence(seconds);
  let time = 0.01;
  for (let beat = 0; time < seconds - 0.12; beat++) {
    const volume = Math.exp(-time / 0.42) * between(random, 0.75, 1);
    const every = (0.072 + time * 0.022) * between(random, 0.93, 1.07);
    // Air under the wing: deep, and over in no time
    const air = filter(noise(0.09, random), 'low', slide(1500, 380, 0.05), 0.9);
    add(samples, shape(air, hit(0.007, 0.014)), time, volume * 1.5);
    add(samples, thud(between(random, 105, 130), 0.011), time, volume * 0.5);
    // Feathers rattle against each other, and a little less on the way up
    const feathers = (loud: number, at: number) => {
      const rattle = crackle(0.05, random, 46, 0.0012, swell(0.045, 0.3));
      add(samples, filter(rattle, 'band', between(random, 2300, 3300), 0.6), at, volume * loud);
    };
    feathers(1.5, time + 0.004);
    const up = filter(noise(0.05, random), 'band', between(random, 1300, 1800), 0.8);
    add(samples, shape(up, swell(0.04, 0.6)), time + every * 0.5, volume * 0.5);
    feathers(0.6, time + every * 0.5);
    time += every;
  }
  return samples;
}

/** A step on a blanket: a dull pat, and the fabric shifts a little under it. */
function padded(random: Random) {
  const samples = silence(0.24);
  const pat = filter(filter(noise(0.16, random), 'low', between(random, 420, 560)), 'low', 900);
  add(samples, shape(pat, hit(0.005, 0.022)), 0, 4);
  add(samples, thud(between(random, 66, 78), 0.024), 0, 0.5);
  return add(samples, rub(random, between(random, 0.08, 0.13)), between(random, 0.03, 0.05), 0.9);
}

/** What a hard ground adds to a paw's tap: how high, how clearly it rings, from 1 for not at all, and how loud. */
type Mode = readonly [pitch: number, rings: number, volume: number];
/** A paw on something hard: a dull tap that the ground colors, without any clear note in it, or it would sound hollow. */
function tap(random: Random, modes: readonly Mode[], weight: number) {
  const seconds = 0.2;
  const samples = silence(seconds);
  const touch = shape(noise(seconds, random), hit(0.0025, 0.009));
  const higher = between(random, 0.88, 1.12);
  for (const [pitch, rings, volume] of modes) {
    const at = pitch * higher * between(random, 0.94, 1.06);
    // The narrower it is, the less of the tap comes through
    add(samples, filter(touch.slice(), 'band', at, rings), 0, volume * Math.sqrt(rings * (2000 / at)));
  }
  add(samples, thud(between(random, 88, 104), 0.016), 0, weight);
  // The other toes, and the fur
  add(samples, shape(filter(noise(0.07, random), 'low', 1800), hit(0.004, 0.012)), between(random, 0.018, 0.032), 0.18);
  return samples;
}

/** Wood cracks open in a fire: a dull pop, sometimes with a few smaller ones right after it. */
function pops(seconds: number, random: Random, count: number) {
  const samples = silence(seconds);
  for (let i = 0; i < count; i++) {
    const start = random() * (seconds - 0.3);
    const volume = 0.12 + 0.88 * random() ** 4;
    const more = random() < 0.3 ? 2 + Math.floor(random() * 3) : 0;
    for (let k = 0; k <= more; k++) {
      const pitch = between(random, 260, 900);
      const fades = between(random, 0.004, 0.011);
      const pop = tone(fades * 6, slide(pitch * 1.5, pitch, fades), hit(0.0012, fades));
      add(pop, shape(filter(noise(fades * 6, random), 'low', pitch * 2.6), hit(0.0012, fades * 0.6)), 0, 0.9);
      add(samples, pop, start + k * between(random, 0.02, 0.06), volume * 0.6 ** k);
    }
  }
  return samples;
}

/** A step on dry grass: many blades bend and brush by, light and high. */
function grassy(random: Random) {
  const samples = silence(0.3);
  // It rolls from the heel to the toes
  for (const [start, volume] of [
    [0, 1],
    [between(random, 0.07, 0.1), 0.7],
  ] as const)
    for (let i = 0; i < 26; i++) {
      const length = between(random, 0.012, 0.04);
      const blade = filter(noise(length, random), 'band', between(random, 2400, 5600), 1);
      add(samples, shape(blade, swell(length, 0.3)), start + random() ** 1.5 * 0.1, volume * between(random, 0.15, 1));
    }
  return add(samples, thud(88, 0.018), 0.01, 0.3);
}

/** Something that swings through the air. */
const swish = (random: Random, seconds: number, pitch: Curve, peak: number) =>
  shape(filter(noise(seconds, random), 'band', pitch, 0.9), swell(seconds, peak));

const both = (make: () => Samples): [Samples, Samples] => [make(), make()];

/** Goes up and down a whole number of times in `seconds`, so that it can start over. */
const wave =
  (seconds: number, times: number, shift = 0): Curve =>
  (time) =>
    0.5 + 0.5 * sin(2 * PI * ((time / seconds) * times + shift));

/** Wind out of several bands of noise, each around a pitch that rises with the gusts, the narrower the more it howls. */
function howling(
  seconds: number,
  random: Random,
  gusts: Curve,
  bands: readonly { from: number; rises: number; narrow: number; loud: number }[],
) {
  const samples = silence(seconds);
  for (const [i, { from, rises, narrow, loud }] of bands.entries()) {
    // Each gets the gust a moment after the one before
    const blows: Curve = (time) => gusts(time - i * 0.8);
    const band = filter(noise(seconds, random), 'band', (time) => from + rises * blows(time), narrow);
    // Narrow ones let less through
    add(
      samples,
      shape(band, (time) => 0.15 + 0.85 * blows(time) ** 2),
      0,
      loud * Math.sqrt(narrow),
    );
  }
  return goAround(samples, 1);
}

/** Three kinds of birds sing: a whistle that falls, a trill, and two notes. */
function song(random: Random, variant: number) {
  const pitch = between(random, 2500, 3500);
  const samples = silence(1.3);
  const sing = (start: number, from: number, to: number, seconds: number, volume = 1) => {
    const flutter = between(random, 18, 32);
    const slides = slide(from, to, seconds);
    const note = tone(
      seconds,
      (time) => slides(time) * (1 + 0.012 * sin(2 * PI * flutter * time)),
      swell(seconds, 0.35),
    );
    add(samples, note, start, volume);
  };
  if (variant % 3 === 0) {
    const count = 2 + Math.floor(random() * 3);
    for (let i = 0; i < count; i++) sing(i * 0.17, pitch * 1.35, pitch * 0.9, 0.12, 1 - i * 0.15);
  } else if (variant % 3 === 1) {
    for (let i = 0; i < 9; i++) sing(i * 0.062, pitch * (i % 2 ? 1.12 : 1), pitch * (i % 2 ? 1.02 : 1.1), 0.05, 0.8);
  } else {
    sing(0, pitch * 1.18, pitch * 1.14, 0.24);
    sing(0.3, pitch * 0.96, pitch * 0.94, 0.34, 0.9);
  }
  return samples;
}

/** Chirps of a few crickets, each at its own pitch and pace. */
function crickets(random: Random, seconds: number) {
  const samples = silence(seconds);
  for (let one = 0; one < 3; one++) {
    const [pitch, volume] = [between(random, 3700, 4700), between(random, 0.35, 1)];
    // A whole number of chirps, so the last one is as far from the first as any other
    const chirps = Math.round(seconds / between(random, 0.7, 1.15));
    for (let i = 0; i < chirps; i++) {
      const start = ((i + between(random, 0.1, 0.25)) / chirps) * seconds;
      for (let pulse = 0; pulse < 3; pulse++)
        add(samples, tone(0.034, pitch, swell(0.034)), start + pulse * 0.044, volume * (0.7 + pulse * 0.15));
    }
  }
  return samples;
}

/** Steps on every kind of ground, and what the player's own feet are in. */
const STEPS = {
  dirt: {
    push: { at: 900, q: 0.5, attack: 0.007, decay: 0.026, volume: 0.6 },
    cracks: { at: 2400, count: 18, volume: 0.3 },
    weight: 0.5,
  },
  sand: { push: { at: 2100, q: 0.45, attack: 0.03, decay: 0.04, volume: 0.7 }, weight: 0.25 },
  wetSand: { push: { at: 700, q: 0.8, attack: 0.012, decay: 0.04, volume: 0.8 }, weight: 0.4 },
  snow: {
    push: { at: 1500, q: 0.6, attack: 0.03, decay: 0.035, volume: 0.28 },
    cracks: { at: 2000, count: 170, volume: 0.9 },
    weight: 0.25,
  },
} as const satisfies Record<string, Step>;
const stepsOn = (ground: keyof typeof STEPS, level: number): Made => ({
  group: 'world',
  level,
  variants: 5,
  varies: 0.12,
  make: (random) => step(random, STEPS[ground]),
});

const RECIPES = {
  // Menus
  click: { group: 'menus', level: 0.32, varies: 0.05, make: () => pop(330, 620, 0.028) },
  tick: { group: 'menus', level: 0.14, varies: 0.05, make: () => pop(620, 760, 0.009) },
  switchOn: { group: 'menus', level: 0.33, varies: 0.05, make: () => twice(0.07, [330, 520, 0.02], [480, 860, 0.026]) },
  switchOff: {
    group: 'menus',
    level: 0.29,
    varies: 0.05,
    make: () => twice(0.07, [480, 760, 0.02], [300, 430, 0.028]),
  },
  open: { group: 'menus', level: 0.33, varies: 0.05, make: () => twice(0.06, [260, 420, 0.03], [360, 700, 0.034]) },
  close: { group: 'menus', level: 0.29, varies: 0.05, make: () => twice(0.055, [520, 420, 0.026], [380, 240, 0.036]) },
  wrong: { group: 'menus', level: 0.32, varies: 0.05, make: () => twice(0.11, [230, 190, 0.034], [210, 160, 0.04]) },
  talkOn: { group: 'menus', level: 0.31, varies: 0.05, make: () => twice(0.045, [420, 640, 0.013], [620, 980, 0.018]) },
  talkOff: { group: 'menus', level: 0.26, varies: 0.05, make: () => twice(0.045, [620, 480, 0.013], [440, 320, 0.02]) },

  // Messages
  message: {
    group: 'messages',
    level: 0.38,
    variants: MESSAGES.length,
    make: (_, variant) => tune(0.085, 0.09, MESSAGES[variant] ?? []),
  },
  sent: { group: 'messages', level: 0.18, make: () => tune(0, 0.05, [NOTES.d6]) },
  whisper: {
    group: 'messages',
    level: 0.25,
    variants: WHISPERS.length,
    make: (_, variant) => tune(0.12, 0.12, WHISPERS[variant] ?? []),
  },
  partyMessage: { group: 'messages', level: 0.39, make: () => tune(0.07, 0.09, [NOTES.a5, NOTES.cis6, NOTES.e6]) },
  joined: { group: 'messages', level: 0.22, make: () => tune(0.11, 0.11, [NOTES.e5, NOTES.b5]) },
  left: { group: 'messages', level: 0.16, make: () => tune(0.11, 0.11, [NOTES.b5, NOTES.e5]) },
  asked: { group: 'messages', level: 0.38, make: () => tune(0.13, 0.12, [NOTES.b5, NOTES.b5, NOTES.fis6]) },
  friendly: { group: 'messages', level: 0.37, make: () => tune(0.085, 0.11, [NOTES.g5, NOTES.b5, NOTES.d6, NOTES.g6]) },

  // Feet and paws
  grass: { group: 'world', level: 0.2, variants: 6, varies: 0.14, make: grassy },
  dirt: stepsOn('dirt', 0.24),
  sand: stepsOn('sand', 0.2),
  wetSand: stepsOn('wetSand', 0.26),
  snow: stepsOn('snow', 0.26),
  tentFloor: { group: 'world', level: 0.24, variants: 5, varies: 0.12, make: padded },
  wood: {
    group: 'world',
    level: 0.27,
    variants: 6,
    varies: 0.1,
    make: (random) =>
      tap(
        random,
        [
          [240, 2.2, 0.9],
          [520, 3, 0.5],
          [1150, 2.5, 0.3],
        ],
        0.45,
      ),
  },
  stone: {
    group: 'world',
    level: 0.2,
    variants: 6,
    varies: 0.1,
    make: (random) =>
      tap(
        random,
        [
          [480, 1, 0.6],
          [1500, 1.2, 0.5],
          [3100, 1, 0.3],
        ],
        0.5,
      ),
  },
  wade: { group: 'world', level: 0.26, variants: 6, varies: 0.15, make: wade },
  swim: { group: 'world', level: 0.26, variants: 6, varies: 0.12, make: stroke },
  landing: {
    group: 'world',
    level: 0.4,
    variants: 3,
    varies: 0.15,
    make: (random) => add(thud(62, 0.05), shape(filter(noise(0.2, random), 'low', 700), hit(0.006, 0.035)), 0, 0.7),
  },
  jump: {
    group: 'world',
    level: 0.14,
    variants: 3,
    varies: 0.15,
    make: (random) =>
      add(
        swish(random, 0.2, slide(500, 1500, 0.16), 0.3),
        tone(0.16, slide(250, 470, 0.14), swell(0.16, 0.25)),
        0,
        0.3,
      ),
  },
  rustle: { group: 'world', level: 0.4, varies: 0.15, files: recordings('rustle', 6) },
  /** The one on a collar: a little ball that jumps around in it. */
  bell: { group: 'world', level: 0.27, varies: 0.06, files: recordings('bell', 5) },
  /** A single bite of something soft or of something crisp, and teeth that come together again after it. */
  munch: { group: 'world', level: 0.42, varies: 0.08, files: recordings('munch', 6) },
  crunch: { group: 'world', level: 0.42, varies: 0.08, files: recordings('crunch', 6) },
  chew: { group: 'world', level: 0.42, varies: 0.1, files: recordings('chew', 6) },
  /** Whatever someone wears, as they move. */
  clothes: {
    group: 'world',
    level: 0.16,
    variants: 5,
    varies: 0.12,
    make: (random) => {
      const samples = silence(0.5);
      let start = 0;
      for (const volume of [1, 0.55, 0.75]) {
        const seconds = between(random, 0.07, 0.15);
        add(samples, rub(random, seconds), start, volume);
        start += seconds * between(random, 0.7, 1.3);
      }
      return samples;
    },
  },
  /** A paw comes down on fur, or goes over it. */
  pat: {
    group: 'world',
    level: 0.2,
    variants: 6,
    varies: 0.1,
    make: (random) =>
      add(fur(random, between(random, 0.13, 0.17), 1000, 0.1), thud(between(random, 84, 98), 0.02), 0, 0.35),
  },
  stroke: {
    group: 'world',
    level: 0.16,
    variants: 6,
    varies: 0.1,
    make: (random) => fur(random, between(random, 0.33, 0.38), 1150, 0.42),
  },
  wings: { group: 'world', level: 0.34, variants: 6, varies: 0.12, make: flutter },

  // Water
  /** Someone jumps in where all of them gets wet, and where it is shallower. */
  splash: { group: 'world', level: 0.5, varies: 0.1, files: recordings('splash', 6) },
  splashShallow: { group: 'world', level: 0.5, varies: 0.1, files: recordings('splashShallow', 8) },
  /** Both feet slap into a puddle, which sprays to all sides and patters down, and one that steps in it. */
  puddle: { group: 'world', level: 0.5, varies: 0.08, files: recordings('puddle', 5) },
  splat: { group: 'world', level: 0.3, varies: 0.12, files: recordings('splat', 6) },
  /** As of a fish. */
  plop: { group: 'world', level: 0.42, varies: 0.12, files: recordings('plop', 8) },
  bobber: { group: 'world', level: 0.32, varies: 0.12, files: recordings('bobber', 8) },
  /** Something small tugs on the line, twice. */
  nibble: { group: 'world', level: 0.4, varies: 0.1, files: recordings('nibble', 10) },
  /** Line runs off the reel while something large pulls on it. */
  bite: { group: 'world', level: 0.5, varies: 0.08, files: recordings('bite', 8) },
  struggle: { group: 'world', level: 0.3, variants: 4, varies: 0.2, make: (random) => splash(random, 0.5, 0.7) },
  gurgle: {
    group: 'world',
    level: 0.4,
    variants: 3,
    varies: 0.1,
    make: (random) => add(drops(0.9, random, 13, [170, 460]), drops(0.9, random, 14, [600, 1400]), 0, 0.3),
  },
  shake: {
    group: 'world',
    level: 0.36,
    variants: 4,
    varies: 0.08,
    make: (random) => {
      const seconds = 1.2;
      const samples = silence(seconds + 0.3);
      const spray = silence(seconds + 0.3);
      // Wet fur and ears slap from one side to the other, the fastest in the middle, and get lighter as they dry
      for (let time = 0.02, side = 1; time < seconds; side = -side) {
        const part = time / seconds;
        const volume = swell(seconds, 0.35)(time) * between(random, 0.7, 1);
        const fur = filter(noise(0.12, random), 'low', (side > 0 ? 1500 : 1000) * (1 + part * 0.6));
        add(samples, shape(fur, hit(0.007, 0.018)), time, volume * 1.5);
        add(samples, thud(side > 0 ? 125 : 104, 0.02), time, volume * 0.5);
        const ears = filter(noise(0.05, random), 'band', between(random, 2600, 4200), 0.5);
        add(samples, shape(ears, hit(0.002, 0.007)), time + 0.012, volume * between(random, 0.5, 1.1));
        // Every time, water flies off
        add(spray, crackle(0.16, random, 70, 0.0016, hit(0.03, 0.045)), time + 0.01, volume);
        time += between(random, 0.93, 1.07) / (7.5 + 3.5 * swell(1, 0.45)(part));
      }
      add(samples, filter(spray, 'high', 2400), 0, 0.9);
      // And it patters down all around
      return add(samples, drops(seconds, random, 90, [900, 4200], swell(seconds, 0.55)), 0.15, 0.4);
    },
  },
  /** A soft bloop, up as a floatie goes on and down as it comes off. */
  floatie: {
    group: 'world',
    level: 0.08,
    variants: 4,
    varies: 0.08,
    make: (random) => bloop(between(random, 250, 270), between(random, 430, 460), 0.13),
  },
  floatieOff: {
    group: 'world',
    level: 0.08,
    variants: 4,
    varies: 0.08,
    make: (random) => bloop(between(random, 430, 460), between(random, 240, 260), 0.15),
  },

  // Fishing
  whip: { group: 'world', level: 0.26, varies: 0.1, files: recordings('whip', 6) },
  reel: { group: 'world', level: 0.6, varies: 0.08, files: recordings('reel', 4) },
  caught: { group: 'world', level: 0.7, varies: 0.04, files: recordings('caught', 8) },
  special: { group: 'world', level: 0.85, varies: 0.04, files: recordings('special', 5) },
  missed: { group: 'world', level: 0.6, varies: 0.04, files: recordings('missed', 5) },

  // Fire and light
  lantern: {
    group: 'world',
    level: 0.2,
    varies: 0.05,
    make: (random) =>
      add(
        add(silence(0.5), tone(0.05, 2700, hit(0.0008, 0.006))),
        swish(random, 0.35, slide(500, 1100, 0.3), 0.3),
        0.07,
        0.6,
      ),
  },
  torch: {
    group: 'world',
    level: 0.32,
    varies: 0.08,
    make: (random) => {
      const samples = shape(filter(noise(0.8, random), 'low', slide(350, 1500, 0.25)), swell(0.8, 0.22));
      return add(samples, pops(0.75, random, 7), 0.05, 0.5);
    },
  },
  out: {
    group: 'world',
    level: 0.16,
    varies: 0.08,
    make: (random) => shape(filter(noise(0.28, random), 'low', slide(1500, 350, 0.2)), hit(0.01, 0.06)),
  },
  flare: { group: 'world', level: 0.36, varies: 0.08, files: recordings('flare', 3) },
  fire: { group: 'world', level: 0.38, loops: true, files: recordings('fire') },
  /** A drop of rain that lands in the fire. */
  sizzle: { group: 'world', level: 0.42, varies: 0.14, files: recordings('sizzle', 12) },

  // Nature
  wind: {
    group: 'nature',
    level: 0.3,
    loops: true,
    make: (random) =>
      both(() => {
        const seconds = 15;
        const shift = random();
        const gusts: Curve = (time) => 0.6 * wave(seconds, 2, shift)(time) + 0.4 * wave(seconds, 5, shift * 3)(time);
        const samples = filter(noise(seconds, random), 'band', (time) => 230 + 260 * gusts(time), 0.7);
        return goAround(
          shape(filter(samples, 'low', 900), (time) => 0.35 + 0.65 * gusts(time)),
          1,
        );
      }),
  },
  /** Wind that roars, in gusts, and howls around everything it meets. */
  gale: {
    group: 'nature',
    level: 0.12,
    loops: true,
    make: (random) => {
      const seconds = 15;
      const shift = random();
      const gusts: Curve = (time) =>
        0.5 * wave(seconds, 2, shift)(time) +
        0.3 * wave(seconds, 3, shift * 5)(time) +
        0.2 * wave(seconds, 7, shift * 3)(time);
      return both(() =>
        howling(seconds, random, gusts, [
          // The roar, two howls that rise with every gust, and the hiss of leaves
          { from: 120, rises: 180, narrow: 0.6, loud: 1 },
          { from: 260, rises: 300, narrow: 3.2, loud: 1.1 },
          { from: 480, rises: 520, narrow: 5, loud: 0.55 },
          { from: 2200, rises: 900, narrow: 0.4, loud: 0.12 },
        ]),
      );
    },
  },
  /** What a blizzard has more than a storm: whistling, and snow that is swept along. */
  blizzard: {
    group: 'nature',
    level: 0.13,
    loops: true,
    make: (random) => {
      const seconds = 13;
      const shift = random();
      const gusts: Curve = (time) => 0.6 * wave(seconds, 2, shift)(time) + 0.4 * wave(seconds, 5, shift * 4)(time);
      return both(() =>
        howling(seconds, random, gusts, [
          { from: 620, rises: 480, narrow: 6, loud: 1 },
          { from: 1050, rises: 800, narrow: 9, loud: 0.45 },
          { from: 5200, rises: 1500, narrow: 0.6, loud: 0.4 },
        ]),
      );
    },
  },
  leaves: {
    group: 'nature',
    level: 0.09,
    loops: true,
    make: (random) =>
      both(() => {
        const seconds = 13;
        const shift = random();
        const samples = filter(noise(seconds, random), 'band', 3300, 0.35);
        return goAround(
          shape(
            samples,
            (time) => 0.12 + 0.88 * (wave(seconds, 2, shift)(time) * wave(seconds, 3, shift * 2)(time)) ** 1.5,
          ),
          1,
        );
      }),
  },
  /** All around, on leaves and grass. */
  rain: { group: 'nature', level: 0.65, loops: true, files: recordings('rain') },
  /** As it falls on the cloth. */
  rainOnTent: {
    group: 'nature',
    level: 0.34,
    loops: true,
    make: (random) =>
      both(() => {
        const seconds = 7;
        const samples = filter(filter(noise(seconds, random), 'high', 700), 'low', 6500);
        for (let i = 0; i < samples.length; i++) samples[i]! *= 0.2;
        return goAround(add(samples, filter(crackle(seconds, random, 2600, 0.0022), 'band', 2700, 0.4), 0, 1), 0.5);
      }),
  },
  waves: { group: 'nature', level: 0.15, loops: true, files: recordings('waves') },
  /** Big ones that break, in a storm. */
  surf: { group: 'nature', level: 0.17, loops: true, files: recordings('surf') },
  river: { group: 'nature', level: 0.14, loops: true, files: recordings('river') },
  crickets: {
    group: 'nature',
    level: 0.09,
    loops: true,
    make: (random) => both(() => crickets(random, 11)),
  },
  bee: { group: 'nature', level: 0.08, loops: true, files: recordings('bee') },
  grasshopper: {
    group: 'nature',
    level: 0.06,
    variants: 3,
    varies: 0.1,
    make: (random) => {
      const [seconds, rasps] = [between(random, 0.5, 0.9), between(random, 32, 42)];
      return shape(
        filter(noise(seconds, random), 'band', 6200, 3),
        (time) => sin(PI * rasps * time) ** 4 * swell(seconds, 0.4)(time),
      );
    },
  },
  bird: { group: 'nature', level: 0.16, variants: 9, varies: 0.12, make: song },
  gull: { group: 'nature', level: 0.08, varies: 0.06, files: recordings('gull', 4) },
  owl: { group: 'nature', level: 0.18, variants: 2, varies: 0.06, make: owl },
  /** Lightning that's close hits all at once, louder than anything else, and rolls away. */
  strike: { group: 'nature', level: 1.6, varies: 0.06, files: recordings('strike', 6) },
  /** From further away, where only the rumbling is left. */
  thunder: { group: 'nature', level: 0.9, varies: 0.1, files: recordings('thunder', 8) },
} as const satisfies Record<string, Made | Recorded>;

export type SoundName = keyof typeof RECIPES;
export const SOUND_NAMES = Object.keys(RECIPES) as SoundName[];
export const recipeOf = (name: SoundName): Made | Recorded => RECIPES[name];
/** The files of a sound, or null for one that has to be made. */
export const filesOf = (name: SoundName) => {
  const recipe = recipeOf(name);
  return 'files' in recipe ? recipe.files : null;
};

/** Makes one of the variants of a sound, for one ear or both. */
export function cook(name: SoundName, variant: number, random: Random): Samples[] {
  const recipe = recipeOf(name);
  if (!('make' in recipe)) return [];
  const { make, loops } = recipe;
  const made = make(random, variant);
  return (Array.isArray(made) ? made : [made]).map((samples) => finish(samples, loops));
}
