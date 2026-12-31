import { hypot } from '../math/exact';
import { Grids } from '../math/grids';
import { makeNoise } from '../math/noise';
import type { Point } from './props';

/** How wide the squares are that ways are looked for in, in metres. */
export const STRIDE = 2;

/** How much harder than level ground each square is to walk through, or null where there's no way. */
type Cost = (x: number, z: number) => number | null;

const WAYS = [-1, 0, 1].flatMap((dx) => [-1, 0, 1].map((dz) => ({ dx, dz }))).filter(({ dx, dz }) => dx || dz);

/** The easiest ways from one place to everywhere else. */
export class Trails {
  private side: number;
  private lengths: Float64Array;
  private from: Int32Array;

  /** `links` are pairs of spots with a bridge between them. */
  constructor(
    private half: number,
    starts: readonly Point[],
    cost: Cost,
    links: readonly (readonly [Point, Point])[],
    seed: number,
    grids = new Grids(),
  ) {
    this.side = Math.ceil((half * 2) / STRIDE) + 1;
    const { side } = this;
    this.lengths = grids.next(() => new Float64Array(side * side).fill(Infinity));
    this.from = grids.next(() => new Int32Array(side * side).fill(-1));
    if (grids.areKnown) return;
    // Two ways are never equally long, so that every computer picks the same one, and none of them is straight
    const noise = makeNoise(seed);
    const costs = new Map<number, number | null>();
    const costOf = (i: number) => {
      const known = costs.get(i);
      if (known !== undefined) return known;
      const { x, z } = this.spot(i);
      const own = cost(x, z);
      const all = own === null ? null : own * (1 + noise(x * 0.12, z * 0.12) * 2) + noise(x * 0.37, z * 0.37) * 0.4;
      costs.set(i, all);
      return all;
    };
    const jumps = new Map<number, { to: number; length: number }[]>();
    for (const [a, b] of links) {
      const [i, j] = [this.index(a), this.index(b)];
      const length = hypot(a.x - b.x, a.z - b.z);
      jumps.set(i, [...(jumps.get(i) ?? []), { to: j, length }]);
      jumps.set(j, [...(jumps.get(j) ?? []), { to: i, length }]);
    }

    const heap: { i: number; length: number }[] = [];
    const push = (i: number, length: number, from: number) => {
      if (length >= (this.lengths[i] ?? 0)) return;
      this.lengths[i] = length;
      this.from[i] = from;
      let at = heap.push({ i, length }) - 1;
      while (at > 0) {
        const above = (at - 1) >> 1;
        const [one, two] = [heap[at], heap[above]];
        if (!one || !two || two.length <= one.length) break;
        [heap[at], heap[above]] = [two, one];
        at = above;
      }
    };
    const pop = () => {
      const top = heap[0];
      const last = heap.pop();
      if (!top || !last || !heap.length) return top;
      heap[0] = last;
      for (let at = 0; ;) {
        let least = at;
        for (const below of [at * 2 + 1, at * 2 + 2])
          if ((heap[below]?.length ?? Infinity) < (heap[least]?.length ?? Infinity)) least = below;
        const [one, two] = [heap[at], heap[least]];
        if (least === at || !one || !two) return top;
        [heap[at], heap[least]] = [two, one];
        at = least;
      }
    };
    for (const start of starts) push(this.index(start), 0, -1);
    for (let next = pop(); next; next = pop()) {
      const { i, length } = next;
      if (length > (this.lengths[i] ?? 0)) continue;
      const [column, row] = [i % side, Math.floor(i / side)];
      for (const { dx, dz } of WAYS) {
        const [x, z] = [column + dx, row + dz];
        if (x < 0 || z < 0 || x >= side || z >= side) continue;
        const to = z * side + x;
        const own = costOf(to);
        if (own !== null) push(to, length + STRIDE * hypot(dx, dz) * own, i);
      }
      for (const jump of jumps.get(i) ?? []) push(jump.to, length + jump.length, i);
    }
  }

  private index({ x, z }: Point) {
    const clamp = (value: number) => Math.min(this.side - 1, Math.max(0, Math.round((value + this.half) / STRIDE)));
    return clamp(z) * this.side + clamp(x);
  }

  private spot(i: number): Point {
    return { x: (i % this.side) * STRIDE - this.half, z: Math.floor(i / this.side) * STRIDE - this.half };
  }

  /** How long the way to a spot is, or Infinity if there is none. */
  lengthTo(spot: Point) {
    return this.lengths[this.index(spot)] ?? Infinity;
  }

  /** The way to a spot, from its start. */
  wayTo(spot: Point): Point[] {
    const way: Point[] = [];
    for (let i = this.index(spot); i >= 0; i = this.from[i] ?? -1) way.push(this.spot(i));
    return way.toReversed();
  }
}

/** Cuts the corners off a way, twice, and leaves out what isn't needed. */
export function smoothed(way: readonly Point[]): Point[] {
  let spots = [...way];
  for (let round = 0; round < 2; round++) {
    const cut: Point[] = [];
    for (let i = 1; i < spots.length; i++) {
      const [a, b] = [spots[i - 1], spots[i]];
      if (!a || !b) continue;
      cut.push({ x: a.x * 0.75 + b.x * 0.25, z: a.z * 0.75 + b.z * 0.25 });
      cut.push({ x: a.x * 0.25 + b.x * 0.75, z: a.z * 0.25 + b.z * 0.75 });
    }
    const [first, last] = [spots[0], spots.at(-1)];
    if (first && last) spots = [first, ...cut, last];
  }
  return spots.filter((spot, i) => {
    if (i === 0 || i === spots.length - 1) return true;
    const [a, b] = [spots[i - 1], spots[i + 1]];
    if (!a || !b) return true;
    // On a straight line between its neighbors
    return Math.abs((b.x - a.x) * (spot.z - a.z) - (b.z - a.z) * (spot.x - a.x)) > 0.01;
  });
}
