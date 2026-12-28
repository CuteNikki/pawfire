import * as THREE from 'three';

import type { Species } from '@campfire/shared';

import { headField, HEADS, SKULL } from '../cat-shapes';
import { join, mirrored, type Field } from '../sculpt';
import { onto } from '../sewing';

/** DRAFTS: thin things as meshes that are laid on what's below them: straps, masks and cloth that hangs. */
const { abs, atan2, cos, hypot, max, min, PI, sin } = Math;
const TURN = PI * 2;
const RAD = PI / 180;
type Spot = THREE.Vector3;
/** Which of the three levels is made. */
export const level = () => Number(Reflect.get(globalThis, 'draftLevel') ?? 0);
const at = <T>(of: readonly [T, T, T]) => of[level()]!;
/** How far apart rings of corners are, in metres. */
const STEP = [0.026, 0.052, 0.1] as const;

/** A head as straps lie on it: with its muzzle, cheeks and wool, but without ears that hang or stand off its sides. */
const grounds = new Map<Species, Field>();
export function groundOf(species: Species): Field {
  let field = grounds.get(species);
  if (!field) {
    const { muzzle, muzzleMelt, aside, crown } = HEADS[species];
    const face = join(muzzleMelt, SKULL, muzzle);
    field = !aside ? headField(species, true) : crown && !crown.horns ? join(0.05, face, mirrored(crown.field)) : face;
    grounds.set(species, field);
  }
  return field;
}

/** Where something is from outside, level with `y` and so many degrees around from the front to the left. */
export function around(field: Field, degrees: number, y: number, by = 0) {
  const [x, z] = [sin(degrees * RAD), cos(degrees * RAD)];
  let far = 0.7;
  for (let i = 0; i < 60; i++) {
    const off = field(x * far, y, z * far) - by;
    if (off < 0.00005) break;
    far -= off * 0.8;
  }
  return new THREE.Vector3(x * far, y, z * far);
}

/** Triangles facing out, with soft normals. `inside` is any spot they face away from, or none if they're already right. */
export function made(spots: Spot[], index: number[], under?: Under, fold: (corner: number) => number = () => 0) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute(
    'position',
    new THREE.Float32BufferAttribute(
      spots.flatMap(({ x, y, z }) => [x, y, z]),
      3,
    ),
  );
  geometry.setIndex(index);
  geometry.computeVertexNormals();
  const folds = Float32Array.from(spots, (_, i) => fold(i));
  if (!under) return geometry.setAttribute('fold', new THREE.BufferAttribute(folds, 1));
  const [position, normal] = [geometry.getAttribute('position').array, geometry.getAttribute('normal').array];
  const flat = (all: Spot[]) => all.flatMap(({ x, y, z }) => [x, y, z]);
  const whole = new THREE.BufferGeometry();
  whole.setAttribute('position', new THREE.Float32BufferAttribute([...position, ...flat(under.spots)], 3));
  whole.setAttribute('normal', new THREE.Float32BufferAttribute([...normal, ...flat(under.ways)], 3));
  whole.setAttribute('fold', new THREE.Float32BufferAttribute([...folds, ...under.folds], 1));
  return whole.setIndex([...index, ...under.index.map((corner) => corner + spots.length)]);
}
/**
 * The far side of something flat, which only the line around it is made of: at half its height, so that the line isn't in the fur. Its
 * edges face to the side, and the rest down.
 */
interface Under {
  spots: Spot[];
  ways: Spot[];
  folds: number[];
  index: number[];
}
const HALFWAY = 0.5;

