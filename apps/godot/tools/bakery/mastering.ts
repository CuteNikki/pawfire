// What every sound gets in the end, for all of them to belong to the same place: made by code or recorded anywhere, they were as
// different as they come. Effects on buses don't work in the browser, so it has to be in the files.
//   - The noise of a room between and after sounds is taken out, and what was cut off fades away.
//   - What's too sharp or too dull next to the others gets a bit of the opposite.
//   - What was made by code is without any room, and gets a clearing between trees around it. Messages and menus don't, as they
//     aren't out there.
//   - All are equally loud, and so are the variants of each. `level` in `SoundRecipes` alone says how loud it is in the game.
import { createRandom } from '../../../../packages/shared/src';
import type { Samples } from './original/sound/dsp';

/** How loud files are, in LUFS: the loudest 0.4 seconds of those that are heard once, and all of those that go on. Those that are
 *  louder than any others are stored that way, as a volume can't go up to that. */
const LOUDNESS = -21;
const LOUDER: Record<string, number> = { strike: 11, thunder: 7 };
/** How much of how different the variants are stays, from 0 to 1. Rain that hits the fire has small drops and big ones. */
const DIFFERENT = 0.3;
const MORE_DIFFERENT: Record<string, number> = { sizzle: 0.6 };
const WINDOW = 0.4;
/** Peaks begin to give way here, and never get to 1. */
const PEAKS = 0.75;

/** Lifts or lowers all below or above a pitch, in decibels. */
type Shelf = readonly [side: 'below' | 'above', pitch: number, by: number];
interface Care {
  tone?: readonly Shelf[];
  /** How much of the clearing it gets, from 0 to 1. */
  space?: number;
  /** Lets a pop have more than one low tone, or it can't be heard on a phone. */
  warms?: number;
  /** Other ears get it from another time, for something that is wide but was recorded with one. */
  widens?: boolean;
  /** Takes the swells out of what blows, as the game has its own gusts: those that bend the trees. */
  evens?: boolean;
}
/** Steps are heard the most of all. */
const STEP: Care = {
  tone: [
    ['below', 130, -4],
    ['above', 4500, -3],
  ],
  space: 0.8,
};
const BRIGHT: Care = { tone: [['above', 5000, -5]], space: 0.5 };
const SNOWBALL: Care = { tone: [['above', 4500, -2]], space: 0.6 };
const WATER: Care = { space: 0.45 };
const RECORDED: Care = { space: 0.35 };
const CARE: Record<string, Care> = {
  wrong: { warms: 2 },
  close: { warms: 0.5 },
  grass: {
    tone: [
      ['above', 3800, -5],
      ['below', 300, 3],
    ],
    space: 0.8,
  },
  dirt: STEP,
  sand: { tone: [['above', 4500, -4]], space: 0.8 },
  wetSand: STEP,
  snow: { tone: [['above', 4500, -3]], space: 0.6 },
  tentFloor: { tone: [['below', 130, -5]], space: 0.4 },
  wood: {
    tone: [
      ['below', 150, -8],
      ['above', 5000, -2],
    ],
    space: 0.9,
  },
  stone: {
    tone: [
      ['below', 150, -9],
      ['above', 5000, -2],
    ],
    space: 0.9,
  },
  landing: { tone: [['above', 220, 9]], space: 0.7 },
  jump: { space: 0.6 },
  wade: WATER,
  swim: WATER,
  rustle: BRIGHT,
  bell: { tone: [['above', 7000, -6]], space: 0.8 },
  munch: RECORDED,
  crunch: { tone: [['above', 4500, -4]], space: 0.35 },
  chew: RECORDED,
  clothes: { space: 0.5 },
  pat: { space: 0.4 },
  stroke: { space: 0.4 },
  wings: { space: 0.8 },
  splash: { space: 0.3 },
  splashShallow: WATER,
  puddle: { space: 0.25 },
  splat: { space: 0.25 },
  plop: WATER,
  bobber: { space: 0.7 },
  nibble: { tone: [['above', 3000, -4]], space: 0.7 },
  bite: { tone: [['above', 3000, -3]], space: 0.6 },
  struggle: { space: 0.3 },
  gurgle: { space: 0.15 },
  shake: { tone: [['above', 6000, -3]], space: 0.5 },
  floatie: { space: 0.6 },
  floatieOff: { space: 0.6 },
  whip: { space: 0.5 },
  reel: { tone: [['above', 3000, -4]], space: 0.6 },
  caught: { tone: [['above', 7000, -4]], space: 0.6 },
  special: { tone: [['above', 7000, -5]], space: 0.6 },
  missed: { space: 0.6 },
  lantern: { space: 0.7 },
  torch: { space: 0.5 },
  out: { space: 0.6 },
  flare: { space: 0.4 },
  sizzle: { tone: [['above', 5500, -4]], space: 0.3 },
  rainOnTent: { tone: [['above', 3000, -7]] },
  wind: { evens: true },
  gale: { evens: true },
  blizzard: { evens: true },
  leaves: { tone: [['above', 6000, -3]], evens: true },
  river: { widens: true },
  grasshopper: { tone: [['above', 6000, -3]], space: 0.8 },
  bird: { space: 1 },
  gull: { space: 0.7 },
  snowScoop: SNOWBALL,
  snowPress: SNOWBALL,
  snowThrow: { space: 0.6 },
  snowBreaks: SNOWBALL,
  snowHits: SNOWBALL,
  snowComes: { space: 0.4 },
};

