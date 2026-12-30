// What the drawn line around a character has to know about each corner of a shape: see outline.gdshaderinc.
type Numbers = ArrayLike<number>;
/** The roundest that's told apart, in metres. */
export const ROUNDEST = 0.05;
/** So much a corner may lie off what's behind a surface before it counts, in metres: they aren't exact. */
const OFF = 0.0002;
const CELL = 0.02;

/** Things by which cells of space they are in. */
class Cells {
  private cells = new Map<number, number[]>();
  private key = (u: number, v: number, w: number) => (u + 512) * 1048576 + (v + 512) * 1024 + w + 512;
  static of = (metres: number) => Math.floor(metres / CELL);
  add(thing: number, low: readonly number[], high: readonly number[]) {
    for (let u = Cells.of(low[0]!); u <= Cells.of(high[0]!); u++) {
      for (let v = Cells.of(low[1]!); v <= Cells.of(high[1]!); v++) {
        for (let w = Cells.of(low[2]!); w <= Cells.of(high[2]!); w++) {
          const key = this.key(u, v, w);
          const there = this.cells.get(key);
          if (there) there.push(thing);
          else this.cells.set(key, [thing]);
        }
      }
    }
  }
  at = (u: number, v: number, w: number) => this.cells.get(this.key(u, v, w)) ?? [];
}

/** Tells for each corner of a piece on its own how round it is there. */
export function roundOf(position: Numbers, normal: Numbers) {
  const corners = new Cells();
  const spot = (i: number) => [position[i * 3]!, position[i * 3 + 1]!, position[i * 3 + 2]!] as const;
  for (let i = 0; i < position.length / 3; i++) corners.add(i, spot(i), spot(i));

  /**
   * The radius of the largest ball that lies in the piece and touches its surface at a corner, in metres: half of how thick something
   * flat is, and how round something round is.
   */
  function ball(i: number) {
    const [x, y, z] = spot(i);
    const [a, b, c] = [normal[i * 3]!, normal[i * 3 + 1]!, normal[i * 3 + 2]!];
    let radius = ROUNDEST;
    const middle = [x - a * radius, y - b * radius, z - c * radius] as const;
    const [low, high] = [middle.map((at) => Cells.of(at - ROUNDEST)), middle.map((at) => Cells.of(at + ROUNDEST))];
    for (let u = low[0]!; u <= high[0]!; u++) {
      for (let v = low[1]!; v <= high[1]!; v++) {
        for (let w = low[2]!; w <= high[2]!; w++) {
          for (const other of corners.at(u, v, w)) {
            const [p, q, r] = [x - position[other * 3]!, y - position[other * 3 + 1]!, z - position[other * 3 + 2]!];
            const deep = p * a + q * b + r * c - OFF;
            if (deep > 0) radius = Math.min(radius, (p * p + q * q + r * r) / (2 * deep));
          }
        }
      }
    }
    return radius;
  }

  return ball;
}
