import { add, fill, filter, noise, RATE } from './dsp';
import type { Random } from './recipes';

const { PI, sin } = Math;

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