const { abs, exp, max, min, PI, sqrt, tan, tanh } = Math;
const decibels = (power: number) => 10 * Math.log10(max(power, 1e-14));
const times = (by: number) => 10 ** (by / 20);

type Numbers = readonly [b0: number, b1: number, b2: number, a1: number, a2: number];
function run(samples: Samples, [b0, b1, b2, a1, a2]: Numbers): Samples {
  const out = new Float32Array(samples.length);
  let [x1, x2, y1, y2] = [0, 0, 0, 0];
  for (let i = 0; i < samples.length; i++) {
    const x = samples[i]!;
    const y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    [x2, x1, y2, y1] = [x1, x, y1, y];
    out[i] = y;
  }
  return out;
}
/** The same for what goes on and on, as if it had before. */
function runAround(samples: Samples, numbers: Numbers): Samples {
  const twice = new Float32Array(samples.length * 2);
  twice.set(samples);
  twice.set(samples, samples.length);
  return run(twice, numbers).slice(samples.length);
}
function shelf([side, pitch, by]: Shelf, rate: number): Numbers {
  const [a, w] = [10 ** (by / 40), (2 * PI * pitch) / rate];
  const s = side === 'below' ? -1 : 1;
  const [cos, root] = [Math.cos(w), Math.sin(w) * sqrt(2 * a)];
  const a0 = a + 1 - s * (a - 1) * cos + root;
  return [
    (a * (a + 1 + s * (a - 1) * cos + root)) / a0,
    (-2 * s * a * (a - 1 + s * (a + 1) * cos)) / a0,
    (a * (a + 1 + s * (a - 1) * cos - root)) / a0,
    (2 * s * (a - 1 - s * (a + 1) * cos)) / a0,
    (a + 1 - s * (a - 1) * cos - root) / a0,
  ];
}
function pass(kind: 'low' | 'high', pitch: number, rate: number): Numbers {
  const w = (2 * PI * pitch) / rate;
  const [cos, alpha] = [Math.cos(w), Math.sin(w) / Math.SQRT2];
  const side = kind === 'low' ? 1 - cos : 1 + cos;
  const a0 = 1 + alpha;
  return [side / 2 / a0, (kind === 'low' ? side : -side) / a0, side / 2 / a0, (-2 * cos) / a0, (1 - alpha) / a0];
}

