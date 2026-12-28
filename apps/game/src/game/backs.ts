import * as THREE from 'three';

import { bendWithBody } from './cat-shapes';
import {
  abs,
  band,
  crease,
  drape,
  folds,
  hypot,
  markLine,
  max,
  min,
  PI,
  smooth,
  valleys,
  type Drape,
} from './drafts/kit';
import { atTail, flareOf, flares, inkOn, oval, sculptBig, spotOn } from './garments';
import { ball, join, ring, sculpt, type Field, type Vector } from './sculpt';
import { button, dot, GOLD, grow, keep, piece, thinLine } from './sewing';
import { OUTLINE_WIDTH } from './toon';

/** What's worn on the back, over any clothes. Only converted games draw it. */
export type BackKind = 'backpack' | 'wings' | 'cape';
interface Back {
  bends: (geometry: THREE.BufferGeometry) => THREE.BufferGeometry;
  pieces: () => THREE.BufferGeometry[];
}
/** How a cape hangs down, as `HANGS` in garments.ts. */
export const CAPE_HANGS: [from: number, to: number, moves: number] = [0.46, 0.12, 1];
/** What's behind the body is stiff, and goes along with the chest alone. */
const CHEST = 6;
const stiffBehind =
  (z: number) =>
  (geometry: THREE.BufferGeometry): THREE.BufferGeometry => {
    bendWithBody(geometry);
    const [position, joints, weights] = ['position', 'skinIndex', 'skinWeight'].map((name) =>
      geometry.getAttribute(name),
    ) as [THREE.BufferAttribute, THREE.BufferAttribute, THREE.BufferAttribute];
    for (let i = 0; i < position.count; i++) {
      if (position.getZ(i) > z) continue;
      joints.setXYZW(i, CHEST, 0, 0, 0);
      weights.setXYZW(i, 1, 0, 0, 0);
    }
    return geometry;
  };

/** From the top of the bag over the shoulder and down in front, to where it gets narrow. */
export const backpackStrap = (shoulders: Field, side: number) =>
  band(
    shoulders,
    (
      [
        [0.07, 0.43, -0.15],
        [0.084, 0.45, -0.12],
        [0.098, 0.474, -0.07],
        [0.112, 0.486, 0],
        [0.112, 0.468, 0.08],
        [0.118, 0.425, 0.125],
        [0.124, 0.385, 0.14],
        [STRAP_END[0], STRAP_END[1], STRAP_END[2]],
      ] as const
    ).map(([x, y, z]) => new THREE.Vector3(x * side, y, z)),
    { half: 0.021, thick: 0.011, sink: 0.004 },
  );
const STRAP_END = [0.128, 0.345, 0.14] as const;
/** What it hangs on: a thin strap from there back below the arm to the bottom of the bag. */
const thinStrap = (shoulders: Field, side: number) =>
  band(
    shoulders,
    (
      [
        STRAP_END,
        [0.145, 0.318, 0.12],
        [0.176, 0.3, 0.06],
        [0.188, 0.296, -0.01],
        [0.168, 0.3, -0.09],
        [0.09, 0.315, -0.15],
      ] as const
    ).map(([x, y, z]) => new THREE.Vector3(x * side, y, z)),
    { half: 0.0095, thick: 0.007, sink: 0.004 },
  );

