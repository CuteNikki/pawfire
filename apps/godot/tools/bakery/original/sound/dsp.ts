import type { Random } from './recipes';

/** How many samples there are in a second. Nothing in the game is higher than half of that. */
export const RATE = 32_000;
export type Samples = Float32Array<ArrayBuffer>;
/** Something that changes over time, in seconds. */
export type Curve = (time: number) => number;

const { exp, max, min, PI, sin, sqrt } = Math;

/** How many samples a filter keeps its frequency for, as working it out takes longer than using it. */
const STEADY = 32;

const at = (value: number | Curve, time: number) => (typeof value === 'number' ? value : value(time));

export function fill(seconds: number, sample: Curve): Samples {
  const samples = new Float32Array(Math.ceil(seconds * RATE));
  for (let i = 0; i < samples.length; i++) samples[i] = sample(i / RATE);
  return samples;
}

export const silence = (seconds: number): Samples => new Float32Array(Math.ceil(seconds * RATE));
export const noise = (seconds: number, random: Random) => fill(seconds, () => random() * 2 - 1);

/** Comes up within `attack` seconds, and then fades to about a third every `decay` seconds. */
export const hit =
  (attack: number, decay: number): Curve =>
  (time) =>
    time < attack ? time / attack : exp((attack - time) / decay);
/** Swells and fades over `seconds`, the loudest at `peak`, from 0 to 1. */
export const swell =
  (seconds: number, peak = 0.5): Curve =>
  (time) => {
    const part = min(1, max(0, time / seconds));
    return sin((PI / 2) * (part < peak ? part / peak : (1 - part) / (1 - peak))) ** 2;
  };
/** From one frequency to another, evenly for how high it sounds. */
export const slide =
  (from: number, to: number, seconds: number): Curve =>
  (time) =>
    from * (to / from) ** min(1, time / seconds);

export function shape(samples: Samples, curve: Curve): Samples {
  for (let i = 0; i < samples.length; i++) samples[i]! *= curve(i / RATE);
  return samples;
}

/** Adds a sound to another one, from `start` on in seconds, as far as there's room for it. */
export function add(to: Samples, samples: Samples, start = 0, gain = 1): Samples {
  const first = Math.round(start * RATE);
  const last = min(samples.length, to.length - first);
  for (let i = 0; i < last; i++) to[first + i]! += samples[i]! * gain;
  return to;
}

export function tone(seconds: number, frequency: number | Curve, volume: Curve): Samples {
  let turn = 0;
  return fill(seconds, (time) => {
    turn += (2 * PI * at(frequency, time)) / RATE;
    return sin(turn) * volume(time);
  });
}

/** Lets through what's below a frequency, above it or around it, the closer to it the higher `q`. */
export function filter(samples: Samples, kind: 'low' | 'high' | 'band', frequency: number | Curve, q = 0.7): Samples {
  let [x1, x2, y1, y2] = [0, 0, 0, 0];
  let [b0, b1, b2, a1, a2] = [0, 0, 0, 0, 0];
  for (let i = 0; i < samples.length; i++) {
    if (i % STEADY === 0 && (i === 0 || typeof frequency === 'function')) {
      const angle = (2 * PI * min(RATE * 0.45, max(20, at(frequency, i / RATE)))) / RATE;
      const [cos, alpha] = [Math.cos(angle), sin(angle) / (2 * q)];
      const a0 = 1 + alpha;
      if (kind === 'band') [b0, b1, b2] = [alpha / a0, 0, -alpha / a0];
      else {
        const side = kind === 'low' ? 1 - cos : 1 + cos;
        [b0, b1, b2] = [side / 2 / a0, (kind === 'low' ? side : -side) / a0, side / 2 / a0];
      }
      [a1, a2] = [(-2 * cos) / a0, (1 - alpha) / a0];
    }
    const x = samples[i]!;
    const y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    [x2, x1, y2, y1] = [x1, x, y1, y];
    samples[i] = y;
  }
  return samples;
}

/** Makes it as loud as it gets without anything over 1, and lets it end quietly, or it would click. */
export function finish(samples: Samples, isLoop = false): Samples {
  let peak = 0;
  for (const sample of samples) peak = max(peak, Math.abs(sample));
  const fade = min(samples.length, RATE * 0.008);
  for (let i = 0; i < samples.length; i++) {
    samples[i]! /= peak || 1;
    if (!isLoop) samples[i]! *= min(1, (samples.length - 1 - i) / fade);
  }
  return samples;
}

/** Has the end go over into the beginning, which makes it shorter by `overlap` seconds. */
export function goAround(samples: Samples, overlap: number): Samples {
  const shared = Math.round(overlap * RATE);
  const length = samples.length - shared;
  const around = samples.slice(0, length);
  for (let i = 0; i < shared; i++) {
    const part = i / shared;
    around[i] = samples[i]! * sqrt(part) + samples[length + i]! * sqrt(1 - part);
  }
  return around;
}

/** Many tiny bursts, as of leaves and of fire. How many there are changes with `density`, and each fades within `decay` seconds. */
export function crackle(seconds: number, random: Random, count: number, decay: number, density: Curve = () => 1) {
  const samples = silence(seconds);
  for (let i = 0; i < count; i++) {
    const start = random() * seconds;
    // Few of them are loud
    const volume = random() ** 3 * density(start);
    if (volume < 0.001) continue;
    const length = decay * (0.5 + random());
    const burst = noise(length * 5, random);
    add(samples, shape(burst, hit(0.0004, length)), start, volume);
  }
  return samples;
}