/** How the ear hears pitches next to each other: ITU-R BS.1770. */
function asHeard(samples: Samples, rate: number): Samples {
  const k = tan((PI * 1681.974450955533) / rate);
  const [q, high] = [0.7071752369554196, 10 ** (3.999843853973347 / 20)];
  const middle = high ** 0.4996667741545416;
  const a0 = 1 + k / q + k * k;
  const lifted = run(samples, [
    (high + (middle * k) / q + k * k) / a0,
    (2 * (k * k - high)) / a0,
    (high - (middle * k) / q + k * k) / a0,
    (2 * (k * k - 1)) / a0,
    (1 - k / q + k * k) / a0,
  ]);
  const k2 = tan((PI * 38.13547087602444) / rate);
  const q2 = 0.5003270373238773;
  const b0 = 1 + k2 / q2 + k2 * k2;
  return run(lifted, [1, -2, 1, (2 * (k2 * k2 - 1)) / b0, (1 - k2 / q2 + k2 * k2) / b0]);
}

/** In LUFS: its loudest 0.4 seconds, or all of what goes on. One for both ears is heard with both. */
export function loudnessOf(ears: readonly Samples[], rate: number, goesOn: boolean): number {
  const length = ears[0]!.length;
  const window = Math.round(WINDOW * rate);
  const sums = new Float64Array(length + 1);
  const heard = ears.map((ear) => asHeard(ear, rate));
  for (let i = 0; i < length; i++)
    sums[i + 1] = sums[i]! + heard.reduce((sum, ear) => sum + ear[i]! ** 2, 0) * (2 / ears.length);
  if (goesOn) return -0.691 + decibels(sums[length]! / length);
  let most = 0;
  for (let i = 0; i <= length; i += 64) most = max(most, sums[min(length, i + window)]! - sums[i]!);
  return -0.691 + decibels(most / window);
}

/** How loud it is around each moment, as power. */
function around(samples: Samples, seconds: number, rate: number): Float32Array {
  const [out, by] = [new Float32Array(samples.length), 1 - exp(-1 / (seconds * rate))];
  let now = 0;
  for (let i = 0; i < samples.length; i++) out[i] = now += (samples[i]! ** 2 - now) * by;
  // Back from the end as well, or it would come too late
  for (let i = samples.length - 1; i >= 0; i--) out[i] = now = max(out[i]!, now + (out[i]! - now) * by);
  return out;
}

/** What's this far below the loudest moment is the room it was recorded in, and gets a lot quieter, in decibels. */
const ROOM = -34;
const HUSHES = 0.7;
const HUSHED_MOST = -26;
function hush(ear: Samples, rate: number): Samples {
  const loud = around(ear, 0.006, rate);
  const most = decibels(loud.reduce((so_far, one) => max(so_far, one), 0));
  return ear.map((sample, i) => sample * times(max(HUSHED_MOST, min(0, (decibels(loud[i]!) - most - ROOM) * HUSHES))));
}
/** The last moment of a recording, in seconds. */
const LEAVES = 0.045;
function leave(ear: Samples, rate: number, seconds = LEAVES): Samples {
  const last = min(ear.length, Math.round(seconds * rate));
  return ear.map((sample, i) => sample * min(1, (ear.length - 1 - i) / last) ** 1.5);
}

/** How long the moments are that are made as loud as one another, in seconds, and how much of how different they are is taken out. What's
 *  shorter stays, such as a rustle in the leaves. */
const EVENS_OVER = 1;
const EVENS_BY = 0.92;
/** What goes on and on without its swells, in all ears at once. */
function evened(ears: readonly Samples[], rate: number): Samples[] {
  const length = ears[0]!.length;
  const half = Math.round((EVENS_OVER * rate) / 2);
  const sums = new Float64Array(length * 3 + 1);
  for (let i = 0; i < length * 3; i++)
    sums[i + 1] = sums[i]! + ears.reduce((sum, ear) => sum + ear[i % length]! ** 2, 0);
  const usual = sums[length]! / length;
  const by = new Float32Array(length);
  for (let i = 0; i < length; i++)
    by[i] = (usual / max(1e-12, (sums[length + i + half]! - sums[length + i - half]!) / (half * 2))) ** (EVENS_BY / 2);
  return ears.map((ear) => ear.map((sample, i) => sample * by[i]!));
}

