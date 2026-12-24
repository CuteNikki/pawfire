import * as THREE from 'three';

import type { Shape } from './catches';
import { painted } from './toon';

const COLORS = {
  back: '#4f8ca8',
  belly: '#f7f6f2',
  mouth: '#d9737c',
  teeth: '#ffffff',
  eyes: '#1d1a22',
  shine: '#ffffff',
};

/**
 * Its body from the nose to the tail: how far along it is, how high its back and its belly are there, and half its
 * width. All in 500ths of its length, as on a drawing from its side, with y down and its nose at 0.
 */
const BODY = [
  [0, 252, 252, 0],
  [4, 238, 264, 20],
  [14, 229, 277, 35],
  [30, 222, 293, 46],
  [52, 215, 309, 57],
  [80, 209, 323, 67],
  [120, 204, 331, 74],
  [170, 200, 333, 78],
  [220, 200, 331, 73],
  [270, 212, 325, 56],
  [320, 232, 315, 40],
  [370, 243, 303, 27],
  [410, 248, 292, 18],
  [445, 251, 284, 12],
  [465, 262, 274, 4],
] as const;
/** Where the white of its belly ends. */
const SEAM = [
  [0, 262],
  [50, 279],
  [110, 290],
  [240, 302],
  [335, 320],
  [360, 400],
] as const;
/** Fins, from the body to the tip: how high, from where to where along the body, and half as thick. */
const BACK_FIN = [
  [214, 190, 290, 22],
  [184, 203, 284, 17],
  [158, 214, 281, 13],
  [134, 224, 279, 11],
  [108, 236, 274, 9],
  [88, 247, 268, 6],
] as const;
const SMALL_FIN = [
  [254, 336, 376, 8],
  [236, 354, 372, 5],
  [218, 368, 374, 2],
] as const;
const TAIL_UP = [
  [270, 422, 474, 10],
  [245, 439, 480, 9],
  [222, 460, 487, 7],
  [200, 478, 493, 5],
  [186, 491, 498, 2],
] as const;
const TAIL_DOWN = [
  [262, 422, 474, 10],
  [285, 442, 480, 9],
  [305, 463, 489, 7],
  [322, 480, 497, 5],
  [332, 493, 500, 2],
] as const;
/** The same for those at its sides, but how far out they are, and how high last. */
const SIDE_FIN = [
  [50, 166, 238, 14, 294],
  [85, 170, 234, 13, 296],
  [110, 183, 246, 11, 304],
  [135, 203, 266, 9, 314],
  [152, 228, 288, 7, 321],
  [163, 255, 296, 5, 326],
  [168, 280, 297, 2, 329],
] as const;
/** The corners of its mouth are this far out, and that's how far along its lips are in the middle and there. */
const MOUTH = { corner: 60, upper: 24, lower: 60, end: 88 };
const TOOTH = { width: 12, height: 10 };
/**
 * Its back fin can't stand up on its own, so its tip flops over like a folded ear: from how far up, how tightly, and by
 * how many radians.
 */
const FLOP = { from: 48, radius: 14, most: 2.55 };
/** The last part of a fin is round. */
const ROUND = 0.16;
/** How much of the picture of its skin the skin takes up, as the corners are for everything else. */
const SPREAD = 0.75;
const EYE = { along: 69, up: 272, size: 11 };

const x = (along: number) => 0.5 - along / 500;
const y = (up: number) => (260 - up) / 500;

/** Reads a table at any part of the way through it, from 0 to 1, without corners in between. */
function reader(rows: readonly (readonly number[])[]) {
  const columns = (rows[0] ?? []).map((_, column) => rows.map((row) => row[column] ?? 0));
  return (part: number) => {
    const at = THREE.MathUtils.clamp(part, 0, 1) * (rows.length - 1);
    const from = Math.min(Math.floor(at), rows.length - 2);
    return columns.map((values) => {
      const value = (i: number) => values[THREE.MathUtils.clamp(i, 0, values.length - 1)] ?? 0;
      return catmullRom(at - from, value(from - 1), value(from), value(from + 1), value(from + 2));
    });
  };
}

function catmullRom(t: number, a: number, b: number, c: number, d: number) {
  const [v0, v1] = [(c - a) / 2, (d - b) / 2];
  return (2 * b - 2 * c + v0 + v1) * t ** 3 + (-3 * b + 3 * c - 2 * v0 - v1) * t ** 2 + v0 * t + b;
}

const body = reader(BODY);

/** A spot on its skin: `part` of the way to the tail, and `around` from 0 under its belly to 1 on its back. */
function skinAt(part: number, around: number) {
  const [along = 0, back = 0, belly = 0, half = 0] = body(part);
  // It lies on a flat belly, and is widest low down
  const widest = belly + (back - belly) * 0.4;
  const angle = around * Math.PI;
  const [cos, sin] = [Math.cos(angle), Math.sin(angle)];
  const up = cos > 0 ? widest + (belly - widest) * cos ** 0.8 : widest + (back - widest) * -cos;
  return { along, up, out: Math.max(0, half) * sin ** (cos > 0 ? 0.7 : 0.9) };
}

const seamAt = (along: number) => {
  const next = Math.max(
    1,
    SEAM.findIndex(([at]) => at > along),
  );
  const [from, to] = [SEAM[next - 1] ?? SEAM[0], SEAM[next] ?? SEAM[0]];
  return THREE.MathUtils.mapLinear(along, from[0], to[0], from[1], to[1]);
};

