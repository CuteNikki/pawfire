import { deckTop } from '../land/deck';
import type { Land } from '../land/land';
import { PROP_KINDS } from '../land/prop-kinds';
import { seenFrom, type Prop } from '../land/props';
import { topOf, undersideOf } from '../land/surfaces';
import { natureOf, type Season } from '../sky/season';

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
  /** How fast they are thrown and pulled down, in m/s and m/s²: 27 metres far at most where it's flat. */
  speed: 17,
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
const TICK = 1 / 120;
/** Above this there's snow on the ground, and further than this above that nobody reaches it, in metres. */
const SNOW = { from: 0.23, reach: 0.12 };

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
  const { scale, radius, rotation } = prop;
  const { snowballs, branches } = PROP_KINDS[prop.kind];
  const far = Math.hypot(at.x - prop.x, at.z - prop.z);
  const up = (at.y - prop.y) / scale;
  if (branches && up > branches.from && up < branches.to) {
    const wide = (branches.wide * (branches.to - up)) / (branches.to - branches.from);
    if (far < wide * scale) return 'branches';
  }
  if (!snowballs) return null;
  if (typeof snowballs === 'object') {
    if (up >= snowballs.high) return null;
    if (!('box' in snowballs)) return far < (snowballs.wide ? snowballs.wide * scale : radius) ? 'solid' : null;
    const { along, across } = seenFrom(prop, rotation, at);
    const { half, depth } = snowballs.box;
    return Math.abs(along) < depth * scale && Math.abs(across) < half * scale ? 'solid' : null;
  }
  const top = topOf(prop, at.x, at.z);
  if (top === null) return null;
  if (snowballs === 'top') return at.y < top ? 'solid' : null;
  // Through the cloth or the planks, from either side
  const [last, under] = [topOf(prop, before.x, before.z), undersideOf(prop, at.x, at.z) ?? top];
  if (last === null) return at.y < top && at.y > Math.min(under, top - EDGE) ? 'solid' : null;
  return (before.y < last ? at.y >= under : at.y < top) ? 'solid' : null;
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
