import { between } from '@campfire/shared';

import { add, filter, hit, noise, shape, silence, slide, swell, tone, type Curve } from './dsp';
import type { Random } from './recipes';

/**
 * Air that's caught under water rings: a bubble with a radius of 1 mm at 3 kHz, larger ones lower and for longer.
 * That's what makes water sound like water. It gets higher by `rise` while it closes.
 */
function drop(pitch: number, rise = 0.1) {
  const radius = 3 / pitch;
  const fades = 0.13 / radius + 0.0072 * radius ** -1.5;
  return tone(Math.min(0.5, 6 / fades), (time) => pitch * (1 + rise * fades * time), hit(0.001, 1 / fades));
}

/** Many of them within `seconds`, the most when `density` is at its highest. Small ones are quieter than large ones. */
export function drops(
  seconds: number,
  random: Random,
  count: number,
  [lowest, highest]: readonly [number, number],
  density: Curve = () => 1,
) {
  const samples = silence(seconds + 0.1);
  for (let i = 0; i < count; i++) {
    const start = random() * seconds;
    const pitch = lowest * (highest / lowest) ** random();
    const volume = density(start) * (0.15 + 0.85 * random() ** 2) * Math.sqrt(lowest / pitch);
    if (volume > 0.004) add(samples, drop(pitch, between(random, 0.05, 0.3)), start, volume);
  }
  return samples;
}

/** Water that's pushed aside, without anything hissing in it. */
export const rush = (random: Random, seconds: number, pitch: number | Curve, volume: Curve) =>
  shape(filter(filter(noise(seconds, random), 'low', pitch), 'high', 140), volume);

/** A paw pulls through the water, and lifts out of it with a few drops. */
export function stroke(random: Random) {
  const seconds = 0.75;
  const pull = slide(280, 950, seconds * 0.5);
  const samples = rush(random, seconds, pull, swell(seconds, between(random, 0.35, 0.45)));
  add(samples, drops(seconds * 0.7, random, 12, [210, 620], swell(seconds * 0.7, 0.5)), 0.08, 0.3);
  return add(samples, drops(0.25, random, 14, [900, 2800], swell(0.25, 0.3)), 0.42, 0.2);
}

/** A foot goes into the shallows and pushes the water ahead. */
export function wade(random: Random) {
  const seconds = 0.42;
  const samples = rush(random, seconds, slide(1900, 500, 0.25), swell(seconds, between(random, 0.15, 0.28)));
  add(samples, drop(between(random, 260, 400), 0.25), 0.03, 0.35);
  return add(samples, drops(seconds - 0.12, random, 26, [500, 2600], swell(seconds, 0.35)), 0.04, 0.35);
}
