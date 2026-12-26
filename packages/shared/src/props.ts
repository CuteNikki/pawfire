import { cos, sin } from './exact';

export interface Point {
  x: number;
  z: number;
}

export type PropKind =
  | 'pine'
  | 'oak'
  | 'birch'
  | 'rock'
  | 'tent'
  | 'shelter'
  | 'log'
  | 'campfire'
  | 'sign'
  | 'rack'
  | 'rail'
  | 'post'
  | 'snowman'
  | 'christmasTree'
  | 'cane'
  | 'heart'
  | 'heartPole'
  | 'balloons'
  | 'eggTree'
  | 'eggBasket'
  | 'ribbonPole'
  | 'arch'
  | 'flagPole'
  | 'grinningTree'
  | 'pumpkins'
  | 'lanternPole'
  | 'oldTree'
  | 'stone'
  | 'wreck'
  | 'lighthouse'
  | 'table';

/** Something that stands on an island. */
export interface Prop extends Point {
  kind: PropKind;
  /** Height of the ground it stands on. */
  y: number;
  rotation: number;
  scale: number;
  /** Players can't get closer to its middle than this. */
  radius: number;
  /** Which of its shapes a rock has, or which of the games is on a table at first. */
  shape: number;
  /** The boards of a sign, from top to bottom. */
  boards?: readonly Board[];
}

/** A place that a sign tells the way to, for someone who comes from the camp. */
export interface Board {
  name: string;
  way: 'left' | 'ahead' | 'right';
}

/** From 0 to 1 while `value` goes from one edge to the other, slowly at both ends. */
export function smoothstep(from: number, to: number, value: number) {
  const t = Math.min(1, Math.max(0, (value - from) / (to - from)));
  return t * t * (3 - 2 * t);
}

/** A spot `along` and `across` something that is turned by `rotation`, which looks along +z without that. */
export const beside = ({ x, z }: Point, rotation: number, along: number, across = 0): Point => ({
  x: x + sin(rotation) * along + cos(rotation) * across,
  z: z + cos(rotation) * along - sin(rotation) * across,
});

/** The other way around: how far along and across something a spot is. */
export function seenFrom({ x, z }: Point, rotation: number, spot: Point) {
  const [dx, dz] = [spot.x - x, spot.z - z];
  const [ahead, aside] = [sin(rotation), cos(rotation)];
  return { along: dx * ahead + dz * aside, across: dx * aside - dz * ahead };
}
