import { sin } from '../math/exact';
import { seenFrom, type Point } from './props';

/** Planks to walk on: a dock out into the sea, or a bridge across the river. */
export interface Deck extends Point {
  kind: 'dock' | 'bridge';
  /** Which way it goes from its beginning at `x` and `z`. */
  rotation: number;
  length: number;
  /** Half its width. */
  half: number;
  /** Height of its planks at both ends. */
  top: number;
  /** How much higher they are in the middle. */
  arch: number;
}

/** How thick planks are, and how far the beams reach below the top of them, in metres. */
export const PLANK = 0.1;
export const BEAMS = 0.26;
/** `aside` is how far next to the planks its posts stand, the first one at `from` and then one `every` so many metres. */
export const DOCK = { half: 1.5, top: 1, posts: { from: 2, every: 4.4, aside: 0.08, radius: 0.15 } };
/** How long docks can be, in metres, each with a pair of posts more than the one before: they end just past the last one. */
export const DOCK_LENGTHS = [1, 2, 3, 4].map((pairs) => DOCK.posts.from + pairs * DOCK.posts.every + 0.4);
export const BRIDGE = {
  length: 9.8,
  half: 1.15,
  top: 1.27,
  arch: 0.72,
  /** How high its rails are above the planks, and half how thick. */
  rail: 0.78,
  thick: 0.07,
};

/** Where a dock's posts are, in metres from its beginning. */
export const postsAlong = ({ length }: Pick<Deck, 'length'>) =>
  Array.from(
    { length: Math.floor((length - DOCK.posts.from) / DOCK.posts.every) + 1 },
    (_, i) => DOCK.posts.from + i * DOCK.posts.every,
  );

/** How much higher than its ends a bridge is, `along` metres from its beginning. */
export const archAt = ({ length, arch }: Pick<Deck, 'length' | 'arch'>, along: number) =>
  arch * sin(Math.PI * Math.min(1, Math.max(0, along / length)));

/** How high its planks are at a spot, or null next to it. */
export function deckTop(deck: Deck, x: number, z: number) {
  if (Math.abs(x - deck.x) > deck.length + 1 || Math.abs(z - deck.z) > deck.length + 1) return null;
  const { along, across } = seenFrom(deck, deck.rotation, { x, z });
  if (along < 0 || along > deck.length || Math.abs(across) > deck.half) return null;
  return deck.top + archAt(deck, along);
}
