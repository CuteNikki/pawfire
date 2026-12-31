import { cos, hypot, sin } from '../math/exact';
import { makeNoise } from '../math/noise';
import { between } from '../math/random';
import type { HangoutKind } from './hangouts';
import { smoothstep, type Point } from './props';

/** What makes islands of one size different from others. */
export interface Plan {
  /** Half the width of the square that holds it with its shallows, in metres. */
  half: number;
  /** How much land there is, in square metres. */
  area: number;
  /** The round piece of land the camp is on. */
  core: number;
  /** How many arms of land it has. */
  arms: readonly [number, number];
  /** Level ground around the fire: all of it up to here, and nothing of it from there on. */
  level: readonly [number, number];
  /** How far from the fire the river is at least, and how far where it comes closest. */
  river: readonly [number, number];
  hills: readonly [number, number];
  docks: number;
  /** Whether one of them is a big one, if there's a place for that. */
  harbor: boolean;
  bridges: number;
  /** How far the bare ground around the fire reaches, in metres. */
  clearing: number;
  /** How much further apart everything stands at the camp than usual. */
  wider: number;
  /** How far from the fire players start, in metres. */
  spawn: number;
  /** The same for the signs, where ways leave the camp. */
  signs: number;
  /** More logs around the fire, and how far away. */
  seats: { count: number; away: number } | null;
  /** Its smaller camps. */
  hangouts: readonly HangoutKind[];
  /** How many places there are to find, besides those. */
  spots: number;
  /** How many roofs there are by the fire at most, and whether there's only one of each kind on the whole island. */
  roofs: { fire: number; unique: boolean };
}

export interface Round extends Point {
  radius: number;
}

/**
 * What an island looks like as a whole, whatever its size: with arms to all sides, stretched out, around a bay, or in one
 * piece. Then how much of it is woods, and how hilly it is.
 */
export interface Character {
  shape: 'arms' | 'long' | 'bay' | 'round';
  woods: 'few' | 'some' | 'many';
  hills: 'few' | 'some' | 'many';
}
const one = <Item>(random: () => number, items: readonly Item[]) => items[Math.floor(random() * items.length)] as Item;
export const makeCharacter = (random: () => number): Character => ({
  shape: one(random, ['arms', 'long', 'bay', 'round']),
  woods: one(random, ['few', 'some', 'some', 'many']),
  hills: one(random, ['few', 'some', 'some', 'many']),
});

/** An arm of land: which way it goes, how it bends, and what it's made of. */
interface Arm {
  turn: number;
  bend: number;
  pieces: number;
  radius: readonly [number, number];
}
function makeArms(random: () => number, shape: Character['shape'], plan: Plan): Arm[] {
  const start = random() * Math.PI * 2;
  if (shape === 'long')
    return [0, Math.PI].map((turn) => ({
      turn: start + turn + between(random, -0.4, 0.4),
      bend: between(random, -0.3, 0.3),
      pieces: Math.floor(between(random, 3, 6)),
      radius: [9, 15],
    }));
  if (shape === 'bay')
    // Both of them bend towards each other, with the bay in between
    return [-1, 1].map((side) => ({
      turn: start + side * between(random, 1.2, 1.6),
      bend: -side * between(random, 0.34, 0.5),
      pieces: Math.floor(between(random, 3, 5.4)),
      radius: [10, 16],
    }));
  const count = shape === 'round' ? 6 : Math.round(between(random, ...plan.arms));
  return Array.from({ length: count }, (_, i) => ({
    turn: start + ((i + between(random, -0.28, 0.28)) / count) * Math.PI * 2,
    bend: between(random, -0.75, 0.75),
    pieces: shape === 'round' ? 1 : Math.floor(between(random, 1, 4.6)),
    radius: shape === 'round' ? [14, 22] : [10, 21],
  }));
}

/**
 * An island of its own beside the big one: how often there's one, how wide it is, how much water is around it at least,
 * and from how far away people swim there at most, in metres.
 */
const ISLE = { chance: 0.6, radius: [12, 14.5], water: 14, reach: 26, tries: 500 } as const;

/** A piece of an arm, and the one before it. */
interface Piece extends Round {
  after: Piece | null;
}
/** Land between two pieces that aren't close enough to touch: how wide it is next to the smaller one, and at least, in metres. */
const NECK = { share: 0.62, least: 9 };

/** How softly round pieces of land grow together, in metres. */
const SOFT = 9;
/** How far the coast wanders in and out, in metres: in long curves and in short ones. */
const WANDERS = { far: 11, long: 27, near: 4.5, short: 9.5 };

/** At the edge of its square it's at least this far to the coast, in metres. */
const EDGE = 32;

/** The smaller of two distances, rounded off where they are nearly the same. */
function softMin(a: number, b: number, soft: number) {
  const h = Math.max(0, soft - Math.abs(a - b)) / soft;
  return Math.min(a, b) - (h * h * soft) / 4;
}

const area = (inside: (x: number, z: number) => boolean, half: number, step = 4) => {
  let count = 0;
  for (let x = -half; x <= half; x += step) for (let z = -half; z <= half; z += step) if (inside(x, z)) count++;
  return count * step * step;
};

/** Where a line from the middle outwards last crosses the coast. */
export function lastShore(shore: (x: number, z: number) => number, angle: number, half: number) {
  for (let distance = half; distance > 0; distance -= 1) {
    if (shore(sin(angle) * distance, cos(angle) * distance) < 0) return distance;
  }
  return 0;
}

