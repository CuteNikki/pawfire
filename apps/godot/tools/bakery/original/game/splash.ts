import type { Point } from '@campfire/shared';

/** What the shapes here do to the water, which nobody sees while they are converted. */
export interface Splashes {
  plop(x: number, z: number, size: number): void;
  ring(x: number, z: number, size: number, y?: number): void;
  spray(x: number, y: number, z: number, count: number, speed: number): void;
  puddle(at: Point & { y: number }, size: number): void;
}
