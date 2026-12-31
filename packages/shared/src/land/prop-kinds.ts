import { hypot } from '../math/exact';
import { TABLE } from '../play/tables';
import type { PropKind } from './props';
import { OLD_TREE } from './spots';
import { TENT } from './surfaces';

/**
 * What stops a snowball: a trunk or a post, as thick as players can't walk through unless it says how `wide` it is, a
 * box, all of it up to its `top` at each spot, or only its `roof`, from either side.
 */
type Stops =
  { high: number; wide?: number } | { high: number; box: { half: number; depth: number } } | 'top' | 'roof' | null;

/** All sizes are in metres, for one that isn't scaled. */
interface PropInfo {
  /** What's underfoot on top of it, or null if nobody gets up there. Those that have one need a shape in surfaces.ts. */
  floor: 'wood' | 'stone' | 'cloth' | null;
  snowballs: Stops;
  /** Where its branches begin and end, and how wide they are at the bottom, for snowballs to get stuck in them. */
  branches: { from: number; to: number; wide: number } | null;
  /**
   * What it's in the way of. Bats and ghosts go around what `stands`, and over a tree, which has a `high`. What's `low`
   * is only in the way of what comes out of the ground. `reach` is how far it gets from its middle: 'radius' is as far
   * as players can't walk, and 'roof' as far as its roof.
   */
  flying:
    { as: 'stands' | 'low'; reach: number | 'radius' | 'roof' } | { as: 'tree'; reach: number; high: number } | null;
  /** What falls off it in fall, and lies around it. */
  sheds: 'leaves' | 'needles' | null;
}