/** A place in the sea with water all around it, but not too far from the coast. */
function findIsle(random: () => number, shore: (x: number, z: number) => number, half: number): Round | null {
  for (let i = 0; i < ISLE.tries; i++) {
    const radius = between(random, ...ISLE.radius);
    const most = half - EDGE - radius - 2;
    const [x, z] = [between(random, -most, most), between(random, -most, most)];
    if (shore(x, z) < radius) continue;
    const around = (away: number) =>
      Array.from({ length: 48 }, (_, k) => {
        const angle = (k / 48) * Math.PI * 2;
        return shore(x + sin(angle) * away, z + cos(angle) * away);
      });
    if (around(radius + ISLE.water).some((away) => away < 4)) continue;
    if (around(radius + ISLE.water / 2).some((away) => away < 1.5)) continue;
    if (around(radius + ISLE.reach).some((away) => away < -2)) return { x, z, radius };
  }
  return null;
}

/**
 * The shape of an island: about how many metres a spot is from its coast, below 0 on land. It's made of round pieces
 * of land in a few arms that grow into each other, with coves cut out of it, and a coast that wanders. Some have an `isle`
 * beside them.
 */
export function makeCoast(random: () => number, plan: Plan, shape: Character['shape']) {
  const { half, core } = plan;
  const far = half - 34;
  const arms: Piece[] = [];
  for (const arm of makeArms(random, shape, plan)) {
    let { turn } = arm;
    let [x, z] = [sin(turn) * core * 0.5, cos(turn) * core * 0.5];
    let after: Piece | null = null;
    for (let i = 0; i < arm.pieces; i++) {
      const radius = between(random, ...arm.radius) * (1 - i * 0.1);
      const stride = radius * between(random, 0.75, 1.25) + 5;
      x += sin(turn) * stride;
      z += cos(turn) * stride;
      turn += arm.bend + between(random, -0.3, 0.3);
      after = { x, z, radius, after };
      arms.push(after);
    }
  }
  // Stretched until it's as big as it should be, apart from the camp's own piece
  const noises = [makeNoise(Math.floor(random() * 2 ** 31)), makeNoise(Math.floor(random() * 2 ** 31))] as const;
  let land: (Round & { from: Round })[] = [];
  let cuts: Round[] = [];
  let islets: Round[] = [];
  const shore = (x: number, z: number) => {
    const wander =
      (noises[0](x / WANDERS.long, z / WANDERS.long) - 0.5) * 2 * WANDERS.far +
      (noises[1](x / WANDERS.short, z / WANDERS.short) - 0.5) * 2 * WANDERS.near;
    let distance = hypot(x, z) - core;
    for (const one of land) {
      distance = softMin(distance, hypot(x - one.x, z - one.z) - one.radius, SOFT);
      const { from } = one;
      const [dx, dz] = [one.x - from.x, one.z - from.z];
      const part = Math.min(1, Math.max(0, ((x - from.x) * dx + (z - from.z) * dz) / Math.max(1, dx * dx + dz * dz)));
      const wide = Math.max(NECK.least, Math.min(one.radius, from.radius) * NECK.share);
      distance = softMin(distance, hypot(x - from.x - dx * part, z - from.z - dz * part) - wide, SOFT);
    }
    // Less of it at the camp, which needs its room
    distance += wander * smoothstep(core * 0.5, core * 1.1, hypot(x, z));
    for (const cut of cuts) distance = -softMin(-distance, hypot(x - cut.x, z - cut.z) - cut.radius, SOFT * 0.8);
    for (const islet of islets)
      distance = Math.min(distance, hypot(x - islet.x, z - islet.z) - islet.radius + wander * 0.3);
    // Whatever happens, it ends in time
    return Math.max(distance, Math.max(Math.abs(x), Math.abs(z)) - half + EDGE);
  };
  let scale = 1;
  for (let i = 0; i < 5; i++) {
    const middle = { x: 0, z: 0, radius: core };
    const scaled = (one: Piece): Round => {
      const reach = hypot(one.x, one.z) * scale;
      const radius = one.radius * scale;
      const pull = Math.min(1, (far - radius) / Math.max(1, reach));
      return { x: one.x * scale * pull, z: one.z * scale * pull, radius };
    };
    land = arms.map((one) => ({ ...scaled(one), from: one.after ? scaled(one.after) : middle }));
    // Not all of the way at once, or it goes too far
    scale *= 1 + (Math.min(1.3, Math.sqrt(plan.area / area((x, z) => shore(x, z) < -3, half))) - 1) * 0.9;
  }

  const coves: Round[] = [];
  for (let left = Math.round(between(random, 1, 3)); left > 0; left--) {
    const turn = random() * Math.PI * 2;
    const reach = lastShore(shore, turn, half);
    const radius = between(random, 7, 14);
    if (reach - radius < core + 6) continue;
    coves.push({ x: sin(turn) * reach, z: cos(turn) * reach, radius });
  }
  cuts = coves;
  const small: Round[] = [];
  for (let left = Math.round(between(random, 0, 3)); left > 0; left--) {
    const turn = random() * Math.PI * 2;
    const radius = between(random, 6, 9);
    const reach = lastShore(shore, turn, half) + radius + between(random, 8, 15);
    if (reach < half - 32) small.push({ x: sin(turn) * reach, z: cos(turn) * reach, radius });
  }
  islets = small;
  const isle = random() < ISLE.chance ? findIsle(random, shore, half) : null;
  if (isle) islets = [...small, isle];
  return { shore, isle };
}
