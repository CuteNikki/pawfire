import { between } from '@campfire/shared';

import { add, filter, noise, RATE, shape, silence, swell, tone, type Curve, type Samples } from './dsp';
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

/** A tawny owl: a long hoot, a pause, and then a trembling one. */
export function owl(random: Random) {
  const samples = silence(3.6);
  const pitch = between(random, 690, 760);
  add(samples, hoot(random, 0.75, pitch), 0, 0.9);
  add(samples, hoot(random, 0.12, pitch * 0.95), 1.7, 0.4);
  add(samples, hoot(random, 1.4, pitch * 1.02, 13), 2, 1);
  return echoing(samples, random, 0.9, 0.12);
}