export interface Band {
  /** From its middle to its edge, and how high it is above what it lies on, in metres. */
  half: number;
  thick: number;
  isClosed?: boolean;
  /** How deep its edges go into the fur. */
  sink?: number;
  /** How high up its line is, if not halfway: at its foot for what is seen along the ground, where halfway is in front of its side. */
  line?: number;
}
/** Its middle line, right on the ground: evenly spaced, and smooth. */
export function lineOn(ground: Field, spots: Spot[], isClosed: boolean, step = at(STEP)) {
  const curve = new THREE.CatmullRomCurve3(spots, isClosed, 'centripetal');
  const fine = curve.getSpacedPoints(160);
  if (isClosed) fine.pop();
  const count = fine.length;
  let line = fine.map((spot) => onto(ground, spot, 0).at);
  for (let round = 0; round < 10; round++) {
    line = line.map((spot, i) => {
      if (!isClosed && (i === 0 || i === count - 1)) return spot;
      const [before, after] = [line[(i + count - 1) % count]!, line[(i + 1) % count]!];
      return onto(ground, spot.clone().multiplyScalar(2).add(before).add(after).divideScalar(4), 0).at;
    });
  }
  const even = new THREE.CatmullRomCurve3(line, isClosed, 'centripetal');
  const steps = max(isClosed ? 8 : 3, Math.round(even.getLength() / step));
  const out = even.getSpacedPoints(steps);
  if (isClosed) out.pop();
  return out.map((spot) => onto(ground, spot, 0).at);
}
/** Which way is out of the ground, the same for spots close to each other: lumps don't tilt a strap. */
function outOf(ground: Field, line: Spot[], isClosed: boolean) {
  const count = line.length;
  const ways = line.map((spot) => onto(ground, spot, 0).out);
  return ways.map((way, i) => {
    const [before, after] = isClosed
      ? [ways[(i + count - 1) % count]!, ways[(i + 1) % count]!]
      : [ways[max(0, i - 1)]!, ways[min(count - 1, i + 1)]!];
    return way.clone().multiplyScalar(2).add(before).add(after).normalize();
  });
}
/** Across a strap: how far from its middle, as a share, and how high up, from edge to edge. */
const ACROSS = [
  [
    [-1, -1],
    [-1, 0.5],
    [-0.72, 0.95],
    [0, 1],
    [0.72, 0.95],
    [1, 0.5],
    [1, -1],
  ],
  [
    [-1, -1],
    [-0.92, 0.8],
    [0, 1],
    [0.92, 0.8],
    [1, -1],
  ],
  [
    [-1, 0.9],
    [1, 0.9],
  ],
] as const;
/** Rough heads come through what lies as close to them as to a smooth one. */
const HIGHER = [1, 1.1, 1.5] as const;
/** A strap along some spots, lying flat on the ground all the way with the same width and height everywhere. */
export function band(
  ground: Field,
  spots: Spot[],
  { half, thick: usual, isClosed = false, sink = 0.005, line: foot }: Band,
) {
  const thick = usual * at(HIGHER);
  // The line comes forward by as much as a share of how wide it is, and mustn't get in front of it
  const line0 = foot ?? (level() ? max(-0.004, thick - half * 0.42 - at([0, 0.003, 0.005])) : thick * HALFWAY);
  const line = lineOn(ground, spots, isClosed);
  const ways = outOf(ground, line, isClosed);
  const profile = at(ACROSS as any) as readonly (readonly [number, number])[];
  const [count, wide] = [line.length, profile.length];
  const under: Under = { spots: [], ways: [], folds: [], index: [] };
  const isEnd = (i: number) => !isClosed && (i === 0 || i === count - 1);
  const corners = line.flatMap((spot, i) => {
    const [before, after] = isClosed
      ? [line[(i + count - 1) % count]!, line[(i + 1) % count]!]
      : [line[max(0, i - 1)]!, line[min(count - 1, i + 1)]!];
    const aside = ways[i]!.clone().cross(after.clone().sub(before)).normalize();
    for (const side of [-1, 1]) {
      const edge = onto(ground, spot.clone().addScaledVector(aside, side * half), 0);
      under.spots.push(edge.at.addScaledVector(edge.out, line0));
      under.ways.push(aside.clone().multiplyScalar(side));
      under.folds.push(isEnd(i) ? 1 : 0);
    }
    return profile.map(([share, high]) => {
      const foot = onto(ground, spot.clone().addScaledVector(aside, share * half), 0);
      return foot.at.addScaledVector(foot.out, high < 0 ? -sink : high * thick);
    });
  });
  const index: number[] = [];
  for (let i = 0; i < (isClosed ? count : count - 1); i++) {
    const next = (i + 1) % count;
    for (let k = 0; k < wide - 1; k++) {
      const [a, b, c, d] = [i * wide + k, i * wide + k + 1, next * wide + k + 1, next * wide + k];
      index.push(a, c, b, a, d, c);
    }
    const [a, b, c, d] = [i * 2, i * 2 + 1, next * 2 + 1, next * 2];
    under.index.push(a, b, c, a, c, d);
  }
  if (!isClosed) {
    for (let k = 1; k < wide - 1; k++) {
      const last = (count - 1) * wide;
      index.push(0, k, k + 1, last, last + k + 1, last + k);
    }
  }
  const strap = made(corners, index, under, (corner) => (isEnd(Math.floor(corner / wide)) ? 1 : 0));
  strap.userData.rows = count;
  return strap;
}

