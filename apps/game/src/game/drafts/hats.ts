import * as THREE from 'three';

import type { Species } from '@campfire/shared';

import { onHead, SKULL } from '../cat-shapes';
import { ball, join, markLine, sculpt, type Field } from '../sculpt';
import { INK, onto, piece, thinLine } from '../sewing';
import { OUTLINE_WIDTH } from '../toon';
import { straps } from './faces';
import {
  around,
  band,
  cos,
  groundOf,
  hypot,
  level,
  lineOn,
  made,
  max,
  min,
  onSpot,
  PI,
  sheet,
  sin,
  traced,
  TURN,
  type Flat,
} from './kit';

/** DRAFTS: what leaves the top of a head free. */
const at = <T>(of: readonly [T, T, T]) => of[level()]!;
/** From one side over the top to the other, in front of the ears. */
function over(ground: Field, from: number, ahead = 0.42) {
  return Array.from({ length: 15 }, (_, i) => {
    const angle = ((from + (i / 14) * (180 - from * 2)) * PI) / 180;
    return onHead(new THREE.Vector3(cos(angle), sin(angle), ahead).normalize(), ground);
  });
}
/** How high above the fur ink on it is. */
const FOOT = 0.004;
const strapOver = (kind: string, species: Species, spots: THREE.Vector3[], half: number, thick: number) => {
  const shape = band(groundOf(species), spots, { half, thick, line: FOOT });
  straps.push({
    kind,
    species,
    shape: shape.clone(),
    thick,
    ends: kind.includes('cushion') ? [] : [spots[0]!, spots.at(-1)!],
  });
  return shape;
};
/** Where a cup sits: on the side, in front of ears that are there. */
const cupAt = (species: Species) =>
  (['monkey', 'dog', 'sheep', 'otter', 'deer', 'axolotl'].includes(species) ? [64, 0.012] : [74, 0.0]) as Flat;

