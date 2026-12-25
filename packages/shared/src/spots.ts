import type { Point, PropKind } from './props';

/** Places worth walking to, or swimming to. Every island has a few of them, and no two are the same. */
export const SPOT_KINDS = ['oldTree', 'stones', 'spring', 'flowers', 'birches', 'wreck', 'lighthouse'] as const;
export type SpotKind = (typeof SPOT_KINDS)[number];

export interface Spot extends Point {
  kind: SpotKind;
  /** Which way people come from, or for a wreck, which way its bow points. */
  heading: number;
  /** Whether it's on an island of its own, which nobody gets to without a floatie. */
  isApart: boolean;
}

interface Place {
  /** How far around its middle the ground may go up and down by `uneven`, in metres. */
  room: number;
  uneven: number;
  /** All of that is made level, if it has to be. */
  level: boolean;
  /** Nothing else grows closer to its middle than this. */
  keep: number;
  /** How far from its middle the way there ends, and where nobody walks through on the way to somewhere else. */
  way: number;
  /** How far inland it is, as the least and the most metres to the coast. */
  inland: readonly [least: number, most: number];
}

const ANYWHERE = [12, Infinity] as const;
export const SPOT_PLACES: Record<SpotKind, Place> = {
  /** Far bigger than all others, with lanterns in its branches and a bench around its trunk. */
  oldTree: { room: 3.4, uneven: 1, level: true, keep: 7, way: 2.6, inland: ANYWHERE },
  /** Tall stones in a circle, that nobody knows who put there. */
  stones: { room: 5.4, uneven: 1.2, level: true, keep: 6.6, way: 3, inland: ANYWHERE },
  /** Warm water to sit in. */
  spring: { room: 4, uneven: 0.9, level: true, keep: 5.2, way: 3.4, inland: ANYWHERE },
  flowers: { room: 7, uneven: 3, level: false, keep: 10, way: 0, inland: [15, Infinity] },
  birches: { room: 7, uneven: 3, level: false, keep: 0, way: 0, inland: [15, Infinity] },
  /** A boat that didn't make it past the beach. */
  wreck: { room: 2.6, uneven: 0.8, level: false, keep: 5, way: 3.4, inland: [4, 11] },
  lighthouse: { room: 2.6, uneven: 1.2, level: true, keep: 4.4, way: 2.4, inland: [7, 13] },
};
/** What can be on an island of its own, where there isn't much room. */
export const SPOTS_APART = ['oldTree', 'stones', 'spring', 'wreck', 'lighthouse'] as const satisfies SpotKind[];

/** The stones of a circle: how many, how far from its middle, and how big they are, in metres. */
export const STONES = { count: 9, away: 4.1, radius: 0.42 };
/** How far birches grow around the middle of their wood, and how far away other trees stay, in metres. */
export const BIRCHES = { reach: 15, apart: 13, per: 0.052 };
/** Flowers grow this far around the middle of their field, in metres. */
export const FLOWERS = { reach: 10.5 };
/** The water of a hot spring: how wide and deep it is, and how far below the ground around it, in metres, with rocks all around. */
export const SPRING = {
  radius: 2.5,
  deep: 0.36,
  below: 0.07,
  shore: 0.9,
  rocks: { count: 8, away: 3.5, sizes: [0.75, 0.5, 0.95, 0.55, 0.65] },
};
/** What stands in the middle of a place, and how far people stay away from there, in metres. */
export const STANDS: Partial<Record<SpotKind, { kind: PropKind; radius: number }>> = {
  oldTree: { kind: 'oldTree', radius: 1.85 },
  wreck: { kind: 'wreck', radius: 3.2 },
  lighthouse: { kind: 'lighthouse', radius: 1.55 },
};

/** The trunk of the old tree, and the bench around it: where that begins and ends, and how high it is, in metres. */
export const OLD_TREE = { trunk: 0.9, bench: { from: 1.15, to: 1.85, height: 0.42 } };

/** The hull of the wreck: half as long and as wide as it is, how high its deck is in the middle, and how far it leans. */
export const WRECK = { half: 2.9, wide: 1.15, deck: 0.6, tilt: 0.2 };
/** Half its width at `along`, from -1 at its stern to 1 at its bow. */
export const wreckWidth = (along: number) =>
  WRECK.wide * (along < 0 ? 1 - 0.34 * along * along : Math.max(0, 1 - along ** 2.4) ** 0.7);
