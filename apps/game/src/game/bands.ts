import * as THREE from 'three';

import type { Field } from './sculpt';
import { INK, onto, piece } from './sewing';

/** Straps and strips of ink as meshes that are laid on what's below them: smooth all along, however thin they are. */
const { max, min } = Math;
type Spot = THREE.Vector3;
/** How far apart rings of corners are at each level, in metres. */
export const STEP = [0.026, 0.052, 0.1] as const;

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
export interface Under {
  spots: Spot[];
  ways: Spot[];
  folds: number[];
  index: number[];
}
export const HALFWAY = 0.5;

export interface Band {
  /** From its middle to its edge, and how high it is above what it lies on, in metres. */
  half: number;
  thick: number;
  isClosed?: boolean;
  /** How deep its edges go into the fur. */
  sink?: number;
  /** How high up its line is, if not halfway: at its foot for what is seen along the ground from its side, where halfway is in front of that. */
  line?: number;
  /** 0 for the finest one, up to 2. */
  level?: number;
}
/** Its middle line, right on the ground: evenly spaced, and smooth. */
export function lineOn(ground: Field, spots: Spot[], isClosed: boolean, step: number = STEP[0]) {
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
/** The roughest one of something that's seen from its side, where a flat one would be gone. */
const ROOF = [
  [-1, -1],
  [0, 1.1],
  [1, -1],
] as const;
/** Rough heads come through what lies as close to them as to a smooth one. */
const HIGHER = [1, 1.1, 1.5] as const;
/** A strap along some spots, lying flat on the ground all the way with the same width and height everywhere. */
export function band(
  ground: Field,
  spots: Spot[],
  { half, thick: usual, isClosed = false, sink = 0.005, line: foot, level = 0 }: Band,
) {
  const at = <T>(of: readonly [T, T, T]) => of[level]!;
  const thick = usual * at(HIGHER);
  // The line comes forward by as much as a share of how wide it is, and mustn't get in front of it
  const line0 = foot ?? (level ? max(-0.004, thick - half * 0.42 - at([0, 0.003, 0.005])) : thick * HALFWAY);
  const line = lineOn(ground, spots, isClosed, at(STEP));
  const ways = outOf(ground, line, isClosed);
  const profile = (foot !== undefined && level === 2 ? ROOF : at(ACROSS as any)) as readonly (readonly [
    number,
    number,
  ])[];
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

/** How high above the fur ink on it is, and how wide a strip of it is, in metres. */
export const FOOT = 0.004;
const WIDE = 0.0105;
const UNDERNEATH = 0.004;
/** Triangles of ink facing out. Drawn with the lines, and nothing else: see `rim` in sewing.ts. */
export function inked(corners: THREE.Vector3[], index: number[]) {
  const strip = made(corners, index, undefined, () => 1);
  const normal = strip.getAttribute('normal');
  for (let i = 0; i < normal.count; i++) normal.setXYZ(i, 0, -1, 0);
  return piece(strip, 'own', INK);
}
/**
 * A line on the ground next to the edge of something that stands on it, along `foot`. `aside` is which way is away from that. It begins
 * a little underneath, and there's none where there's no `foot`.
 */
export function inkAlong(
  ground: Field,
  foot: (Spot | undefined)[],
  aside: (spot: Spot, i: number) => Spot,
  isClosed = true,
  wide = WIDE,
) {
  const corners = foot.flatMap((one, i) => {
    if (!one) return [new THREE.Vector3(), new THREE.Vector3()];
    const { at: inner, out } = onto(ground, one, 0);
    const way = aside(one, i).clone().normalize();
    way.addScaledVector(out, -way.dot(out)).normalize();
    return [-UNDERNEATH, wide].map((by) => {
      const spot = onto(ground, inner.clone().addScaledVector(way, by), 0);
      return spot.at.addScaledVector(spot.out, FOOT);
    });
  });
  const n = foot.length;
  const index = Array.from({ length: isClosed ? n : n - 1 }, (_, i) => {
    const j = (i + 1) % n;
    return foot[i] && foot[j] ? [i * 2, j * 2, j * 2 + 1, i * 2, j * 2 + 1, i * 2 + 1] : [];
  }).flat();
  // Whichever way around it goes, it faces out of the ground
  const [a, b, c] = [corners[index[0]!]!, corners[index[1]!]!, corners[index[2]!]!];
  const facing = b.clone().sub(a).cross(c.clone().sub(a));
  if (facing.dot(onto(ground, a, 0).out) > 0) index.reverse();
  return inked(corners, index);
}
/** The same next to a strap along `line`, `half` as wide as that, on the side that's more `towards` somewhere. */
export function inkBeside(ground: Field, line: Spot[], half: number, towards: Spot, wide = 0.0145) {
  const ways = line.map((spot, i) => {
    const along = line[min(line.length - 1, i + 1)]!.clone().sub(line[max(0, i - 1)]!);
    const aside = along.cross(onto(ground, spot, 0).out).normalize();
    return aside.dot(towards) < 0 ? aside.negate() : aside;
  });
  const foot = line.map((spot, i) => spot.clone().addScaledVector(ways[i]!, half));
  return inkAlong(ground, foot, (_, i) => ways[i]!, false, wide);
}
/** The same on both sides of a strap, whichever way that goes. */
export function inkBothSides(ground: Field, line: Spot[], half: number, isClosed: boolean) {
  const count = line.length;
  const ways = line.map((spot, i) => {
    const before = line[isClosed ? (i + count - 1) % count : max(0, i - 1)]!;
    const after = line[isClosed ? (i + 1) % count : min(count - 1, i + 1)]!;
    return after
      .clone()
      .sub(before)
      .cross(onto(ground, spot, 0).out)
      .normalize();
  });
  return [1, -1].map((side) => {
    const foot = line.map((spot, i) => spot.clone().addScaledVector(ways[i]!, half * side));
    return inkAlong(ground, foot, (_, i) => ways[i]!.clone().multiplyScalar(side), isClosed);
  });
}
/** The line right below an edge that something is far behind: hanging down from it all around. */
export function inkBelow(edge: Spot[], down: number) {
  const corners = edge.flatMap((spot) => [spot, spot.clone().setY(spot.y - down)]);
  const n = edge.length;
  const index = edge.flatMap((_, i) => {
    const j = (i + 1) % n;
    return [i * 2, j * 2, j * 2 + 1, i * 2, j * 2 + 1, i * 2 + 1];
  });
  return inked(corners, index);
}