function inked(corners: THREE.Vector3[], index: number[]) {
  const strip = made(corners, index, undefined, () => 1);
  const normal = strip.getAttribute('normal');
  for (let i = 0; i < normal.count; i++) normal.setXYZ(i, 0, -1, 0);
  return piece(strip, 'own', INK);
}
/** A strip of ink on the fur along the front of a strap: from the front it's seen so flat that its own line is too thin there. */
function inkBefore(species: Species, spots: THREE.Vector3[], half: number) {
  const ground = groundOf(species);
  const line = lineOn(ground, spots, false);
  const corners = line.flatMap((spot, i) => {
    const along = line[min(line.length - 1, i + 1)]!.clone().sub(line[max(0, i - 1)]!);
    const aside = along.cross(onto(ground, spot, 0).out).normalize();
    if (aside.z < 0) aside.negate();
    return [half - 0.004, half + 0.0145].map((by) => {
      const { at: foot, out } = onto(ground, spot.clone().addScaledVector(aside, by), 0);
      return foot.addScaledVector(out, FOOT);
    });
  });
  const index = line.slice(1).flatMap((_, i) => [i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2]);
  // Its spots go from right to left, or from left to right
  if (line[0]!.x < line.at(-1)!.x) index.reverse();
  return inked(corners, index);
}
/** A strip of ink on the fur around the foot of something: see `rim` in sewing.ts. */
function inkAround(ground: Field, foot: THREE.Vector3[], middle: THREE.Vector3) {
  const corners = foot.flatMap((one) => {
    const { at: inner, out } = onto(ground, one, 0);
    const way = new THREE.Vector3(one.x - middle.x, 0, one.z - middle.z).normalize();
    way.addScaledVector(out, -way.dot(out)).normalize();
    return [-0.004, 0.0105].map((by) => {
      const spot = onto(ground, inner.clone().addScaledVector(way, by), 0);
      return spot.at.addScaledVector(spot.out, 0.004);
    });
  });
  const n = foot.length;
  return inked(
    corners,
    foot.flatMap((_, i) => {
      const j = (i + 1) % n;
      return [i * 2, j * 2, j * 2 + 1, i * 2, j * 2 + 1, i * 2 + 1];
    }),
  );
}
export const LIGHT_HATS: Record<string, (species: Species) => THREE.BufferGeometry[]> = {
  headphones: (species) => {
    const ground = groundOf(species);
    const [a, y] = cupAt(species);
    const cups = [1, -1].flatMap((side) => {
      const place = onSpot(ground, around(ground, side * a, y));
      const circle = (r: number, n: number) =>
        Array.from({ length: n }, (_, i) => place(cos((i / n) * TURN) * r, sin((i / n) * TURN) * r * 1.08, 0));
      const cushion = band(ground, circle(0.053, 14), { half: 0.0235, thick: 0.032, isClosed: true });
      const shell = traced((x, y2) => hypot(x, y2 / 1.08) - 0.063, [0, 0]);
      // As flat as the head isn't: its middle is what's furthest out
      const lid = traced((x, y2) => hypot(x, y2 / 1.08) - 0.033, [0, 0]);
      return [
        piece(cushion, 'dark'),
        piece(sheet({ place, outline: shell, thick: 0.056, sink: -0.022, round: 0.017, half: 0.72 }), 'plain'),
        piece(
          thinLine(sheet({ place, outline: lid, thick: 0.0615, sink: -0.05, round: 0.006, half: 0.95 }), 0.6),
          'mark',
        ),
      ];
    });
    const from = onto(ground, around(ground, a, y + 0.03), 0).at;
    const path = [from, ...over(ground, 26), from.clone().setX(-from.x)];
    const soft = over(ground, 62);
    return [
      piece(strapOver('headphones', species, path, 0.0175, 0.017), 'plain'),
      inkBefore(species, path, 0.0175),
      inkBefore(species, over(ground, 60), 0.0235),
      piece(strapOver('headphones cushion', species, soft, 0.0235, 0.027), 'mark'),
      ...cups,
    ];
  },
  earmuffs: (species) => {
    const ground = groundOf(species);
    const [a, y] = cupAt(species);
    const puffs = [1, -1].map((side) => {
      const { at: foot, out } = onto(ground, around(ground, side * a, y), 0);
      const middle = foot.clone().addScaledVector(out, 0.018);
      const field: Field = (x, y2, z) => {
        const [p, q, r] = [x - middle.x, y2 - middle.y, z - middle.z];
        const deep = p * out.x + q * out.y + r * out.z;
        const far = Math.sqrt(max(0, p * p + q * q + r * r - deep * deep));
        return (hypot(far, deep * 1.35) - 0.086 - (sin(p * 62) + sin(q * 62 + 1) + sin(r * 62)) * 0.0026) * 0.75;
      };
      const [low, high] = [
        [-0.12, -0.12, -0.12],
        [0.12, 0.12, 0.12],
      ].map((by) => [middle.x + by[0]!, middle.y + by[1]!, middle.z + by[2]!] as const) as any;
      return piece(markLine(sculpt(field, low, high, 0.0125), field, OUTLINE_WIDTH), 'mark');
    });
    const from = onto(ground, around(ground, a, y + 0.02), 0).at;
    const path = [from, ...over(ground, 26), from.clone().setX(-from.x)];
    return [
      piece(strapOver('earmuffs', species, path, 0.0155, 0.0135), 'plain'),
      inkBefore(species, path, 0.0155),
      ...puffs,
    ];
  },
  chef: (species) => {
    // Between ears and antlers it stands on the plain head
    const ground = species === 'sheep' ? groundOf(species) : SKULL;
    const middle = new THREE.Vector3(0, 0, species === 'deer' ? 0.012 : -0.004);
    const size = species === 'deer' ? 0.62 : 1;
    const [wide, deep] = [0.142 * size, 0.128 * size];
    const spot = (angle: number, share = 1) =>
      new THREE.Vector3(middle.x + sin(angle) * wide * share, 0, middle.z + cos(angle) * deep * share);
    /** How high the head is there. */
    const height = (x: number, z: number, on = ground) => {
      let y = 0.6;
      for (let i = 0; i < 60; i++) y -= max(0, on(x, y, z)) * 0.8;
      return y;
    };
    const n = at([40, 26, 16]);
    let feet = Array.from({ length: n }, (_, i) => {
      const { x, z } = spot((i / n) * TURN);
      return height(x, z);
    });
    // Wool is uneven, and a band isn't
    if (species === 'sheep')
      for (let k = 0; k < 6; k++) feet = feet.map((y, i) => (y * 2 + feet[(i + 1) % n]! + feet[(i + n - 1) % n]!) / 4);
    const top = max(...feet) + 0.074 * (0.5 + size / 2);
    const rows = at<[number, number][]>([
      [
        [-1, 1],
        [0, 1.03],
        [0.12, 1.045],
        [0.5, 1.04],
        [1, 1.02],
      ],
      [
        [-1, 1],
        [0.1, 1.045],
        [1, 1.02],
      ],
      [
        [-1, 1.03],
        [1, 1.03],
      ],
    ]);
    const corners: THREE.Vector3[] = [];
    for (let i = 0; i < n; i++)
      for (const [up, out] of rows) {
        const one = spot((i / n) * TURN, out);
        // Its foot is a little in the fur all around
        one.y = up < 0 ? feet[i]! - 0.022 : feet[i]! - 0.007 + (top - feet[i]! + 0.007) * up;
        corners.push(one);
      }
    const index: number[] = [];
    const w = rows.length;
    for (let i = 0; i < n; i++)
      for (let k = 0; k < w - 1; k++) {
        const [p, q, r, s] = [i * w + k, ((i + 1) % n) * w + k, ((i + 1) % n) * w + k + 1, i * w + k + 1];
        index.push(p, q, r, p, r, s);
      }
    const puffed = (x: number, y: number, z: number, a: number, b: number, c: number) =>
      ball([x * size, top + y * size, middle.z + z * size], [a * size, b * size, c * size]);
    const puff = join(
      0.03 * size,
      puffed(0, 0.04, 0, 0.155, 0.07, 0.145),
      ...Array.from({ length: 6 }, (_, i) => (i / 6) * TURN).map((angle) =>
        puffed(sin(angle) * 0.1, 0.052, cos(angle) * 0.095, 0.08, 0.074, 0.08),
      ),
      puffed(0, 0.1, 0, 0.1, 0.055, 0.1),
    );
    return [
      piece(made(corners, index), 'mark'),
      inkAround(
        species === 'bunny' ? ground : groundOf(species),
        Array.from({ length: n * 2 }, (_, i) => {
          // Up along ears that begin there
          const one = spot((i / n / 2) * TURN, 1.03);
          one.y = min(
            species === 'bunny' || species === 'sheep'
              ? (feet[i >> 1]! + feet[((i + 1) >> 1) % n]!) / 2
              : height(one.x, one.z, groundOf(species)),
            top,
          );
          return one;
        }),
        middle,
      ),
      piece(
        markLine(sculpt(puff, [-0.23, top - 0.06, -0.23], [0.23, top + 0.21, 0.23], 0.0125), puff, OUTLINE_WIDTH),
        'plain',
      ),
    ];
  },
};