/** A tube through some spots that's closed at both ends. */
export function pipe(path: Spot[], thick: number, steps: number, sides: number) {
  const curve = new THREE.CatmullRomCurve3(path, false, 'centripetal');
  const rows = steps + 2;
  const tube = new THREE.TubeGeometry(curve, rows, thick, sides);
  const [position, normal] = [tube.getAttribute('position'), tube.getAttribute('normal')];
  for (let i = 0; i <= rows; i++) {
    const middle = curve.getPointAt(i / rows);
    // The first and the last ring are a spot, and the ones next to them the edge around it
    const share = min(1, max(0, (i - 1) / steps));
    const place = curve.getPointAt(share);
    const isEnd = i === 0 || i === rows;
    const ahead = curve.getTangentAt(share).multiplyScalar(i < 2 ? -1 : i > rows - 2 ? 1 : 0);
    for (let k = 0; k <= sides; k++) {
      const n = i * (sides + 1) + k;
      const out = new THREE.Vector3().fromBufferAttribute(position, n).sub(middle);
      const spot = isEnd ? place : place.clone().add(out);
      position.setXYZ(n, spot.x, spot.y, spot.z);
      const way = isEnd ? ahead : new THREE.Vector3().fromBufferAttribute(normal, n).add(ahead).normalize();
      normal.setXYZ(n, way.x, way.y, way.z);
    }
  }
  tube.setAttribute('fold', new THREE.BufferAttribute(new Float32Array(position.count), 1));
  return tube;
}