/** `SHOULDERS` is the body with its shoulders in it. */
export function backsOf(SHOULDERS: Field) {
  const made: Partial<Record<BackKind, Back>> = {};

  // A backpack
  {
    const LOW: Vector = [-0.18, 0.18, -0.36];
    const HIGH: Vector = [0.18, 0.5, -0.05];
    const box =
      (cx: number, cy: number, cz: number, a: number, b: number, c: number, round: number): Field =>
      (x, y, z) => {
        const [p, q, r] = [abs(x - cx) - a + round, abs(y - cy) - b + round, abs(z - cz) - c + round];
        return hypot(max(p, 0), max(q, 0), max(r, 0)) + min(0, max(p, q, r)) - round;
      };
    const bag = join(
      0.02,
      box(0, 0.37, -0.195, 0.105, 0.082, 0.058, 0.045),
      ball([0, 0.38, -0.195], [0.107, 0.08, 0.062]),
    );
    const flapOver = keep(
      grow(bag, 0.009),
      (_, y, z) => 0.392 - y - max(0, -z - 0.2) * 0.1,
      (_, __, z) => z + 0.165,
    );
    const pocket = box(0, 0.333, -0.254, 0.064, 0.034, 0.028, 0.022);
    const make = (field: Field, cell = 0.0105) => markLine(sculpt(field, LOW, HIGH, cell), field, OUTLINE_WIDTH);
    made.backpack = {
      bends: stiffBehind(-0.14),
      pieces: () => [
        piece(make(bag), 'printed'),
        piece(make(flapOver, 0.0095), 'dark'),
        piece(make(pocket, 0.0095), 'mark'),
        ...button(new THREE.Vector3(0, 0.408, -0.266), new THREE.Vector3(0, 0, -1), [0.017, 0.009], 'own', GOLD),
        ...[-1, 1].flatMap((side) => {
          const { at, out } = spotOn(SHOULDERS, STRAP_END[0] * side, STRAP_END[1], STRAP_END[2]);
          return [
            piece(thinLine(thinStrap(SHOULDERS, side), 0.6), 'dark'),
            piece(thinLine(backpackStrap(SHOULDERS, side), 0.6), 'dark'),
            // Its end is round
            piece(thinLine(dot(at, out, [0.0225, 0.012]), 0.6), 'dark'),
          ];
        }),
      ],
    };
  }

  // Like a butterfly's: two round parts on each side, leaning back a bit
  {
    const EDGE = 0.012;
    const wing = (side: number) => {
      const back = (x: number) => -0.16 - (abs(x) - 0.03) * 0.42;
      const outline = join(
        0.024,
        (x, y) => oval(0.165, 0.468, 0.145, 0.088, 0.62)(x * side, y),
        (x, y) => oval(0.12, 0.318, 0.096, 0.062, -0.55)(x * side, y),
        (x, y) => hypot(x * side - 0.032, y - 0.39) - 0.03,
      );
      const layer =
        (inside: number, thick: number): Field =>
        (x, y, z) => {
          const across = outline(x, y, z) + inside;
          const deep = abs(z - back(x)) * 0.92 - thick;
          return hypot(max(across + EDGE, 0), max(deep + EDGE, 0)) + min(0, max(across + EDGE, deep + EDGE)) - EDGE;
        };
      const spots: Field = (x, y) =>
        min(oval(0.2, 0.5, 0.045, 0.032, 0.62)(x * side, y), oval(0.13, 0.31, 0.03, 0.022, -0.55)(x * side, y));
      return [
        piece(sculptBig(layer(0, 0.0125), 0.0105), 'dark'),
        piece(thinLine(sculptBig(layer(0.021, 0.017), 0.0105), 1), 'plain'),
        piece(thinLine(sculptBig(keep(layer(0.021, 0.0215), spots), 0.0085), 1), 'mark'),
      ];
    };
    made.wings = {
      bends: stiffBehind(1),
      pieces: () => [...wing(1), ...wing(-1)],
    };
  }

  // A short cape that ends above every tail
  {
    const [FROM, TO] = [2.08, PI * 2 - 2.08];
    /** From the middle of its back to its front edges, where its hem comes up in one round line. */
    const aside = (angle: number) => smooth(abs(angle - PI), 0.8, 2.1);
    const FOLDS = 9;
    const shape: Drape = {
      far: (angle, down) => 0.15 + 0.02 * down + (0.145 + folds(angle, FOLDS) * 0.018) * down ** 1.6,
      top: () => 0.482,
      low: (angle) => 0.228 + 0.16 * aside(angle) - 0.004 * folds(angle, FOLDS) + 0.075 * atTail(angle, 0.62),
      thick: 0.009,
      from: FROM,
      to: TO,
      deep: 0.98,
      lining: 1,
      around: [72, 32, 16],
      rows: [9, 5, 3],
    };
    flares.cape = { ...flareOf(shape), from: 0.482 };
    const neck = ring([0, 0.478, 0], [0.148, 0.143], 0.02, 1.25);
    made.cape = {
      bends: stiffBehind(1),
      pieces: () => [
        piece(drape(shape), 'printed'),
        ...valleys(FOLDS)
          .filter((angle) => angle > FROM + 0.2 && angle < TO - 0.2)
          .map((angle, i) => piece(crease(shape, angle, 0.45 + (i % 2) * 0.15), 'dark')),
        piece(sculptBig(neck, 0.0105), 'mark'),
        inkOn(
          neck,
          keep(SHOULDERS, (_, y) => 0.42 - y),
          0.004,
        ),
        ...button(
          new THREE.Vector3(0, 0.474, 0.16),
          new THREE.Vector3(0, -0.1, 1).normalize(),
          [0.026, 0.014],
          'own',
          GOLD,
        ),
      ],
    };
  }

  return made as Record<BackKind, Back>;
}
