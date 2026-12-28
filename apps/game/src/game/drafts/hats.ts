import * as THREE from 'three';

import type { Species } from '@campfire/shared';

import { FOOT, inkAlong, inkBeside, made } from '../bands';
import { onHead, SKULL, type Fit, type OpenHat } from '../cat-shapes';
import { ball, join, sculpt, type Field } from '../sculpt';
import { onto, piece, thinLine, union } from '../sewing';
import { OUTLINE_WIDTH } from '../toon';
import type { HatShape } from '../wardrobe';
import { straps } from './faces';
import {
  abs,
  around,
  band,
  cos,
  groundOf,
  hypot,
  level,
  lineOn,
  markLine,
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

/** Hats that leave the top of a head free, made for each animal on its real head. */
const at = <T>(of: readonly [T, T, T]) => of[level()]!;
/** From one side over the top to the other, in front of the ears. */
const AHEAD_BY = 0.42;
function over(ground: Field, from: number, ahead = AHEAD_BY) {
  return Array.from({ length: 15 }, (_, i) => {
    const angle = ((from + (i / 14) * (180 - from * 2)) * PI) / 180;
    return onHead(new THREE.Vector3(cos(angle), sin(angle), ahead).normalize(), ground);
  });
}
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

/** From the front a strap over the head is seen so flat that its own line is too thin there. */
const inkBefore = (species: Species, spots: THREE.Vector3[], half: number) =>
  inkBeside(groundOf(species), lineOn(groundOf(species), spots, false), half, AHEAD);
const AHEAD = new THREE.Vector3(0, 0, 1);
/** A strip of ink on the fur around the foot of something. */
const inkAround = (ground: Field, foot: THREE.Vector3[], middle: THREE.Vector3) =>
  inkAlong(ground, foot, (one) => new THREE.Vector3(one.x - middle.x, 0, one.z - middle.z));

/** Where a chef's hat stands on the plain head: between antlers, and in front of ears that leave no room for it. */
function chefAt(species: Species) {
  const ground = species === 'sheep' ? groundOf(species) : SKULL;
  const middle = new THREE.Vector3(0, 0, species === 'deer' ? 0.012 : species === 'bunny' ? 0.112 : -0.004);
  const size = species === 'deer' ? 0.62 : species === 'bunny' ? 0.7 : 1;
  return { ground, middle, size };
}
/** A spot around its band. */
function chefSpot(species: Species, angle: number, share = 1) {
  const { middle, size } = chefAt(species);
  return new THREE.Vector3(
    middle.x + sin(angle) * 0.142 * size * share,
    0,
    middle.z + cos(angle) * 0.128 * size * share,
  );
}
function heightOf(on: Field, x: number, z: number) {
  let y = 0.6;
  for (let i = 0; i < 60; i++) y -= max(0, on(x, y, z)) * 0.8;
  return y;
}
/** How high the head is around its band. */
function chefFeet(species: Species, n: number) {
  let feet = Array.from({ length: n }, (_, i) => {
    const { x, z } = chefSpot(species, (i / n) * TURN);
    return heightOf(chefAt(species).ground, x, z);
  });
  // Wool is uneven, and a band isn't
  if (species === 'sheep')
    for (let k = 0; k < 6; k++) feet = feet.map((y, i) => (y * 2 + feet[(i + 1) % n]! + feet[(i + n - 1) % n]!) / 4);
  return feet;
}
/** How high its band goes, if that's how high its foot is all around. */
const chefTop = (species: Species, feet: number[]) => max(...feet) + 0.074 * (0.5 + chefAt(species).size / 2);
function chefPuff(species: Species, top: number) {
  const { middle, size } = chefAt(species);
  const puffed = (x: number, y: number, z: number, a: number, b: number, c: number) =>
    ball([x * size, top + y * size, middle.z + z * size], [a * size, b * size, c * size]);
  return join(
    0.03 * size,
    puffed(0, 0.04, 0, 0.155, 0.07, 0.145),
    ...Array.from({ length: 6 }, (_, i) => (i / 6) * TURN).map((angle) =>
      puffed(sin(angle) * 0.1, 0.052, cos(angle) * 0.095, 0.08, 0.074, 0.08),
    ),
    puffed(0, 0.1, 0, 0.1, 0.055, 0.1),
  );
}
/** What a strap over the head takes up, half as wide as that and so thick. */
const strapField =
  (ground: Field, half: number, thick: number): Field =>
  (x, y, z) =>
    max(abs(z - AHEAD_BY * hypot(x, y)) * 0.92 - half, ground(x, y, z) - thick, -y);
/** The same for something round on both sides of a head, so wide and thick. */
function cupField(species: Species, wide: number, thick: number): Field {
  const ground = groundOf(species);
  const [a, y] = cupAt(species);
  const { at: foot, out } = onto(ground, around(ground, a, y), 0);
  const round = min(wide, thick) * 0.4;
  return (x, up, z) => {
    const [p, q, r] = [abs(x) - foot.x, up - foot.y, z - foot.z];
    const deep = p * out.x + q * out.y + r * out.z;
    const far = Math.sqrt(max(0, p * p + q * q + r * r - deep * deep));
    return hypot(max(0, far - wide + round), max(0, deep - thick + round)) - round;
  };
}
type LightHat = 'headphones' | 'earmuffs' | 'chef';
/** How fine the balls of earmuffs are, around and up. */
const PUFF: readonly [[number, number], [number, number], [number, number]] = [
  [26, 18],
  [16, 11],
  [10, 7],
];
/** How far apart corners are around the cups of headphones, which are small and round. */
const CUP_STEP = [0.012, 0.024, 0.05] as const;
export const PIECES: Record<LightHat, (species: Species) => THREE.BufferGeometry[]> = {
  headphones: (species) => {
    const ground = groundOf(species);
    const [a, y] = cupAt(species);
    const ring = traced((x, y2) => hypot(x, y2 / 1.08) - 0.0765, [0, 0], at(CUP_STEP));
    const cups = [1, -1].flatMap((side) => {
      const place = onSpot(ground, around(ground, side * a, y));
      const shell = traced((x, y2) => hypot(x, y2 / 1.08) - 0.063, [0, 0], at(CUP_STEP));
      // As flat as the head isn't: its middle is what's furthest out
      const lid = traced((x, y2) => hypot(x, y2 / 1.08) - 0.033, [0, 0], at(CUP_STEP));
      return [
        piece(sheet({ place, outline: ring, thick: 0.032, round: 0.013 }), 'dark'),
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
      const ball = new THREE.SphereGeometry(1, ...at(PUFF)).scale(0.086, 0.086, 0.064);
      ball.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(AHEAD, out));
      const { x, y: up, z } = foot.addScaledVector(out, 0.018);
      return piece(ball.translate(x, up, z), 'mark');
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
    const { ground, middle } = chefAt(species);
    const spot = (angle: number, share = 1) => chefSpot(species, angle, share);
    /** How high the head is there. */
    const height = (x: number, z: number, on = ground) => heightOf(on, x, z);
    const n = at([40, 26, 16]);
    const feet = chefFeet(species, n);
    const top = chefTop(species, feet);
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
    const puff = chefPuff(species, top);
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
        markLine(
          sculpt(puff, [-0.23, top - 0.06, middle.z - 0.23], [0.23, top + 0.21, middle.z + 0.23], 0.0125),
          puff,
          OUTLINE_WIDTH,
        ),
        'plain',
      ),
    ];
  },
};

const FIELDS: Record<LightHat, (species: Species) => Field> = {
  headphones: (species) => union(strapField(groundOf(species), 0.0235, 0.027), cupField(species, 0.075, 0.0615)),
  earmuffs: (species) => union(strapField(groundOf(species), 0.0155, 0.0135), cupField(species, 0.088, 0.08)),
  chef: (species) => {
    const { middle, size } = chefAt(species);
    const top = chefTop(species, chefFeet(species, 40));
    const wide = 0.135 * size;
    return union(chefPuff(species, top), (x, y, z) => max(hypot(x, z - middle.z) - wide, abs(y - top + 0.05) - 0.05));
  },
};
/** Each of them is made for the animal that it fits. */
const lightHat =
  (hat: LightHat) =>
  (_: Field, fit: Fit): HatShape => ({
    field: FIELDS[hat](fit as Species),
    pieces: () => PIECES[hat](fit as Species),
  });
export const LIGHT_HATS = {
  headphones: lightHat('headphones'),
  earmuffs: lightHat('earmuffs'),
  chef: lightHat('chef'),
} satisfies Partial<Record<OpenHat, unknown>>;