// ---- Flat things with any outline
export type Flat = readonly [across: number, up: number];
/** The outline of a flat field that's seen whole from a middle, evenly spaced. */
export function traced(
  field: (x: number, y: number) => number,
  [mx, my]: Flat,
  step = at([0.019, 0.036, 0.075]),
): Flat[] {
  const fine = Array.from({ length: 360 }, (_, i): Flat => {
    const [x, y] = [cos((i / 360) * TURN), sin((i / 360) * TURN)];
    let [low, high] = [0, 0.6];
    for (let far = 0; far < 0.6; far += 0.004) {
      if (field(mx + x * far, my + y * far) > 0) {
        high = far;
        break;
      }
      low = far;
    }
    for (let n = 0; n < 16; n++) {
      const middle = (low + high) / 2;
      if (field(mx + x * middle, my + y * middle) > 0) high = middle;
      else low = middle;
    }
    return [mx + x * low, my + y * low];
  });
  const curve = new THREE.CatmullRomCurve3(
    fine.map(([x, y]) => new THREE.Vector3(x, y, 0)),
    true,
  );
  curve.arcLengthDivisions = 1440;
  const even = curve.getSpacedPoints(max(6, Math.round(curve.getLength() / step)));
  even.pop();
  return even.map(({ x, y }): Flat => [x, y]);
}
/** The same loop, so much further in (to its left, going around against the clock). */
function inset(loop: Flat[], by: number): Flat[] {
  return loop.map(([x, y], i) => {
    const [[ax, ay], [bx, by2]] = [loop[(i + loop.length - 1) % loop.length]!, loop[(i + 1) % loop.length]!];
    const long = hypot(bx - ax, by2 - ay) || 1;
    return [x - ((by2 - ay) / long) * by, y + ((bx - ax) / long) * by];
  });
}
const isIn = (loop: Flat[], x: number, y: number) => {
  let inside = false;
  for (let i = 0, j = loop.length - 1; i < loop.length; j = i++) {
    const [[ax, ay], [bx, by]] = [loop[i]!, loop[j]!];
    if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
  }
  return inside;
};
/** Triangles between spots, as even as they can be. */
function delaunay(spots: Flat[]) {
  const all: Flat[] = [...spots, [-10, -10], [10, -10], [0, 14]];
  const count = spots.length;
  let triangles: [number, number, number][] = [[count, count + 1, count + 2]];
  const holds = ([a, b, c]: [number, number, number], [x, y]: Flat) => {
    const [[ax, ay], [bx, by], [cx, cy]] = [a, b, c].map((i) => [all[i]![0] - x, all[i]![1] - y] as const) as [
      Flat,
      Flat,
      Flat,
    ];
    return (
      (ax * ax + ay * ay) * (bx * cy - cx * by) -
        (bx * bx + by * by) * (ax * cy - cx * ay) +
        (cx * cx + cy * cy) * (ax * by - bx * ay) >
      0
    );
  };
  for (let i = 0; i < count; i++) {
    const [x, y] = all[i]!;
    // Never four on one circle
    const spot: Flat = [x + sin(i * 12.9) * 1e-7, y + sin(i * 78.2) * 1e-7];
    const gone = triangles.filter((one) => holds(one, spot));
    const edges = gone.flatMap(
      ([a, b, c]) =>
        [
          [a, b],
          [b, c],
          [c, a],
        ] as [number, number][],
    );
    const kept = edges.filter(([a, b]) => !edges.some(([c, d]) => c === b && d === a));
    triangles = triangles.filter((one) => !gone.includes(one)).concat(kept.map(([a, b]) => [a, b, i]));
  }
  return triangles.filter((one) => one.every((i) => i < count));
}
export interface Sheet {
  /** Where a spot of it is, so high above the ground. */
  place: (across: number, up: number, by: number) => Spot;
  outline: Flat[];
  holes?: Flat[][];
  thick: number;
  sink?: number;
  /** How round its edges are, in metres. */
  round?: number;
  /** How far up its far side is, as a share. */
  half?: number;
  /** How far in its far side goes on. */
  under?: number;
  /** How much thicker it is somewhere. */
  more?: (across: number, up: number) => number;
}
/** Something flat with round edges lying on the ground. */
export function sheet({
  place,
  outline,
  holes = [],
  thick,
  sink = 0.005,
  round = min(0.007, thick * 0.8),
  under: wide = 0.012,
  half = HALFWAY,
  more = () => 0,
}: Sheet) {
  const loops = [outline, ...holes.map((hole) => [...hole].reverse())];
  const rows = at<[number, number][]>([
    [
      [0, -1],
      [0, 0.5],
      [0.3, 0.85],
      [1, 1],
    ],
    [
      [0, -1],
      [0, 0.6],
      [0.8, 1],
    ],
    [
      [0, -1],
      [0.5, 0.95],
    ],
  ]);
  const corners: Spot[] = [];
  const index: number[] = [];
  const flat: Flat[] = [];
  const flatCorner: number[] = [];
  const high = (x: number, y: number, share: number) => (share < 0 ? -sink : share * (thick + more(x, y)));
  const innermost: Flat[][] = [];
  const under: Under = { spots: [], ways: [], folds: [], index: [] };
  for (const loop of loops) {
    const first = corners.length;
    rows.forEach(([deep, share], r) => {
      const ring = inset(loop, deep * round);
      if (r === rows.length - 1) innermost.push(ring);
      ring.forEach(([x, y]) => {
        if (r === rows.length - 1) {
          flat.push([x, y]);
          flatCorner.push(corners.length);
        }
        corners.push(place(x, y, high(x, y, share)));
      });
    });
    const n = loop.length;
    const base = under.spots.length;
    const rim = loop.map(([x, y]) => place(x, y, high(x, y, half)));
    const deeper = inset(loop, wide).map(([x, y]) => place(x, y, high(x, y, half)));
    under.spots.push(...rim, ...deeper);
    under.ways.push(
      ...rim.map((spot, i) => {
        const out = place(...loop[i]!, high(...loop[i]!, half) + 0.004)
          .sub(spot)
          .normalize();
        const way = spot.clone().sub(deeper[i]!);
        return way.addScaledVector(out, -way.dot(out)).normalize();
      }),
      ...deeper.map((spot, i) =>
        spot
          .clone()
          .sub(place(...inset(loop, wide)[i]!, high(...loop[i]!, half) + 0.004))
          .normalize(),
      ),
    );
    under.folds.push(...Array(n * 2).fill(0));
    for (let i = 0; i < n; i++) {
      const [a, b] = [base + i, base + ((i + 1) % n)];
      under.index.push(a, b + n, b, a, a + n, b + n);
    }
    for (let r = 0; r < rows.length - 1; r++)
      for (let i = 0; i < n; i++) {
        const [a, b] = [first + r * n + i, first + r * n + ((i + 1) % n)];
        index.push(a, b, b + n, a, b + n, a + n);
      }
  }
  const [xs, ys] = [outline.map(([x]) => x), outline.map(([, y]) => y)];
  const gap = at([0.026, 0.045, 0.085]);
  const [whole, ...open] = innermost as [Flat[], ...Flat[][]];
  const near = flat.slice();
  for (let j = 0, y = min(...ys); y < max(...ys); j++, y += gap * 0.866) {
    for (let x = min(...xs) + (j % 2) * gap * 0.5; x < max(...xs); x += gap) {
      if (
        !isIn(whole, x, y) ||
        open.some((hole) => isIn(hole, x, y)) ||
        near.some(([a, b]) => hypot(a - x, b - y) < gap * 0.62)
      )
        continue;
      flat.push([x, y]);
      flatCorner.push(corners.length);
      corners.push(place(x, y, high(x, y, 1)));
    }
  }
  for (const [a, b, c] of delaunay(flat)) {
    const [x, y] = [0, 1].map((k) => (flat[a]![k]! + flat[b]![k]! + flat[c]![k]!) / 3) as [number, number];
    if (!isIn(whole, x, y) || open.some((hole) => isIn(hole, x, y))) continue;
    index.push(flatCorner[a]!, flatCorner[b]!, flatCorner[c]!);
  }
  return made(corners, index, under);
}
/** How many metres around a head one degree is, for flat things that go around it. */
export const DEGREE = 0.3 * RAD;
/** Places a flat thing on a head by how far around it is, in metres, and how high. */
export const onSides = (ground: Field) => (across: number, up: number, by: number) => {
  const foot = onto(ground, around(ground, across / DEGREE, up), 0);
  return foot.at.addScaledVector(foot.out, by);
};
/** Places one on the ground around a spot on it, turned by so many radians. */
export function onSpot(ground: Field, middle: Spot, turn = 0) {
  const { at: foot, out } = onto(ground, middle, 0);
  const across = new THREE.Vector3(0, 1, 0).cross(out).normalize().applyAxisAngle(out, turn);
  const up = out.clone().cross(across);
  return (x: number, y: number, by: number) => {
    const spot = onto(ground, foot.clone().addScaledVector(across, x).addScaledVector(up, y), 0);
    return spot.at.addScaledVector(spot.out, by);
  };
}

