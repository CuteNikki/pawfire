import type { Point } from '@campfire/shared';

import type { Spot } from './scatter';

/** How wide the squares are that flowers are sorted into, in metres. */
const SQUARE = 4;
const squareOf = (value: number) => Math.floor(value / SQUARE);
const keyOf = (column: number, row: number) => column * 4096 + row;

/** Finds flowers close to a spot, for bees and butterflies. */
export class FlowerMap {
  private squares = new Map<number, Spot[]>();

  constructor(flowers: readonly Spot[]) {
    for (const flower of flowers) {
      const key = keyOf(squareOf(flower.x), squareOf(flower.z));
      const square = this.squares.get(key);
      if (square) square.push(flower);
      else this.squares.set(key, [flower]);
    }
  }

  /** The closest one to a spot, or null if there are none within so many metres. */
  closest({ x, z }: Point, within: number) {
    let [closest, least]: [Spot | null, number] = [null, within ** 2];
    for (let i = squareOf(x - within); i <= squareOf(x + within); i++)
      for (let k = squareOf(z - within); k <= squareOf(z + within); k++)
        for (const flower of this.squares.get(keyOf(i, k)) ?? []) {
          const away = (flower.x - x) ** 2 + (flower.z - z) ** 2;
          if (away < least) [closest, least] = [flower, away];
        }
    return closest;
  }
}
