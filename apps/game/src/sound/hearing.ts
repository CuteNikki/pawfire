import { around, type Ears } from '../voice/hearing';
import type { HowToPlay } from './sounds';

/** Up to where a sound is as loud as it gets, in metres. */
const CLOSE = 2;
/** The most a sound goes to one side, as it never only reaches one ear. */
const SIDES = 0.75;

/** How loud something is that can be heard from `reach` metres away, and on which side of the player. */
export function heardFrom(ears: Ears, at: { x: number; y: number; z: number }, reach: number) {
  const { x, y, z } = around(ears, at);
  const distance = Math.hypot(x, y, z);
  const far = Math.min(1, Math.max(0, (distance - CLOSE) / (reach - CLOSE)));
  // What's right there is in the middle
  const side = (x / Math.max(distance, CLOSE)) * SIDES;
  return { volume: (1 - far) ** 2, side } satisfies HowToPlay;
}