// ---- Cloth that hangs
export interface Drape {
  /** How far out it is around the body, by the angle from the front to the left and by how far down it is, from 0 to 1. */
  far: (angle: number, down: number) => number;
  /** How high its upper and its lower edge are. */
  top: (angle: number) => number;
  low: (angle: number) => number;
  thick: number;
  /** Where it's open, as angles: from the one to the other. All the way around if left out. */
  from?: number;
  to?: number;
  /** How far up its inside goes on, as a share. It closes with the outside there, or its line would come through it. */
  lining?: number;
  deep?: number;
  around?: readonly [number, number, number];
  rows?: readonly [number, number, number];
  middle?: number;
}
/** Any more would be a strip of ink. */
export const NO_LINE = 0.94;
/** A skirt, a coat's lower half or a cape: one cloth with an inside and a thick round hem. */
export function drape({
  far,
  top,
  low,
  thick,
  from = 0,
  to = TURN,
  lining = 0.55,
  deep = 0.92,
  around: steps = [66, 36, 20],
  rows = [9, 5, 3],
  middle = 0,
}: Drape) {
  const isClosed = to - from > TURN - 0.001;
  const [n, m] = [at(steps), at(rows)];
  const columns = isClosed ? n : n + 1;
  const outside = Array.from({ length: m }, (_, i) => (i / (m - 1)) ** 0.9 * 0.985);
  /** Down its outside, around the hem and up its inside again, with corners right behind the others: how far down, and how far in. */
  const way: [number, number][] = [
    ...outside.map((down): [number, number] => [down, 0]),
    ...at<[number, number][]>([
      [
        [1, 0.25],
        [1, 0.75],
      ],
      [[1, 0.5]],
      [],
    ]),
    ...outside
      .filter((down) => down > 1 - lining)
      .reverse()
      .map((down, i, all): [number, number] => [down, i < all.length - 1 ? 1 : 0.08]),
  ];
  const spot = (angle: number, down: number, inside: number) => {
    const y = top(angle) + (low(angle) - top(angle)) * down;
    const out = far(angle, min(1, down)) - inside * thick;
    return new THREE.Vector3(sin(angle) * out, y, cos(angle) * out * deep + middle);
  };
  const corners: Spot[] = [];
  for (let i = 0; i < columns; i++)
    for (const [down, inside] of way) corners.push(spot(from + ((to - from) * i) / n, down, inside));
  const wide = way.length;
  const index: number[] = [];
  for (let i = 0; i < (isClosed ? n : n); i++) {
    const next = (i + 1) % columns;
    for (let k = 0; k < wide - 1; k++) {
      const [a, b, c, d] = [i * wide + k, i * wide + k + 1, next * wide + k + 1, next * wide + k];
      index.push(a, b, c, a, c, d);
    }
  }
  if (!isClosed) {
    // Its front edges
    const lastIn = wide - 1;
    for (const [column, isFirst] of [
      [0, true],
      [n, false],
    ] as const) {
      const base = column * wide;
      for (let k = 0; k < wide >> 1; k++) {
        const [a, b, c, d] = [base + k, base + k + 1, base + max(k + 1, lastIn - k - 1), base + max(k + 1, lastIn - k)];
        if (isFirst) index.push(a, c, b, a, d, c);
        else index.push(a, b, c, a, c, d);
      }
    }
  }
  // Its inside has no line but right at the hem, or that would come through in spots
  const hemmed = m + at([2, 1, 0]) + 1;
  return made(corners, index, undefined, (corner) => (corner % wide >= hemmed ? NO_LINE : 0));
}
const FOLDS = { uneven: 0.35, by: 3 };
/** Where the valleys of so many folds are, as angles. */
export const valleys = (times: number) =>
  Array.from({ length: times }, (_, k) => {
    const wanted = (k * TURN) / times;
    let angle = wanted;
    for (let i = 0; i < 20; i++) angle = wanted - (FOLDS.uneven / times) * sin(angle * FOLDS.by);
    return angle;
  });
