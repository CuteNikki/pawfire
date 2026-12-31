import { beside, type Point } from '../land/props';
import { atan2, hypot } from './exact';

/** Below 0 if the way from `a` over `b` to `c` turns one way, and above it for the other. */
const turnAt = (a: Point, b: Point, c: Point) => (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x);

/** Half of the outline, from one end of the sorted spots to the other. */
function half(spots: readonly Point[]) {
  const found: Point[] = [];
  for (const spot of spots) {
    for (;;) {
      const [a, b] = [found.at(-2), found.at(-1)];
      if (!a || !b || turnAt(a, b, spot) > 0) break;
      found.pop();
    }
    found.push(spot);
  }
  return found.slice(0, -1);
}

/**
 * What a rubber band around an island would look like: straight across every bay, so that what goes along it doesn't
 * wind in and out with the coast.
 */
export class Outline {
  private sides: readonly { from: Point; to: Point; length: number }[];

  constructor(spots: readonly Point[]) {
    const sorted = spots.toSorted((a, b) => a.x - b.x || a.z - b.z);
    const corners = [...half(sorted), ...half(sorted.toReversed())];
    this.sides = corners.map((from, i) => {
      const to = corners[(i + 1) % corners.length] ?? from;
      return { from, to, length: hypot(to.x - from.x, to.z - from.z) };
    });
  }

  /** How many metres a spot is outside of it, or 0 inside. */
  distanceTo({ x, z }: Point) {
    let least = Infinity;
    let isInside = true;
    for (const { from, to, length } of this.sides) {
      if (turnAt(from, to, { x, z }) < 0) isInside = false;
      const along = ((x - from.x) * (to.x - from.x) + (z - from.z) * (to.z - from.z)) / (length * length);
      const part = Math.min(1, Math.max(0, along));
      least = Math.min(least, hypot(x - from.x - (to.x - from.x) * part, z - from.z - (to.z - from.z) * part));
    }
    return isInside ? 0 : least;
  }

  /** Where someone goes on along the edge who would get further out than that: the closest spot that isn't. */
  broughtIn({ x, z }: Point, out: number): Point {
    let least = Infinity;
    let near: Point = { x: 0, z: 0 };
    for (const { from, to, length } of this.sides) {
      const [dx, dz] = [to.x - from.x, to.z - from.z];
      const part = Math.min(1, Math.max(0, ((x - from.x) * dx + (z - from.z) * dz) / (length * length)));
      const on = { x: from.x + dx * part, z: from.z + dz * part };
      const far = hypot(x - on.x, z - on.z);
      if (far >= least) continue;
      least = far;
      near = on;
    }
    return { x: near.x + ((x - near.x) * out) / least, z: near.z + ((z - near.z) * out) / least };
  }

  /** Spots all around it, `out` metres outside of it and about `every` so many metres. */
  around(out: number, every: number) {
    const total = this.sides.reduce((sum, { length }) => sum + length, 2 * Math.PI * out);
    const count = Math.round(total / every);
    const step = total / count;
    const found: Point[] = [];
    /** How far it is to the next one. */
    let left = 0;
    this.sides.forEach(({ from, to, length }, i) => {
      const facing = atan2(to.z - from.z, -(to.x - from.x));
      for (; left < length; left += step) {
        const part = left / length;
        const on = { x: from.x + (to.x - from.x) * part, z: from.z + (to.z - from.z) * part };
        found.push(beside(on, facing, out));
      }
      left -= length;
      // Around the corner
      const next = this.sides[(i + 1) % this.sides.length];
      if (!next) return;
      const ahead = atan2(next.to.z - next.from.z, -(next.to.x - next.from.x));
      const turn = (((facing - ahead) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2);
      for (; left < turn * out; left += step) found.push(beside(to, facing - left / out, out));
      left -= turn * out;
    });
    // Rounding may lead back to the first one
    return found.slice(0, count);
  }
}
