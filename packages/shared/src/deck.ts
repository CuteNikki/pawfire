import { sin } from './exact';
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

export const DOCK = { length: 20, half: 1.5, top: 0.9 };
export const BRIDGE = {
  length: 9.8,
  half: 1.15,
  top: 1.27,
  arch: 0.72,
  /** How high its rails are above the planks, and half how thick. */
  rail: 0.78,
  thick: 0.07,
  /** How far its beams reach below the top of the planks. */
  beams: 0.26,
};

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