/** A soft darker stroke in a valley, thin at both ends, from so far down to the hem. */
export function crease({ far, top, low, deep = 0.92, middle = 0 }: Drape, angle: number, from: number, wide = 0.0062) {
  const corners: Spot[] = [];
  const index: number[] = [];
  const rows = 6;
  for (let i = 0; i <= rows; i++) {
    const down = from + (0.97 - from) * (i / rows);
    const y = top(angle) + (low(angle) - top(angle)) * down;
    const half = wide * (i / rows) ** 0.7;
    for (const side of [-1, 1]) {
      const turned = angle + (side * half) / far(angle, down);
      const out = far(turned, down) + 0.0016;
      corners.push(new THREE.Vector3(sin(turned) * out, y, cos(turned) * out * deep + middle));
    }
    if (i) index.push(i * 2 - 2, i * 2, i * 2 + 1, i * 2 - 2, i * 2 + 1, i * 2 - 1);
  }
  return made(corners, index, undefined, () => NO_LINE);
}
/**
 * Folds of cloth all around, from -1 in between two to 1: round on the outside, with narrow valleys. Not all are as wide, but they're the
 * same on both sides.
 */
export function folds(angle: number, times: number) {
  const { uneven, by } = FOLDS;
  const moved = angle + (uneven / times) * sin(angle * by);
  return 1 - 2 * abs(sin((moved * times) / 2 + PI / 2)) ** 5 * (1 - uneven * 0.5 + uneven * 0.5 * cos(angle * 2));
}
/** The furthest a body reaches in a direction, level with `y`. */
export function reach(field: Field, angle: number, y: number, by: number, deep = 0.92, middle = 0) {
  const [x, z] = [sin(angle), cos(angle) * deep];
  let far = 0.45;
  for (let i = 0; i < 40; i++) far -= (field(x * far, y, z * far + middle) - by) * 0.8;
  return max(0, far);
}
export const smooth = (value: number, from: number, to: number) => THREE.MathUtils.smoothstep(value, from, to);
export { abs, atan2, cos, hypot, max, min, PI, sin, TURN };
