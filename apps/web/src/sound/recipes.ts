import { between } from '@campfire/shared';

import {
  add,
  crackle,
  fill,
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
import { drops, plunk, rush, splash, stroke, wade } from './water';

export type Random = () => number;

/** What the player sets the volume of. */
export const SOUND_GROUPS = ['nature', 'world', 'menus', 'messages'] as const;
export type SoundGroup = (typeof SOUND_GROUPS)[number];

/** How to make a sound out of nothing. Every one of them is made anew on every device, so there's nothing to load. */
interface Recipe {
  group: SoundGroup;
  /** How loud it is, from 0 to 1. */
  level: number;
  /** How many different ones there are, so it isn't always the very same. */
  variants?: number;
  /** How much higher or lower it may be every time, where 1 is an octave. */
  varies?: number;
  /** Whether it goes on for as long as it's needed. */
  loops?: boolean;
  /** One for both ears, or one for each. */
  make: (random: Random, variant: number) => Samples | [Samples, Samples];
}

const { PI, sin } = Math;

/** The notes everything with a tune is made of, which always sound well together. */
const NOTES = { g4: 392, c5: 523.25, d5: 587.33, e5: 659.25, g5: 783.99, a5: 880, c6: 1046.5, e6: 1318.5, g6: 1568 };

/** A knock on wood that rings, as of a marimba. */
function wood(note: number, rings = 0.16) {
  const samples = tone(rings * 5, note, hit(0.002, rings));
  add(samples, tone(rings * 2, note * 3.93, hit(0.001, rings * 0.28)), 0, 0.24);
  return add(samples, tone(0.08, note * 9.2, hit(0.0005, 0.012)), 0, 0.05);
}
function bell(note: number, rings = 0.45) {
  const samples = tone(rings * 4, note, hit(0.002, rings));
  add(samples, tone(rings * 3, note * 2.005, hit(0.001, rings * 0.6)), 0, 0.35);
  return add(samples, tone(rings * 2, note * 3.01, hit(0.001, rings * 0.35)), 0, 0.16);
}
/** One after the other, `apart` seconds. */
function tune(notes: readonly number[], apart: number, play: (note: number) => Samples) {
  const played = notes.map(play);
  const samples = silence((notes.length - 1) * apart + Math.max(...played.map(({ length }) => length)) / 32_000);
  played.forEach((note, i) => add(samples, note, i * apart, i === notes.length - 1 ? 1 : 0.8));
  return samples;
}

/** A bubble on its way up: the higher it ends, the smaller it is. */
function bubble(from: number, to: number, seconds: number) {
  const samples = tone(seconds * 2.4, slide(from, to, seconds), hit(0.006, seconds * 0.5));
  // Or it would be gone on small speakers
  return add(samples, tone(seconds, slide(from * 2, to * 2, seconds), hit(0.004, seconds * 0.25)), 0, 0.14);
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

/** A step on a blanket: the weight sinks in, and the fabric gives way with a soft brush. */
function padded(random: Random) {
  const seconds = 0.26;
  const samples = filter(filter(noise(seconds, random), 'low', between(random, 300, 380)), 'low', 520);
  shape(samples, swell(seconds, 0.25));
  for (let i = 0; i < samples.length; i++) samples[i]! *= 5;
  add(samples, shape(filter(noise(seconds, random), 'low', 1100), swell(seconds, 0.45)), 0, 0.22);
  return add(samples, tone(0.2, between(random, 62, 72), swell(0.2, 0.2)), 0, 0.45);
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

/** Leaves brush past each other: every one is a soft little stroke, never a click, or they'd sound like plastic. */
function leaves(random: Random, seconds: number, count: number, density: Curve) {
  const samples = silence(seconds + 0.1);
  for (let i = 0; i < count; i++) {
    const start = random() * seconds;
    const length = between(random, 0.025, 0.09);
    const one = filter(noise(length, random), 'band', between(random, 600, 2300), 0.8);
    add(samples, shape(one, swell(length, 0.35)), start, density(start) * between(random, 0.2, 1));
  }
  return filter(samples, 'low', 3200);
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
const stepsOn = (ground: keyof typeof STEPS, level: number): Recipe => ({
  group: 'world',
  level,
  variants: 5,
  varies: 0.12,
  make: (random) => step(random, STEPS[ground]),
});

const RECIPES = {
  // Menus
  click: { group: 'menus', level: 0.3, make: () => wood(NOTES.d5, 0.035) },
  tick: { group: 'menus', level: 0.12, make: () => wood(NOTES.a5, 0.014) },
  switchOn: { group: 'menus', level: 0.28, make: () => tune([NOTES.d5, NOTES.a5], 0.055, (note) => wood(note, 0.04)) },
  switchOff: { group: 'menus', level: 0.28, make: () => tune([NOTES.a5, NOTES.d5], 0.055, (note) => wood(note, 0.04)) },
  open: { group: 'menus', level: 0.26, make: () => tune([NOTES.g4, NOTES.d5], 0.05, (note) => wood(note, 0.07)) },
  close: { group: 'menus', level: 0.22, make: () => tune([NOTES.d5, NOTES.g4], 0.05, (note) => wood(note, 0.06)) },
  wrong: { group: 'menus', level: 0.35, make: () => tune([233, 196], 0.12, (note) => wood(note, 0.1)) },
  talkOn: {
    group: 'menus',
    level: 0.16,
    make: () => tune([NOTES.e5, NOTES.a5], 0.05, (note) => tone(0.1, note, swell(0.1, 0.2))),
  },
  talkOff: {
    group: 'menus',
    level: 0.13,
    make: () => tune([NOTES.a5, NOTES.e5], 0.05, (note) => tone(0.1, note, swell(0.1, 0.2))),
  },

  // Messages
  message: {
    group: 'messages',
    level: 0.5,
    make: () => add(add(silence(0.4), bubble(430, 900, 0.1)), bubble(640, 1280, 0.07), 0.085, 0.55),
  },
  sent: { group: 'messages', level: 0.32, make: () => bubble(340, 760, 0.085) },
  whisper: {
    group: 'messages',
    level: 0.42,
    make: (random) => {
      const samples = add(add(silence(0.6), bubble(300, 520, 0.12)), bubble(420, 720, 0.12), 0.15, 0.8);
      return add(samples, shape(filter(noise(0.4, random), 'band', 3400, 0.8), swell(0.4, 0.3)), 0, 0.18);
    },
  },
  partyMessage: {
    group: 'messages',
    level: 0.45,
    make: () => tune([NOTES.c5, NOTES.e5, NOTES.g5], 0.075, (note) => bubble(note * 0.72, note * 1.2, 0.08)),
  },
  joined: { group: 'messages', level: 0.3, make: () => tune([NOTES.g5, NOTES.c6], 0.11, (note) => wood(note)) },
  left: { group: 'messages', level: 0.24, make: () => tune([NOTES.e5, NOTES.c5], 0.13, (note) => wood(note)) },
  asked: {
    group: 'messages',
    level: 0.36,
    make: () => tune([NOTES.e5, NOTES.g5, NOTES.c6], 0.12, (note) => bell(note)),
  },
  friendly: {
    group: 'messages',
    level: 0.32,
    make: () => tune([NOTES.g5, NOTES.e6], 0.12, (note) => bell(note, 0.35)),
  },

  // Feet and paws
  grass: { group: 'world', level: 0.2, variants: 6, varies: 0.14, make: grassy },
  dirt: stepsOn('dirt', 0.24),
  sand: stepsOn('sand', 0.2),
  wetSand: stepsOn('wetSand', 0.26),
  snow: stepsOn('snow', 0.26),
  cloth: { group: 'world', level: 0.24, variants: 5, varies: 0.12, make: padded },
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
  rustle: {
    group: 'world',
    level: 0.26,
    variants: 6,
    varies: 0.2,
    make: (random) => {
      const seconds = between(random, 0.4, 0.6);
      // Twigs swing back once someone is through
      const twice: Curve = (time) => swell(seconds * 0.6, 0.4)(time) + 0.6 * swell(seconds, 0.75)(time);
      const samples = leaves(random, seconds, 60, twice);
      return add(samples, shape(filter(noise(seconds, random), 'low', 700), twice), 0, 0.35);
    },
  },
  /** The one on a collar: a little ball that jumps around in it. */
  bell: {
    group: 'world',
    level: 0.13,
    variants: 5,
    varies: 0.03,
    make: (random) => {
      const samples = silence(0.55);
      let start = 0;
      for (const volume of [1, 0.55, 0.35]) {
        for (const [part, rings, share] of [
          [1, 0.075, 1],
          [1.48, 0.05, 0.5],
          [2.11, 0.03, 0.22],
        ] as const)
          add(
            samples,
            tone(rings * 6, 2350 * part, hit(0.0012, rings)),
            start,
            volume * share * between(random, 0.7, 1),
          );
        start += between(random, 0.025, 0.065);
      }
      return samples;
    },
  },
  cloths: {
    group: 'world',
    level: 0.2,
    variants: 2,
    varies: 0.1,
    make: (random) => swish(random, 0.45, slide(700, 1300, 0.4), 0.3),
  },
  pat: {
    group: 'world',
    level: 0.24,
    variants: 4,
    varies: 0.12,
    make: (random) => add(thud(120, 0.03), shape(filter(noise(0.16, random), 'low', 900), hit(0.01, 0.03)), 0, 0.9),
  },
  wings: {
    group: 'world',
    level: 0.24,
    variants: 3,
    varies: 0.15,
    make: (random) => {
      const flaps = between(random, 13, 17);
      return shape(
        filter(noise(0.75, random), 'band', 1250, 0.7),
        (time) => Math.max(0, sin(2 * PI * flaps * time)) ** 2 * Math.exp(-time / 0.28),
      );
    },
  },

  // Water
  splash: { group: 'world', level: 0.5, variants: 4, varies: 0.12, make: (random) => splash(random, 1.3, 1) },
  /** As of a fish. */
  plop: {
    group: 'world',
    level: 0.36,
    variants: 4,
    varies: 0.15,
    make: (random) => add(splash(random, 0.6, 0.6), plunk(random, between(random, 300, 380)), 0.02, 0.9),
  },
  /** As of a bobber. */
  plunk: {
    group: 'world',
    level: 0.32,
    variants: 5,
    varies: 0.15,
    make: (random) => plunk(random, between(random, 400, 560)),
  },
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
    level: 0.34,
    variants: 3,
    varies: 0.08,
    make: (random) => {
      const seconds = 1.15;
      const samples = silence(seconds + 0.2);
      // Wet fur flaps from one side to the other, the fastest in the middle, and gets lighter as it dries
      for (let time = 0.02, side = 1; time < seconds; side = -side) {
        const part = time / seconds;
        const volume = swell(seconds, 0.35)(time) * between(random, 0.8, 1);
        const flap = filter(noise(0.13, random), 'low', (side > 0 ? 1050 : 760) * (1 + part * 0.6));
        add(samples, shape(flap, hit(0.014, 0.024)), time, volume * 1.5);
        add(samples, thud(side > 0 ? 125 : 104, 0.02), time, volume * 0.45);
        time += between(random, 0.95, 1.05) / (7.5 + 3.5 * swell(1, 0.45)(part));
      }
      // What flies off patters down all around
      const patter = drops(seconds, random, 90, [900, 3600], swell(seconds, 0.45));
      add(samples, patter, 0.1, 0.5);
      return add(samples, rush(random, seconds, 1700, swell(seconds, 0.35)), 0, 0.22);
    },
  },
  /** A ring full of air goes on or off: a hollow bounce, a rub, and only a hint of a squeak. */
  floatie: {
    group: 'world',
    level: 0.24,
    variants: 3,
    varies: 0.1,
    make: (random) => {
      const samples = silence(0.5);
      for (const [start, pitch, volume] of [
        [0.06, 172, 1],
        [0.2, 205, 0.5],
      ] as const) {
        add(samples, tone(0.3, slide(pitch * 1.35, pitch, 0.05), hit(0.006, 0.055)), start, volume);
        add(samples, tone(0.16, slide(pitch * 2.9, pitch * 2.2, 0.05), hit(0.004, 0.022)), start, volume * 0.35);
      }
      add(samples, swish(random, 0.28, slide(500, 1100, 0.2), 0.45), 0, 0.5);
      return add(samples, tone(0.09, slide(620, 800, 0.08), swell(0.09)), 0.1, 0.06);
    },
  },

  // Fishing
  whip: {
    group: 'world',
    level: 0.26,
    variants: 3,
    varies: 0.1,
    make: (random) => swish(random, 0.32, slide(500, 2900, 0.16), 0.45),
  },
  reel: {
    group: 'world',
    level: 0.24,
    variants: 3,
    varies: 0.05,
    make: (random) => {
      const seconds = 1.05;
      const samples = silence(seconds + 0.1);
      // The handle goes around, quick at first, and the ratchet inside clicks over its teeth
      const [turns, teeth] = [3.2, 11];
      const speed: Curve = (time) => (0.75 + 0.5 * swell(seconds, 0.4)(time)) * (time > seconds - 0.2 ? 0.7 : 1);
      for (let time = 0.01, tooth = 0; time < seconds; tooth++) {
        // Every pull on the handle is heard
        const push = 0.55 + 0.45 * sin((2 * PI * tooth) / teeth) ** 2;
        const higher = tooth % 2 ? 1.06 : 1;
        const click = tone(0.03, 1450 * higher, hit(0.0006, 0.0042));
        add(click, tone(0.02, 2650 * higher, hit(0.0005, 0.0024)), 0, 0.5);
        add(click, tone(0.05, 390 * higher, hit(0.001, 0.007)), 0, 0.75);
        add(samples, click, time, push * between(random, 0.8, 1));
        time += 1 / (turns * teeth * speed(time));
      }
      // The spool hums along, with the line running onto it
      add(
        samples,
        tone(seconds, (time) => 96 * speed(time), swell(seconds, 0.35)),
        0,
        0.18,
      );
      return add(
        samples,
        swish(random, seconds, (time) => 1500 * speed(time), 0.4),
        0,
        0.3,
      );
    },
  },
  caught: {
    group: 'world',
    level: 0.34,
    make: () => tune([NOTES.c5, NOTES.e5, NOTES.g5], 0.085, (note) => wood(note)),
  },
  special: {
    group: 'world',
    level: 0.38,
    make: () => {
      const samples = tune([NOTES.c5, NOTES.e5, NOTES.g5, NOTES.c6, NOTES.e6], 0.085, (note) => wood(note, 0.2));
      const longer = add(silence(2), samples);
      return add(longer, bell(NOTES.g6, 0.4), 0.42, 0.3);
    },
  },
  missed: {
    group: 'world',
    level: 0.26,
    make: () => tune([NOTES.d5, NOTES.g4], 0.14, (note) => bubble(note, note * 0.8, 0.12)),
  },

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
  sizzle: {
    group: 'world',
    level: 0.3,
    variants: 2,
    varies: 0.1,
    make: (random) => {
      const samples = shape(filter(noise(1.4, random), 'band', slide(3600, 2200, 1), 0.7), hit(0.02, 0.36));
      add(samples, pops(0.8, random, 9), 0, 0.5);
      return add(samples, shape(filter(noise(0.6, random), 'low', slide(400, 1300, 0.2)), swell(0.6, 0.2)), 0, 1.1);
    },
  },
  fire: {
    group: 'world',
    level: 0.3,
    loops: true,
    make: (random) => {
      const seconds = 12;
      // The flames flutter, and lick up now and then
      const flames = filter(filter(noise(seconds, random), 'low', 210), 'high', 45);
      shape(flames, (time) => 0.55 + 0.45 * wave(seconds, 31)(time) * wave(seconds, 7, 0.3)(time));
      const licks = filter(noise(seconds, random), 'band', 520, 0.5);
      add(
        flames,
        shape(licks, (time) => wave(seconds, 9, 0.6)(time) ** 3 * wave(seconds, 23)(time)),
        0,
        0.3,
      );
      return goAround(add(flames, pops(seconds, random, 42), 0, 0.75), 0.4);
    },
  },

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
  leaves: {
    group: 'nature',
    level: 0.13,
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
  rain: {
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
  rainOnTent: {
    group: 'nature',
    level: 0.36,
    loops: true,
    make: (random) =>
      both(() => {
        const seconds = 7;
        // It pours outside, behind the cloth
        const samples = filter(filter(noise(seconds, random), 'low', 750), 'high', 160);
        for (let i = 0; i < samples.length; i++) samples[i]! *= 0.1;
        // Every drop drums on it: the cloth gives way with a soft thump, and here and there a large one comes from the trees
        for (let i = 0; i < 900; i++) {
          const size = random() ** 5;
          const pitch = between(random, 260, 520) * (1 - size * 0.45);
          const fades = 0.006 + size * 0.014;
          const one = tone(fades * 6, slide(pitch * 1.5, pitch, fades), hit(0.0018, fades));
          add(one, shape(filter(noise(fades * 4, random), 'low', 1500), hit(0.001, 0.004)), 0, 0.8);
          add(samples, one, random() * seconds, 0.07 + size * 0.75);
        }
        return goAround(filter(samples, 'low', 2600), 0.5);
      }),
  },
  waves: {
    group: 'nature',
    level: 0.15,
    loops: true,
    make: (random) =>
      both(() => {
        const seconds = 13;
        const samples = silence(seconds);
        // They come in quickly, and go out slowly
        for (const [start, length, volume] of [
          [0.4, 5.6, 1],
          [6.2, 6.2, 0.8],
        ] as const) {
          const come = shape(
            filter(noise(length, random), 'low', (time) => 500 + 1500 * swell(length, 0.3)(time)),
            swell(length, 0.3),
          );
          add(samples, come, start + between(random, 0, 0.3), volume);
          const hiss = filter(noise(length * 0.7, random), 'high', 2600);
          add(samples, shape(hiss, swell(length * 0.7, 0.3)), start + length * 0.28, volume * 0.13);
        }
        const calm = filter(noise(seconds, random), 'low', 420);
        return goAround(add(samples, calm, 0, 0.22), 0.6);
      }),
  },
  crickets: {
    group: 'nature',
    level: 0.09,
    loops: true,
    make: (random) => both(() => crickets(random, 11)),
  },
  bee: {
    group: 'nature',
    level: 0.12,
    loops: true,
    make: (random) => {
      const seconds = 3;
      let turn = 0;
      const samples = fill(seconds, (time) => {
        const pitch = 205 + 22 * sin(2 * PI * (time / seconds) * 2) + 9 * sin(2 * PI * (time / seconds) * 7);
        turn += pitch / 32_000;
        return 2 * (turn % 1) - 1 + (random() - 0.5) * 0.15;
      });
      return goAround(filter(filter(samples, 'low', 1300), 'high', 180), 0.15);
    },
  },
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
  gull: {
    group: 'nature',
    level: 0.12,
    variants: 3,
    varies: 0.1,
    make: (random) => {
      const samples = silence(1.5);
      const calls = 2 + Math.floor(random() * 2);
      for (let i = 0; i < calls; i++) {
        const [seconds, top] = [between(random, 0.24, 0.36), between(random, 1250, 1500)];
        const cry: Curve = (time) => top * (0.72 + 0.28 * sin(PI * Math.min(1, (time / seconds) * 1.25)));
        for (const [overtone, volume] of [
          [1, 1],
          [2, 0.5],
          [3, 0.25],
        ] as const)
          add(
            samples,
            tone(seconds, (time) => cry(time) * overtone, swell(seconds, 0.25)),
            i * 0.42,
            volume * (1 - i * 0.2),
          );
      }
      return filter(samples, 'low', 3200);
    },
  },
  owl: {
    group: 'nature',
    level: 0.2,
    variants: 2,
    varies: 0.08,
    make: (random) => {
      const samples = silence(2.4);
      const hoo = (start: number, seconds: number, volume: number) => {
        const note = tone(seconds, (time) => 345 + 28 * swell(seconds, 0.3)(time), swell(seconds, 0.3));
        add(samples, note, start, volume);
        add(samples, shape(filter(noise(seconds, random), 'band', 360, 4), swell(seconds, 0.3)), start, volume * 0.5);
      };
      hoo(0, 0.3, 0.8);
      hoo(0.55, 0.16, 0.6);
      hoo(0.8, 0.16, 0.6);
      hoo(1.2, 0.65, 1);
      return samples;
    },
  },
  thunder: {
    group: 'nature',
    level: 0.6,
    variants: 3,
    varies: 0.15,
    make: (random) =>
      both(() => {
        const samples = silence(5.5);
        const rolls = 5;
        for (let i = 0; i < rolls; i++) {
          const length = between(random, 1.4, 2.8);
          const roll = filter(filter(noise(length, random), 'low', between(random, 110, 260)), 'low', 420);
          add(samples, shape(roll, swell(length, 0.18)), i * between(random, 0.35, 0.7), 1 - i * 0.14);
        }
        return samples;
      }),
  },
} as const satisfies Record<string, Recipe>;

export type SoundName = keyof typeof RECIPES;
export const SOUND_NAMES = Object.keys(RECIPES) as SoundName[];
export const recipeOf = (name: SoundName): Recipe => RECIPES[name];

/** Makes one of the variants of a sound, for one ear or both. */
export function cook(name: SoundName, variant: number, random: Random): Samples[] {
  const { make, loops } = recipeOf(name);
  const made = make(random, variant);
  return (Array.isArray(made) ? made : [made]).map((samples) => finish(samples, loops));
}
