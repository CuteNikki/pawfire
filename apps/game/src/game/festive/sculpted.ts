import * as THREE from 'three';

import { crooked, join, markFolds, ring, sculpt, stick, type Field, type Vector } from '../sculpt';
import { once } from '../shape-store';

/*
 * What takes the longest to make of all that's only there for part of the year. The worker makes it while the game goes
 * on, long before anyone gets to see it, so nothing in here may need the island, the page or materials.
 */

const { cos, sin } = Math;

/** How high up strings of lights are tied, in metres, for nobody to reach them where they hang down. */
export const TIED = 4.4;

/** A shape by its name, as a copy that can be changed. */
const shape = (name: string, make: () => THREE.BufferGeometry) => once(`festive ${name}`, make).clone();

/** The same scarf the characters wear, wrapped twice, for the wider neck of a snowman. */
export const scarfShape = () =>
  shape('scarf', () => {
    const y = 0.985;
    const wrap = join(
      0.018,
      ring([0, y + 0.022, 0], [0.205, 0.2], 0.052, 0.8),
      ring([0, y - 0.036, 0.004], [0.232, 0.226], 0.052, 0.8),
    );
    const end = stick([0.1, y - 0.045, 0.252], [0.14, y - 0.255, 0.305], 0.056, 0.068, 0.5);
    const field = join(0.015, wrap, end);
    return markFolds(sculpt(field, [-0.34, 0.6, -0.34], [0.34, 1.12, 0.42], 0.0105), field);
  });

const EGG_TREE: readonly Vector[] = [
  [0, -0.3, 0],
  [0.1, 0.9, 0.02],
  [-0.06, 1.8, 0.05],
  [0.04, 2.7, 0],
];

interface Bough {
  /** Which way it goes from the trunk, how far, and up to where. */
  turn: number;
  out: number;
  high: number;
  /** How big the clump of blossoms at its end is. */
  size: number;
  /** The eggs below that: how far they are from its middle to the side and outwards, and how far below the blossoms. */
  eggs: readonly (readonly [aside: number, out: number, down: number])[];
}
export const BOUGHS: readonly Bough[] = [
  // All around, low enough to see the eggs from close by
  ...[0.1, 1.35, 2.6, 3.85, 5.1].map((turn, i): Bough => ({
    turn,
    out: 1.85 + (i % 2) * 0.2,
    high: 3.95 + ((i * 2) % 3) * 0.2,
    size: 1.4 - (i % 2) * 0.12,
    eggs: [
      [-0.5, 0.2, 0.42 - (i % 2) * 0.14],
      [0.45, 0.35, 0.2 + (i % 3) * 0.12],
    ],
  })),
  ...[0.75, 2.85, 4.9].map((turn, i): Bough => ({
    turn,
    out: 1.15,
    high: 5.05 + i * 0.12,
    size: 1.45,
    eggs: [],
  })),
  { turn: 0, out: 0.05, high: 5.95, size: 1.35, eggs: [] },
];

/** How big a bough's clump is, which way it goes, where it bends, and where it ends. */
export function boughAt({ turn, out, high, size }: Bough) {
  const way = new THREE.Vector3(sin(turn), 0, cos(turn));
  // Up along the trunk first, and then outwards
  const bend = way
    .clone()
    .multiplyScalar(out * 0.5)
    .setY(2.4 + (high - 2.4) * 0.62);
  return { size, way, bend, tip: way.clone().multiplyScalar(out).setY(high) };
}

/** The wood of the tree that eggs hang from. */
export const eggTreeShape = () =>
  shape('egg tree', () => {
    const wood: Field = join(
      0.16,
      ...crooked(EGG_TREE, 0.38, 0.24),
      ...BOUGHS.map(boughAt).flatMap(({ bend, tip }) =>
        crooked(
          [
            [0.02, 2.2, 0],
            [bend.x, bend.y, bend.z],
            [tip.x, tip.y, tip.z],
          ],
          0.19,
          0.07,
        ),
      ),
      ...[0.4, 1.7, 3, 4.5].map((turn) =>
        stick([sin(turn) * 0.12, 0.35, cos(turn) * 0.12], [sin(turn) * 0.72, -0.16, cos(turn) * 0.72], 0.2, 0.07),
      ),
    );
    return sculpt(wood, [-2.3, -0.4, -2.3], [2.3, 6.1, 2.3], 0.06);
  });

/** How high a pumpkin is, as a share of how wide. */
export const FLAT = 0.82;
/** How wide they are, from their middle to their sides, in metres. */
export const PUMPKINS = { large: 0.46, usual: 0.27, small: 0.19, lantern: 0.24 } as const;