/** A clearing: what comes back from the ground and the closest trees, in seconds and how much of it, and all others after that. */
const NEAR = [
  [0.013, 0.3],
  [0.021, -0.24],
  [0.034, 0.2],
  [0.049, -0.15],
  [0.067, 0.11],
] as const;
const FAR = { from: 0.03, until: 0.34, fades: 0.075, count: 340, share: 0.05 };
const SPACE_FROM = 220;
const SPACE_UNTIL = 3200;
function outside(ear: Samples, rate: number, share: number): Samples {
  const random = createRandom(11);
  const out = new Float32Array(ear.length + Math.round(FAR.until * rate));
  const back = new Float32Array(out.length);
  const comes = (after: number, volume: number) => {
    const first = Math.round(after * rate);
    for (let i = 0; i < ear.length && first + i < back.length; i++) back[first + i]! += ear[i]! * volume;
  };
  for (const [after, volume] of NEAR) comes(after, volume);
  for (let i = 0; i < FAR.count; i++) {
    const after = FAR.from + ((FAR.until - FAR.from) * (i + random())) / FAR.count;
    comes(after, (random() < 0.5 ? -1 : 1) * FAR.share * exp(-(after - FAR.from) / FAR.fades));
  }
  const soft = run(run(back, pass('low', SPACE_UNTIL, rate)), pass('high', SPACE_FROM, rate));
  for (let i = 0; i < out.length; i++) out[i] = (ear[i] ?? 0) + soft[i]! * share;
  return leave(out, rate, 0.15);
}

/** More of a tone than only itself. */
function warm(ear: Samples, by: number): Samples {
  const most = ear.reduce((so_far, one) => max(so_far, abs(one)), 1e-9);
  const [drive, off] = [1 + 1.6 * by, 0.22 * by];
  return ear.map((sample) => tanh(drive * (sample / most + off)) - tanh(drive * off));
}

const soften = (sample: number) =>
  abs(sample) <= PEAKS
    ? sample
    : Math.sign(sample) * (PEAKS + (0.98 - PEAKS) * tanh((abs(sample) - PEAKS) / (0.98 - PEAKS)));

/** All variants of a sound, each with one or two ears, as they are in the game. `isMade` is for those that code made. */
export function master(
  name: string,
  variants: readonly Samples[][],
  rate: number,
  goesOn: boolean,
  isMade: boolean,
): Samples[][] {
  const { tone = [], space = 0, warms = 0, widens = false, evens = false } = CARE[name] ?? {};
  const shaped = variants.map((ears) => {
    const all = ears.map((ear, side) => {
      let samples = ear;
      if (warms) samples = warm(samples, warms);
      if (!goesOn && !isMade) samples = leave(hush(samples, rate), rate);
      for (const one of tone) samples = goesOn ? runAround(samples, shelf(one, rate)) : run(samples, shelf(one, rate));
      if (widens && side) {
        const half = Math.floor(samples.length / 2);
        const other = new Float32Array(samples.length);
        for (let i = 0; i < samples.length; i++) other[i] = samples[(i + half) % samples.length]!;
        samples = other;
      }
      return space && !goesOn ? outside(samples, rate, space) : samples;
    });
    return evens ? evened(all, rate) : all;
  });
  const loud = shaped.map((ears) => loudnessOf(ears, rate, goesOn));
  const usual = loud.reduce((sum, one) => sum + one, 0) / loud.length;
  const wanted = LOUDNESS + (LOUDER[name] ?? 0);
  const stays = MORE_DIFFERENT[name] ?? DIFFERENT;
  return shaped.map((ears, i) => {
    const by = times(wanted - loud[i]! + (loud[i]! - usual) * stays);
    return ears.map((ear) => ear.map((sample) => soften(sample * by)));
  });
}