/** Everything there is to know about each kind of thing on an island. A new one has to answer all of it. */
const KINDS = {
  pine: {
    floor: null,
    snowballs: { high: 1.4 },
    branches: { from: 0.8, to: 4.3, wide: 1.25 },
    flying: { as: 'tree', reach: 2, high: 6.4 },
    sheds: 'needles',
  },
  oak: {
    floor: null,
    snowballs: { high: 3 },
    branches: null,
    flying: { as: 'tree', reach: 1.9, high: 4.8 },
    sheds: 'leaves',
  },
  birch: {
    floor: null,
    snowballs: { high: 3.6 },
    branches: null,
    flying: { as: 'tree', reach: 1.1, high: 5.4 },
    sheds: 'leaves',
  },
  oldTree: {
    // The bench around it
    floor: 'wood',
    snowballs: { high: 5, wide: OLD_TREE.trunk },
    branches: null,
    flying: { as: 'tree', reach: 4.8, high: 9.3 },
    sheds: 'leaves',
  },
  rock: {
    floor: 'stone',
    snowballs: 'top',
    branches: null,
    flying: { as: 'stands', reach: 'radius' },
    sheds: null,
  },
  stone: {
    floor: null,
    snowballs: { high: 1.6 },
    branches: null,
    flying: { as: 'stands', reach: 'radius' },
    sheds: null,
  },
  log: { floor: 'wood', snowballs: 'top', branches: null, flying: { as: 'low', reach: 1 }, sheds: null },
  // Its ash is soft
  campfire: { floor: 'cloth', snowballs: 'top', branches: null, flying: { as: 'low', reach: 1 }, sheds: null },
  tent: {
    floor: 'cloth',
    snowballs: 'roof',
    branches: null,
    flying: { as: 'stands', reach: hypot(TENT.half, TENT.depth) },
    sheds: null,
  },
  shelter: { floor: 'wood', snowballs: 'roof', branches: null, flying: { as: 'stands', reach: 'roof' }, sheds: null },
  table: {
    // Nobody gets on top, but it needs its shape for keeping players out
    floor: 'wood',
    snowballs: { high: TABLE.height, box: TABLE },
    branches: null,
    flying: { as: 'stands', reach: 0.9 },
    sheds: null,
  },
  sign: {
    floor: null,
    snowballs: { high: 1.7 },
    branches: null,
    // To the ends of its boards
    flying: { as: 'stands', reach: 0.8 },
    sheds: null,
  },
  rack: {
    floor: null,
    snowballs: { high: 1.5 },
    branches: null,
    flying: { as: 'stands', reach: 'radius' },
    sheds: null,
  },
  post: {
    floor: null,
    snowballs: { high: 1.2 },
    branches: null,
    flying: { as: 'stands', reach: 'radius' },
    sheds: null,
  },
  // So low and thin that everything flies over or through it
  rail: { floor: 'wood', snowballs: null, branches: null, flying: null, sheds: null },
  wreck: {
    floor: 'wood',
    snowballs: 'top',
    branches: null,
    flying: { as: 'stands', reach: 'radius' },
    sheds: null,
  },
  lighthouse: {
    floor: null,
    snowballs: { high: 9 },
    branches: null,
    flying: { as: 'stands', reach: 'radius' },
    sheds: null,
  },
  snowman: {
    floor: null,
    snowballs: { high: 1.35 },
    branches: null,
    flying: { as: 'stands', reach: 0.7 },
    sheds: null,
  },
  christmasTree: {
    floor: null,
    snowballs: null,
    branches: { from: 0.4, to: 3.6, wide: 1.3 },
    flying: { as: 'tree', reach: 1.4, high: 4.1 },
    sheds: null,
  },
  cane: {
    floor: null,
    snowballs: { high: 4.1 },
    branches: null,
    flying: { as: 'stands', reach: 0.6 },
    sheds: null,
  },
  heart: {
    floor: null,
    snowballs: { high: 4.4 },
    branches: null,
    flying: { as: 'stands', reach: 1.5 },
    sheds: null,
  },
  heartPole: {
    floor: null,
    snowballs: { high: 4.4 },
    branches: null,
    flying: { as: 'stands', reach: 0.5 },
    sheds: null,
  },
  // Only what they're tied to is hard
  balloons: {
    floor: null,
    snowballs: { high: 0.3 },
    branches: null,
    flying: { as: 'stands', reach: 0.7 },
    sheds: null,
  },
  eggTree: {
    floor: null,
    snowballs: { high: 2.4 },
    branches: null,
    flying: { as: 'tree', reach: 3.2, high: 7.2 },
    sheds: null,
  },
  eggBasket: {
    floor: null,
    snowballs: { high: 0.6 },
    branches: null,
    flying: { as: 'stands', reach: 0.6 },
    sheds: null,
  },
  ribbonPole: {
    floor: null,
    snowballs: { high: 4.4 },
    branches: null,
    flying: { as: 'stands', reach: 0.5 },
    sheds: null,
  },
  // Each of its feet, with half of the way to the other one
  arch: {
    floor: null,
    snowballs: { high: 1.5 },
    branches: null,
    flying: { as: 'stands', reach: 1.4 },
    sheds: null,
  },
  flagPole: {
    floor: null,
    snowballs: { high: 6.1 },
    branches: null,
    flying: { as: 'stands', reach: 1.3 },
    sheds: null,
  },
  grinningTree: {
    floor: null,
    snowballs: { high: 2.2 },
    branches: null,
    flying: { as: 'tree', reach: 1.75, high: 4.1 },
    sheds: null,
  },
  pumpkins: {
    floor: null,
    snowballs: { high: 0.8 },
    branches: null,
    flying: { as: 'stands', reach: 0.85 },
    sheds: null,
  },
  lanternPole: {
    floor: null,
    snowballs: { high: 4.4 },
    branches: null,
    // With the lantern on its arm
    flying: { as: 'stands', reach: 0.9 },
    sheds: null,
  },
} as const satisfies Record<PropKind, PropInfo>;

export const PROP_KINDS: Readonly<Record<PropKind, PropInfo>> = KINDS;

type With<Info extends keyof PropInfo, Value> = {
  [Kind in PropKind]: (typeof KINDS)[Kind][Info] extends Value ? Kind : never;
}[PropKind];
/** What players can get on top of, or into. */
export type ClimbedKind = Exclude<PropKind, With<'floor', null>>;
/** The trees that something falls off, and only those with leaves. */
export type SheddingKind = Exclude<PropKind, With<'sheds', null>>;
export type LeafyKind = With<'sheds', 'leaves'>;

export const sheds = (kind: PropKind): kind is SheddingKind => PROP_KINDS[kind].sheds !== null;
export const isLeafy = (kind: PropKind): kind is LeafyKind => PROP_KINDS[kind].sheds === 'leaves';
