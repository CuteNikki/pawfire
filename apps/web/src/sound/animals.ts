import { between } from '@campfire/shared';

import { add, fill, filter, noise, RATE, shape, silence, swell, tone, type Curve, type Samples } from './dsp';
import type { Random } from './recipes';

const { PI, sin } = Math;

/** What comes back from the trees, softer and duller every time, so that it's heard from far away. */
function echoing(samples: Samples, random: Random, seconds: number, share: number) {
  const longer = add(silence(samples.length / RATE + seconds), samples);
  const dull = filter(samples.slice(), 'low', 1300);
  for (let i = 0; i < 14; i++) {
    const after = ((i + random()) / 14) * seconds;
    add(longer, dull, 0.05 + after * 0.92, share * (1 - after / seconds) ** 2);
  }
  return longer;
}

/** Its wings beat too fast to hear them one by one. They are a bright hum, never quite steady. */
export function bee(random: Random, seconds: number) {
  const { length } = OVERTONES;
  const turns = [random(), random()];
  // Whole numbers of times, as it goes on and on
  const drift = (time: number, times: number) => sin(2 * PI * ((time / seconds) * times));
  const samples = fill(seconds, (time) => {
    let sum = 0;
    // Two pairs of wings, a little apart
    for (const side of [0, 1] as const) {
      const pitch = (side ? 262 : 257) * (1 + 0.035 * drift(time, 1) + 0.018 * drift(time, 3 + side));
      const turn = (turns[side] = (turns[side] ?? 0) + pitch / RATE);
      for (let i = 0; i < length; i++) sum += OVERTONES[i]! * sin(2 * PI * turn * (i + 1));
    }
    return sum * (0.82 + 0.18 * drift(time, 2));
  });
  const air = filter(noise(seconds, random), 'band', 3200, 0.6);
  return add(samples, air, 0, 0.25);
}
/** How loud each of them is in the hum. The lowest one alone would make it a very different sound. */
const OVERTONES = [0.3, 1, 0.75, 0.7, 0.45, 0.4, 0.28, 0.2, 0.14, 0.1];

/** One cry of a gull: up in no time, and then down, sharp and a little hoarse. */
function cry(random: Random, seconds: number, top: number) {
  const pitch: Curve = (time) => {
    const part = time / seconds;
    return top * (part < 0.16 ? 0.68 + 2 * part : 1 - 0.36 * ((part - 0.16) / 0.84) ** 1.3);
  };
  const samples = silence(seconds);
  const loud: Curve = (time) => Math.min(1, time / 0.02) * swell(seconds * 2, 0.02 / seconds)(time);
  for (const [i, volume] of [0.55, 1, 0.8, 0.5, 0.25].entries())
    add(
      samples,
      tone(seconds, (time) => pitch(time) * (i + 1), loud),
      0,
      volume,
    );
  const rough = between(random, 62, 78);
  shape(samples, (time) => 0.72 + 0.28 * sin(2 * PI * rough * time));
  return add(samples, shape(filter(noise(seconds, random), 'band', 2400, 1.2), loud), 0, 0.5);
}

/** A long cry and then the laughing gulls are known for, only a few of those, or one that trails off. */
export function gull(random: Random, variant: number) {
  const top = between(random, 1000, 1150);
  const samples = silence(3);
  if (variant % 3 === 0) {
    add(samples, cry(random, 0.62, top), 0);
    for (let i = 0; i < 6; i++) add(samples, cry(random, 0.23, top * (1.12 - i * 0.025)), 0.78 + i * 0.29, 1 - i * 0.1);
  } else if (variant % 3 === 1)
    for (let i = 0; i < 3; i++) add(samples, cry(random, 0.27, top * (1.08 - i * 0.03)), i * 0.36, 1 - i * 0.15);
  else add(samples, cry(random, 0.85, top * 0.92));
  return echoing(filter(samples, 'low', 5200), random, 0.5, 0.07);
}

/** One hoot, breathed more than sung. It trembles as fast as `trembles` says, per second. */
function hoot(random: Random, seconds: number, pitch: number, trembles = 0) {
  const bent: Curve = (time) => {
    const part = time / seconds;
    // It begins and ends lower
    return pitch * (0.9 + 0.1 * Math.min(1, part / 0.18) - 0.07 * Math.max(0, (part - 0.6) / 0.4) ** 2);
  };
  const tremble: Curve = (time) => 1 - (trembles ? 0.4 * (0.5 + 0.5 * sin(2 * PI * trembles * time)) : 0);
  const loud: Curve = (time) => swell(seconds, 0.28)(time) * tremble(time);
  const samples = tone(seconds, bent, loud);
  add(
    samples,
    tone(seconds, (time) => bent(time) * 2, loud),
    0,
    0.09,
  );
  add(
    samples,
    tone(seconds, (time) => bent(time) * 3, loud),
    0,
    0.04,
  );
  return add(samples, shape(filter(noise(seconds, random), 'band', bent, 3), loud), 0, 0.55);
}

/** A tawny owl, with a long hoot, a pause and a trembling one, or an eagle owl, deep and slow. */
export function owl(random: Random, variant: number) {
  const samples = silence(3.6);
  if (variant % 2 === 0) {
    const pitch = between(random, 690, 760);
    add(samples, hoot(random, 0.75, pitch), 0, 0.9);
    add(samples, hoot(random, 0.12, pitch * 0.95), 1.7, 0.4);
    add(samples, hoot(random, 1.4, pitch * 1.02, 13), 2, 1);
  } else {
    const pitch = between(random, 300, 335);
    for (const [start, seconds, volume] of [
      [0, 0.34, 0.85],
      [0.62, 0.15, 0.6],
      [0.84, 0.2, 0.75],
      [1.42, 0.42, 1],
      [2.2, 0.42, 0.9],
    ] as const)
      add(samples, hoot(random, seconds, pitch), start, volume);
  }
  return echoing(samples, random, 0.9, 0.12);
}
