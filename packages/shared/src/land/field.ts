import { Grids } from '../math/grids';

/** How wide the squares are that an island is made of, in metres. The ground is drawn in the same ones. */
export const CELL = 0.5;

/**
 * Values on a grid around 0, 0, each worked out the first time someone asks for it. In between, it's the two
 * triangles that each square is drawn as, so that feet are exactly on the ground.
 */
export class Field {
  readonly side: number;
  private values: Float32Array;

  constructor(
    /** Half its width in metres. Everything further out is like its edge. */
    readonly half: number,
    private at: (x: number, z: number) => number,
    grids = new Grids(),
  ) {
    this.side = Math.round((half * 2) / CELL) + 1;
    this.values = grids.next(() => new Float32Array(this.side * this.side).fill(NaN));
  }

  /** The value at a corner of the grid. */
  corner(column: number, row: number) {
    const i = row * this.side + column;
    const known = this.values[i] ?? 0;
    if (!Number.isNaN(known)) return known;
    this.values[i] = this.at(column * CELL - this.half, row * CELL - this.half);
    return this.values[i] ?? 0;
  }

  /** Asked for millions of times while an island is made, so without any lists. */
  get(x: number, z: number) {
    const last = this.side - 1;
    const gx = Math.min(last, Math.max(0, (x + this.half) / CELL));
    const gz = Math.min(last, Math.max(0, (z + this.half) / CELL));
    const column = Math.min(last - 1, Math.floor(gx));
    const row = Math.min(last - 1, Math.floor(gz));
    const fx = gx - column;
    const fz = gz - row;
    const right = this.corner(column + 1, row);
    const below = this.corner(column, row + 1);
    if (fx + fz <= 1) {
      const corner = this.corner(column, row);
      return corner + fx * (right - corner) + fz * (below - corner);
    }
    const corner = this.corner(column + 1, row + 1);
    return corner + (1 - fx) * (below - corner) + (1 - fz) * (right - corner);
  }
}
