import { deckTop } from './deck';
import type { Land } from './land';
import { seenFrom, type Prop, type PropKind } from './props';
import { natureOf, type Season } from './season';
import { OLD_TREE } from './spots';
import { topOf } from './surfaces';
import { TABLE } from './tables';

/** Somewhere in the world, or a way through it. */
export interface Place {
  x: number;
  y: number;
  z: number;
}

/** A snowball that leaves a paw, and how fast it goes, in m/s. */
export interface Throw {
  from: Place;
  velocity: Place;
}

export const SNOWBALL = {
  /** How fast they are thrown and pulled down, in m/s and m/s². */
  speed: 12.5,
  gravity: 11,
  radius: 0.075,
  /** How long it takes to make one, and to throw it after that, in seconds. */
  scoop: 0.6,
  windUp: 0.16,
  /** How high above someone's feet it leaves their paw, how far ahead of them and to their right, in metres. */
  high: 0.95,
  ahead: 0.3,
  aside: 0.16,
};
/** How far from someone their paw can be, in metres. */
const PAW_REACH = 2;
/** How close to where the server last heard of someone a ball has to come to have hit them, in metres. */
const CLOSE_ENOUGH = 2.2;
/** Nobody throws one so far that it takes longer than this, in seconds. */
export const LONGEST_THROW = 5;
/** How often it's worked out where one is, in seconds. */
const TICK = 1 / 90;
/** Above this there's snow on the ground, and further than this above that nobody reaches it, in metres. */
const SNOW = { from: 0.23, reach: 0.12 };

/** How high trunks and posts are, in metres, for what isn't scaled. Everything that isn't listed is flown through. */
const HEIGHTS: Partial<Record<PropKind, number>> = {
  pine: 1.4,
  oak: 3,
  birch: 3.6,
  sign: 1.7,
  rack: 1.5,
  post: 1.2,
  snowman: 1.35,
  cane: 1.1,
  heart: 1.2,
  heartPole: 2.7,
  balloons: 0.3,
  grinningTree: 2.2,
  pumpkins: 0.8,
  lanternPole: 2.9,
  stone: 1.6,
  lighthouse: 9,
};
/** Where branches begin and end, and how wide they are at the bottom, in metres. */
const BRANCHES: Partial<Record<PropKind, { from: number; to: number; wide: number }>> = {
  pine: { from: 0.8, to: 4.3, wide: 1.25 },
  christmasTree: { from: 0.4, to: 3.6, wide: 1.3 },
};
const SOLID = new Set<PropKind>(['log', 'rock', 'campfire', 'wreck']);
const ROOFS = new Set<PropKind>(['tent', 'shelter']);
/** Whatever is this close below the edge of a roof hits it, in metres. */
const EDGE = 0.3;

/** Whether there's snow at someone's feet. */
export function hasSnow(land: Land, season: Season, { x, y, z }: Place) {
  if (natureOf(season) !== 'winter') return false;
  const ground = land.terrainHeight(x, z);
  return ground > SNOW.from && Math.abs(y - ground) < SNOW.reach && land.inSpring({ x, y, z }) === 0;
}

/** Whether someone at a spot could throw one like that. */
export function canThrow({ from, velocity }: Throw, { x, y, z }: Place) {
  const near = Math.hypot(from.x - x, from.y - SNOWBALL.high - y, from.z - z) < PAW_REACH;
  return near && Math.hypot(velocity.x, velocity.y, velocity.z) < SNOWBALL.speed * 1.02;
}

/** Where it is so many seconds after it left the paw. */
export const flightAt = ({ from, velocity }: Throw, time: number): Place => ({
  x: from.x + velocity.x * time,
  y: from.y + velocity.y * time - (SNOWBALL.gravity * time * time) / 2,
  z: from.z + velocity.z * time,
});

/** What it hits: the ground or something hard, the branches of a tree, or the water. */
export type Hit = 'solid' | 'branches' | 'water';

function hitsProp(prop: Prop, before: Place, at: Place): Hit | null {
  const { kind, scale } = prop;
  const far = Math.hypot(at.x - prop.x, at.z - prop.z);
  const up = (at.y - prop.y) / scale;
  if (kind === 'oldTree') return far < OLD_TREE.trunk * scale && up < 5 ? 'solid' : null;
  if (kind === 'table') {
    const { along, across } = seenFrom(prop, prop.rotation, at);
    return up < TABLE.height && Math.abs(along) < TABLE.depth && Math.abs(across) < TABLE.half ? 'solid' : null;
  }
  const branches = BRANCHES[kind];
  if (branches && up > branches.from && up < branches.to) {
    const wide = (branches.wide * (branches.to - up)) / (branches.to - branches.from);
    if (far < wide * scale) return 'branches';
  }
  const height = HEIGHTS[kind];
  if (height !== undefined) return up < height && far < prop.radius ? 'solid' : null;
  if (!SOLID.has(kind) && !ROOFS.has(kind)) return null;
  const top = topOf(prop, at.x, at.z);
  if (top === null) return null;
  if (SOLID.has(kind)) return at.y < top ? 'solid' : null;
  // Through the cloth or the planks, from either side
  const last = topOf(prop, before.x, before.z);
  if (last === null) return at.y < top && at.y > top - EDGE ? 'solid' : null;
  return before.y < last !== at.y < top ? 'solid' : null;
}

/** When and where it ends if nobody is in its way, the same for everyone who sees it. `others` are more things to hit. */
export function landingOf(land: Land, thrown: Throw, others: readonly Prop[] = []) {
  let before = thrown.from;
  for (let time = TICK; time < LONGEST_THROW; time += TICK) {
    const at = flightAt(thrown, time);
    const { x, y, z } = at;
    const ground = land.terrainHeight(x, z);
    const isOver = (top: number | null) => top !== null && before.y >= top - 0.05 && y < top;
    if (land.inSpring(at) > 0 || (y <= 0 && ground < 0)) return { time, at, hit: 'water' as Hit };
    if (y < ground || land.decks.some((deck) => isOver(deckTop(deck, x, z)))) {
      return { time, at: { x, y: Math.max(y, ground), z }, hit: 'solid' as Hit };
    }
    for (const prop of [...land.near(x, z), ...others]) {
      const hit = hitsProp(prop, before, at);
      if (hit) return { time, at: before, hit };
    }
    before = at;
  }
  return { time: LONGEST_THROW, at: before, hit: 'solid' as Hit };
}

/** How to throw it for it to get to a spot in the lowest arc, or null if that's too far. */
export function aimAt(from: Place, to: Place): Place | null {
  const [dx, dz] = [to.x - from.x, to.z - from.z];
  const far = Math.max(0.01, Math.hypot(dx, dz));
  const { speed, gravity } = SNOWBALL;
  const squared = speed * speed;
  const root = squared * squared - gravity * (gravity * far * far + 2 * (to.y - from.y) * squared);
  if (root < 0) return null;
  const up = Math.atan((squared - Math.sqrt(root)) / (gravity * far));
  const flat = Math.cos(up) * speed;
  return { x: (dx / far) * flat, y: Math.sin(up) * speed, z: (dz / far) * flat };
}

/** Whether it may have hit someone by now, `since` seconds after it was thrown, as others see each other a moment late. */
export function mayHit(thrown: Throw, since: number, { x, y, z }: Place) {
  for (let time = 0; time < Math.min(since, LONGEST_THROW); time += TICK * 3) {
    const at = flightAt(thrown, time);
    if (Math.hypot(at.x - x, at.y - y - SNOWBALL.high / 2, at.z - z) < CLOSE_ENOUGH) return true;
  }
  return false;
}