/** The stem of a pumpkin that's `radius` metres wide from its middle to its sides. */
export const stemShape = (radius: number) =>
  shape(`stem ${radius}`, () => {
    const [low, high] = [radius * FLAT * 0.7, radius * FLAT * 1.3];
    return sculpt(
      join(
        radius * 0.1,
        stick([0, low, 0], [radius * 0.04, high * 0.86, 0], radius * 0.17, radius * 0.1),
        stick([radius * 0.04, high * 0.86, 0], [radius * 0.2, high, 0], radius * 0.1, radius * 0.11),
      ),
      [-radius * 0.35, low - radius * 0.2, -radius * 0.35],
      [radius * 0.45, high + radius * 0.2, radius * 0.35],
      radius * 0.05,
    );
  });

/** Where the lantern hangs on its pole. */
export const LANTERN = { x: 0.03, y: 2.85, z: 0.62, radius: PUMPKINS.lantern };

/** A pole that has seen better days, with an arm for the lantern. */
export const lanternPoleShape = () =>
  shape('lantern pole', () => {
    const { x, z } = LANTERN;
    const trunk: readonly Vector[] = [
      [0, -0.2, 0],
      [0.07, 1.1, -0.03],
      [-0.05, 2.3, 0.04],
      [0.05, 3.4, 0],
      [0, TIED + 0.05, 0],
    ];
    const arm: readonly Vector[] = [
      [0.03, 3.25, 0],
      [0.05, 3.6, 0.34],
      [x, 3.53, z],
      [x, 3.43, z + 0.1],
    ];
    const wood = join(0.05, ...crooked(trunk, 0.115, 0.065), ...crooked(arm, 0.055, 0.03));
    return sculpt(wood, [-0.2, -0.3, -0.2], [0.25, TIED + 0.2, 0.85], 0.028);
  });

/** The old tree: its trunk, and its bare branches with where they end. */
const OLD_TREE: readonly Vector[] = [
  [0, -0.3, 0],
  [0.03, 0.7, 0.02],
  [-0.06, 1.5, 0],
  [0.05, 2.2, -0.05],
];
const BRANCHES: readonly { spots: readonly Vector[]; thick: number }[] = [
  {
    spots: [
      [0.03, 2, 0],
      [0.55, 2.55, 0.1],
      [1.05, 2.65, 0.2],
      [1.5, 3.05, 0.15],
    ],
    thick: 0.17,
  },
  {
    spots: [
      [0.8, 2.6, 0.15],
      [1.1, 2.35, 0.4],
      [1.42, 2.4, 0.5],
    ],
    thick: 0.08,
  },
  {
    spots: [
      [0, 1.95, 0],
      [-0.5, 2.4, 0.12],
      [-1.05, 2.42, 0.25],
      [-1.55, 2.8, 0.2],
    ],
    thick: 0.16,
  },
  {
    spots: [
      [-0.75, 2.42, 0.2],
      [-0.95, 2.85, 0.05],
      [-1.0, 3.3, 0.1],
    ],
    thick: 0.08,
  },
  {
    spots: [
      [0.05, 2.1, -0.05],
      [-0.12, 2.8, -0.1],
      [0.12, 3.35, -0.05],
      [0, 3.95, -0.1],
    ],
    thick: 0.18,
  },
  {
    spots: [
      [0.02, 2.95, -0.1],
      [0.45, 3.4, -0.15],
      [0.55, 3.85, -0.05],
    ],
    thick: 0.09,
  },
  {
    spots: [
      [0.05, 3.2, -0.08],
      [-0.4, 3.55, 0.05],
      [-0.5, 3.9, 0],
    ],
    thick: 0.07,
  },
  {
    spots: [
      [0, 2, -0.1],
      [0.3, 2.6, -0.6],
      [0.2, 3, -1.05],
    ],
    thick: 0.13,
  },
];
const ROOTS = [0.2, 1.5, 2.7, 3.9, 5.2];

export const grinningTree: Field = join(
  0.14,
  ...crooked(OLD_TREE, 0.36, 0.25),
  ...BRANCHES.flatMap(({ spots, thick }) => crooked(spots, thick, 0.022)),
  ...ROOTS.map((turn) =>
    stick([sin(turn) * 0.2, 0.28, cos(turn) * 0.2], [sin(turn) * 0.75, -0.12, cos(turn) * 0.75], 0.17, 0.06),
  ),
);
export const grinningTreeShape = () =>
  shape('grinning tree', () => sculpt(grinningTree, [-1.75, -0.35, -1.25], [1.75, 4.15, 0.95], 0.04));

/** Makes all of them, one with each. */
export const festiveTasks = () => [
  scarfShape,
  eggTreeShape,
  lanternPoleShape,
  grinningTreeShape,
  ...Object.values(PUMPKINS).map((radius) => () => stemShape(radius)),
];
