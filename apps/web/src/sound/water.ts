import { between } from '@campfire/shared';

import { add, filter, hit, noise, shape, silence, slide, swell, tone, type Curve } from './dsp';
import type { Random } from './recipes';

/**
 * Air that's caught under water rings: a bubble with a radius of 1 mm at 3 kHz, larger ones lower and for longer.
 * That's what makes water sound like water. It gets higher by `rise` while it closes.
 */
export function drop(pitch: number, rise = 0.1) {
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

/** Something small goes in: a tap, and then the hole it leaves closes with a plunk. */
export function plunk(random: Random, pitch: number) {
  const samples = silence(0.55);
  add(samples, rush(random, 0.06, 2600, hit(0.001, 0.01)), 0, 0.5);
  const closes = between(random, 0.025, 0.045);
  add(samples, drop(pitch, 0.32), closes);
  // Heard on small speakers too
  add(samples, drop(pitch * 2.1, 0.3), closes, 0.25);
  add(samples, drop(pitch * between(random, 1.35, 1.6), 0.25), closes + between(random, 0.08, 0.13), 0.4);
  return add(samples, drops(0.35, random, 16, [900, 3200], swell(0.35, 0.35)), 0.05, 0.4);
}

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

/** Something large goes in: it slaps the water, sinks with a deep plunge, and what flew up rains back down. */
export function splash(random: Random, seconds: number, size: number) {
  const samples = silence(seconds + 0.2);
  add(samples, rush(random, 0.12, 3600, hit(0.002, 0.022)), 0, 0.9);
  add(samples, rush(random, seconds, slide(3000, 500, seconds * 0.45), hit(0.02, seconds * 0.17)), 0, 1.1);
  add(samples, drop(150 / size, 0.35), 0.06, 0.8 * size);
  add(samples, drop(255 / size, 0.35), 0.1, 0.5 * size);
  add(samples, drops(seconds, random, Math.round(210 * size), [320, 2600], swell(seconds, 0.28)), 0.02, 0.5);
  return add(samples, drops(seconds * 0.6, random, 34, [1100, 4200], swell(seconds * 0.6, 0.4)), seconds * 0.45, 0.35);
}