/** The color of its skin. */
function colorAt(part: number, around: number) {
  const { along, up, out } = skinAt(part, around);
  if (along > 335 || up < seamAt(along)) return COLORS.back;
  const side = out / MOUTH.corner;
  if (around < 0.5 && side < 1) {
    // Under its snout, a crescent with teeth along both lips
    const upper = MOUTH.upper + (MOUTH.end - MOUTH.upper) * side ** 2;
    const lower = MOUTH.lower + (MOUTH.end - MOUTH.lower) * side ** 2;
    if (along > upper && along < lower) {
      const tooth = Math.abs(((out / TOOTH.width) % 1) - 0.5) * 2;
      const lip = Math.min(along - upper, lower - along);
      // Smaller ones towards its corners
      return lip < Math.min(TOOTH.height, (lower - upper) * 0.32) * tooth ? COLORS.teeth : COLORS.mouth;
    }
  }
  return COLORS.belly;
}

/** Rings from one end to the other, closed at both. `spot` puts a `part` of the way and of the way around somewhere. */
function tube(rings: number, corners: number, spot: (part: number, turn: number) => THREE.Vector3) {
  const places: number[] = [];
  const index: number[] = [];
  for (let ring = 0; ring <= rings; ring++) {
    for (let corner = 0; corner <= corners; corner++) places.push(...spot(ring / rings, corner / corners).toArray());
    if (ring === rings) continue;
    for (let corner = 0; corner < corners; corner++) {
      const a = ring * (corners + 1) + corner;
      const b = a + corners + 1;
      index.push(a, a + 1, b, b, a + 1, b + 1);
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute(new Float32Array((places.length / 3) * 2), 2));
  geometry.setIndex(index);
  geometry.computeVertexNormals();
  return geometry;
}

/** Where a spot on a fin ends up that is `up` from its lowest row, and `over` to its side, if the fin flops over. */
function flop(up: number, over: number) {
  const { from, radius, most } = FLOP;
  const bent = THREE.MathUtils.clamp((up - from) / radius, 0, most);
  const rest = Math.max(0, up - from - most * radius);
  const [sin, cos] = [Math.sin(bent), Math.cos(bent)];
  return {
    up: Math.min(up, from) + radius * sin + rest * cos - over * sin,
    over: radius * (1 - cos) + rest * sin + over * cos,
  };
}

/** A fin that goes from one end of a table to the other, and is round at its tip. */
function fin(rows: readonly (readonly number[])[], side = 0, flops = false) {
  const row = reader(rows);
  const flips = side ? side > 0 : (rows.at(-1)?.[0] ?? 0) > (rows[0]?.[0] ?? 0);
  const geometry = tube(28, 16, (part, turn) => {
    const [away = 0, from = 0, to = 0, thick = 0, up = 0] = row(part);
    const angle = (flips ? -turn : turn) * Math.PI * 2;
    const open = Math.sqrt(1 - Math.max(0, (part - 1 + ROUND) / ROUND) ** 2);
    const along = (from + to) / 2 + (Math.cos(angle) * (to - from) * open) / 2;
    const over = (Math.sin(angle) * thick * open) / 500;
    if (flops) {
      const root = rows[0]?.[0] ?? 0;
      const spot = flop(root - away, over * 500);
      return new THREE.Vector3(x(along), y(root - spot.up), spot.over / 500);
    }
    return side
      ? new THREE.Vector3(x(along), y(up) + over, (side * away) / 500)
      : new THREE.Vector3(x(along), y(away), over);
  });
  return painted(geometry, COLORS.back);
}

function ball(along: number, up: number, out: number, size: readonly [number, number, number], color: string) {
  const [width, height, depth] = size;
  return painted(
    new THREE.SphereGeometry(1, 14, 10).scale(width, height, depth).translate(x(along), y(up), out / 500),
    color,
  );
}

/** The plush shark from the furniture store, one long and looking along x. Its body, which has the skin, is first. */
export function makeBlahaj(): Shape {
  const [rings, corners] = [64, 48];
  const skin = tube(rings, corners, (part, turn) => {
    const { along, up, out } = skinAt(part, 1 - Math.abs(turn * 2 - 1));
    return new THREE.Vector3(x(along), y(up), (turn < 0.5 ? out : -out) / 500);
  });
  const uv = skin.getAttribute('uv');
  for (let i = 0; i < uv.count; i++) {
    const [ring, corner] = [Math.floor(i / (corners + 1)), i % (corners + 1)];
    const around = 1 - Math.abs((corner / corners) * 2 - 1);
    uv.setXY(i, 0.5 + (ring / rings - 0.5) * SPREAD, 0.5 + (around - 0.5) * SPREAD);
  }
  const size = EYE.size / 500;
  // As far out as its cheeks are there
  const cheek = Math.max(
    ...Array.from({ length: 200 }, (_, i) => skinAt(i / 600, 0.5)).map(({ along, out }) =>
      along < EYE.along ? out : 0,
    ),
  );
  const parts = [
    painted(skin, '#ffffff'),
    fin(BACK_FIN, 0, true),
    ...[SMALL_FIN, TAIL_UP, TAIL_DOWN].map((rows) => fin(rows)),
    ...[-1, 1].flatMap((side) => [
      fin(SIDE_FIN, side),
      ball(EYE.along, EYE.up, (cheek - 5) * side, [size * 1.15, size, size * 0.7], COLORS.eyes),
      ball(EYE.along - 3, EYE.up - 4, (cheek + 1) * side, [size * 0.32, size * 0.32, size * 0.3], COLORS.shine),
    ]),
  ];
  const within = (value: number) => THREE.MathUtils.clamp(value / SPREAD / 2 + 0.5, 0, 1);
  return { parts, skin: (along, up) => colorAt(within(along), within(up)), detail: 512 };
}
