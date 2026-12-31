import { between, createRandom } from '../math/random';

type Corner = readonly [x: number, y: number, z: number];

/** The triangles of a ball with 80 sides. */
function makeBall(): [Corner, Corner, Corner][] {
  const t = (1 + Math.sqrt(5)) / 2;
  const unit = ([x, y, z]: Corner): Corner => {
    const length = Math.hypot(x, y, z);
    return [x / length, y / length, z / length];
  };
  const middle = (a: Corner, b: Corner) => unit([a[0] + b[0], a[1] + b[1], a[2] + b[2]]);

  // An icosahedron: its corners, and every three of them that are next to each other
  const corners = [-1, 1]
    .flatMap((a) =>
      [-t, t].flatMap((b): Corner[] => [
        [a, b, 0],
        [0, a, b],
        [b, 0, a],
      ]),
    )
    .map(unit);
  const isEdge = (a: Corner, b: Corner) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) < 1.1;
  const sides: [Corner, Corner, Corner][] = [];
  corners.forEach((a, i) => {
    corners.slice(i + 1).forEach((b, j) => {
      for (const c of corners.slice(i + j + 2)) {
        if (!isEdge(a, b) || !isEdge(b, c) || !isEdge(a, c)) continue;
        // Counterclockwise from the outside
        const out =
          a[0] * (b[1] * c[2] - b[2] * c[1]) + a[1] * (b[2] * c[0] - b[0] * c[2]) + a[2] * (b[0] * c[1] - b[1] * c[0]);
        sides.push(out > 0 ? [a, b, c] : [a, c, b]);
      }
    });
  });
  return sides.flatMap(([a, b, c]): [Corner, Corner, Corner][] => {
    const [ab, bc, ca] = [middle(a, b), middle(b, c), middle(c, a)];
    return [
      [a, ab, ca],
      [ab, b, bc],
      [ca, bc, c],
      [ab, bc, ca],
    ];
  });
}

const BALL = makeBall();

/** A bumpy ball of about 1 around, as the x, y and z of each triangle's corners. */
export function rockTriangles(seed: number) {
  const random = createRandom(seed);
  const pushes = new Map<string, number>();
  return BALL.flat().flatMap((corner) => {
    const key = corner.map((value) => value.toFixed(3)).join();
    const push = pushes.get(key) ?? between(random, 0.8, 1.12);
    pushes.set(key, push);
    return corner.map((value) => value * push);
  });
}

/** The rocks around the island: how each kind bulges, how long, high and wide it is, and how far it's out of the ground. */
const KINDS = [
  { seed: 3, size: [0.95, 0.72, 0.85], up: 0.14 },
  { seed: 9, size: [1.02, 0.55, 0.78], up: 0.1 },
  { seed: 16, size: [0.82, 0.84, 0.88], up: 0.16 },
  { seed: 27, size: [1, 0.64, 0.92], up: 0.08 },
  { seed: 34, size: [0.88, 0.7, 0.7], up: 0.12 },
] as const;

/** The triangles of each kind. */
export const ROCKS: readonly (readonly number[])[] = KINDS.map(({ seed, size, up }) =>
  rockTriangles(seed).map((value, i) => value * (size[i % 3] ?? 1) + (i % 3 === 1 ? up : 0)),
);

/** Their triangles seen from above, as what it takes to work out a height on them. */
const SLABS = ROCKS.map((rock) =>
  Array.from({ length: rock.length / 9 }, (_, i) => {
    const [ax = 0, ay = 0, az = 0, bx = 0, by = 0, bz = 0, cx = 0, cy = 0, cz = 0] = rock.slice(i * 9, i * 9 + 9);
    const [b, c] = [
      { x: bx - ax, y: by - ay, z: bz - az },
      { x: cx - ax, y: cy - ay, z: cz - az },
    ];
    return { ax, ay, az, b, c, area: b.x * c.z - c.x * b.z };
  }).filter(({ area }) => area !== 0),
);

/** How high a rock of some kind is at a spot, or null next to it. */
export function rockHeight(kind: number, x: number, z: number) {
  let highest: number | null = null;
  for (const { ax, ay, az, b, c, area } of SLABS[kind] ?? []) {
    const [dx, dz] = [x - ax, z - az];
    const alongB = (dx * c.z - c.x * dz) / area;
    const alongC = (b.x * dz - dx * b.z) / area;
    if (alongB < 0 || alongC < 0 || alongB + alongC > 1) continue;
    const y = ay + b.y * alongB + c.y * alongC;
    if (highest === null || y > highest) highest = y;
  }
  return highest;
}
