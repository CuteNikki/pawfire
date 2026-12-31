import { cos, sin } from '../math/exact';
import type { Point } from './props';

/** Smaller places with a fire: those on big islands, away from the middle, and one on an `isle` that people swim to. */
export type HangoutKind = 'grove' | 'meadow' | 'cove' | 'lookout' | 'isle';

export interface Hangout extends Point {
  kind: HangoutKind;
  /** Which way it's open: to where people come from, or on top of a hill, to where there's the most to see. */
  heading: number;
  /** How far the bare ground around its fire reaches, in metres. */
  clearing: number;
}

interface Furniture extends Point {
  kind: 'tent' | 'log';
  rotation: number;
  scale: number;
}

const log = (x: number, z: number, rotation: number, scale = 1): Furniture => ({ kind: 'log', x, z, rotation, scale });
/** Logs around the fire, so many metres away from it and turned this far from the open side. */
const around = (away: number, turns: readonly number[]) =>
  turns.map((turn, i) => log(sin(turn) * away, cos(turn) * away, turn, i % 2 ? 0.96 : 1.06));

/** How far the bare ground reaches, and what stands around the fire, with the open side ahead, which is +z. */
export const HANGOUTS: Record<HangoutKind, { clearing: number; furniture: readonly Furniture[] }> = {
  /** Tents in the woods. */
  grove: {
    clearing: 4.6,
    furniture: [
      { kind: 'tent', x: -4.9, z: -4, rotation: 0.9, scale: 1 },
      { kind: 'tent', x: 4.8, z: -4.2, rotation: -0.85, scale: 1 },
      log(-3, 0.6, Math.PI / 2 + 0.2),
      log(2.9, 0.9, Math.PI / 2 - 0.25, 0.92),
      log(0.1, -3.1, 0.06, 1.05),
    ],
  },
  /** Room for many, out in the open. */
  meadow: { clearing: 5.4, furniture: around(4, [0.95, 1.85, 2.72, 3.6, 4.45, 5.35]) },
  /** On the beach, for looking over the fire at the sea. */
  cove: { clearing: 4.2, furniture: around(3.2, [0.72, 1.7, 4.6, 5.5]) },
  /** For whoever made it there, with room for something else beside it. */
  isle: {
    clearing: 2.5,
    furniture: [log(-2.6, 0.2, Math.PI / 2 + 0.2, 0.95), log(2.6, 0.4, Math.PI / 2 - 0.25, 0.95)],
  },
  lookout: {
    clearing: 2.7,
    furniture: [log(-2.8, -0.5, Math.PI / 2 + 0.3, 0.95), log(2.8, -0.5, Math.PI / 2 - 0.3, 0.95)],
  },
};
