import { between, createRandom } from './random';
import { ROCKS } from './rock';

/**
 * The island, as plain numbers: the client builds its models from this and walks on it, and the server
 * checks positions against it. One unit is one metre, y is up, and the sea is at y = 0.
 */

export interface Point {
  x: number;
  z: number;
}

export type PropKind =
  'pine' | 'oak' | 'rock' | 'tent' | 'log' | 'campfire' | 'sign' | 'rack' | 'snowman' | 'christmasTree' | 'cane';

export interface Prop extends Point {
  kind: PropKind;
  /** Height of the ground it stands on. */
  y: number;
  rotation: number;
  scale: number;
  /** Players can't get closer to its middle than this. */
  radius: number;
  /** Which of its shapes a rock has. */
  shape: number;
}

/** How deep players can wade: up to their chin. Further out it goes down steeply. */
export const WADE_DEPTH = 0.62;
/** The shallows: down to here the beach just goes on, and then it levels off until it's almost `WADE_DEPTH` deep. */
const SHALLOWS = { beach: 0.35, floor: 0.6 };
/** Where they end, as how deep the beach would be there if it went on, and where the seabed is reached again. */
const DROP = { from: 1.6, to: 2.4 };
/** The seabed stops here. */
const SEABED = -4;
/** Half the width of the square that holds the whole island and its shallows. */
export const WORLD_HALF_SIZE = 72;
/** Nobody gets further out than this from the middle, in metres. */
export const SEA_END = 84;

const SHORE_RADIUS = 44;
const CAMP_RADIUS = 10;
const CAMP_HEIGHT = 1.6;

export const CAMPFIRE: Point = { x: 0, z: 0 };

/** The dock: a flat rectangle reaching out into the sea along +z. */
export const DOCK = { minX: -1.5, maxX: 1.5, minZ: 38, maxZ: 58, top: 0.9 };

/** Where the floaties hang, by the start of the dock. */
export const RACK: Point = { x: 3.2, z: 37.4 };

export const SPAWN: Point = { x: 0, z: 5 };

/** Where the tents stand, and which way they look. The ground is level there. */
const TENTS = [
  { x: -6.8, z: -5.4, rotation: 0.9 },
  { x: 6.6, z: -5.8, rotation: -0.85 },
];

const HILLS = [
  { x: -22, z: -14, height: 5.5, spread: 11 },
  { x: 18, z: -22, height: 4, spread: 10 },
  { x: 25, z: 12, height: 2.2, spread: 8 },
  { x: -20, z: 18, height: 1.6, spread: 8 },
];

function smoothstep(from: number, to: number, value: number) {
  const t = Math.min(1, Math.max(0, (value - from) / (to - from)));
  return t * t * (3 - 2 * t);
}

/** Height of the ground as if the beach went on evenly into the sea. */
export function beachHeight(x: number, z: number) {
  const distance = Math.hypot(x, z);
  const angle = Math.atan2(z, x);
  // The coast wobbles in and out, but not at the dock, which has to meet the beach
  const shore = SHORE_RADIUS + (Math.sin(angle * 3 + 0.6) * 2.4 + Math.sin(angle * 7) * 0.9) * (1 - dockSide(x, z));

  let land = CAMP_HEIGHT;
  for (const hill of HILLS) {
    land += hill.height * Math.exp(-((x - hill.x) ** 2 + (z - hill.z) ** 2) / (hill.spread * hill.spread));
  }
  land += (Math.sin(x * 0.31) * Math.cos(z * 0.27) + Math.sin(x * 0.13 + z * 0.19)) * 0.22;

  let flatness = 1 - smoothstep(CAMP_RADIUS * 0.7, CAMP_RADIUS * 1.6, distance);
  for (const tent of TENTS) {
    flatness = Math.max(flatness, 1 - smoothstep(2.7, 6, Math.hypot(x - tent.x, z - tent.z)));
  }
  land = land * (1 - flatness) + CAMP_HEIGHT * flatness;

  const sea = smoothstep(shore - 11, shore + 13, distance);
  return land * (1 - sea) + SEABED * sea;
}

/** Height of the ground, without the dock. */
export function terrainHeight(x: number, z: number) {
  const height = beachHeight(x, z);
  const { beach, floor } = SHALLOWS;
  if (height > -beach) return height;
  const room = floor - beach;
  const shallow = beach + room * (1 - Math.exp((height + beach) / room));
  const drop = smoothstep(DROP.from, DROP.to, -height);
  return -(shallow + (Math.max(-height, floor - SEABED / 2) - shallow) * drop);
}

/** 1 in the direction of the dock, falling to 0 around it. */
function dockSide(x: number, z: number) {
  return z > 0 ? 1 - smoothstep(6, 16, Math.abs(x)) : 0;
}

export function isOverDock(x: number, z: number) {
  return x >= DOCK.minX && x <= DOCK.maxX && z >= DOCK.minZ && z <= DOCK.maxZ;
}

/** Height a player stands at: the dock where there is one, or the ground. */
export function floorHeight(x: number, z: number) {
  const terrain = terrainHeight(x, z);
  return isOverDock(x, z) ? Math.max(DOCK.top, terrain) : terrain;
}

/** Whether the sea is too deep to stand in at a spot. */
export const isDeep = (x: number, z: number) => floorHeight(x, z) < -WADE_DEPTH;

/** The closest dry and free spot on the beach for someone out at sea. */
export function shoreNear(x: number, z: number): Point {
  const direction = Math.atan2(z, x);
  for (let i = 0; i < 200; i++) {
    // A little further to either side each time
    const angle = direction + Math.ceil(i / 2) * 0.03 * (i % 2 ? 1 : -1);
    for (let distance = SEA_END; distance > 0; distance -= 0.25) {
      const spot = { x: Math.cos(angle) * distance, z: Math.sin(angle) * distance };
      if (terrainHeight(spot.x, spot.z) < 0.35) continue;
      const free = Math.abs(spot.x) > DOCK.maxX + 0.6 || spot.z < DOCK.minZ - 0.6;
      if (free && !isBlocked(spot.x, spot.z)) return spot;
      break;
    }
  }
  return SPAWN;
}

/** Whether something stands, or the sea is too deep, at a spot. */
export function isBlocked(x: number, z: number) {
  if (isDeep(x, z)) return true;
  return PROPS.some((prop) => Math.hypot(x - prop.x, z - prop.z) < prop.radius);
}

function place(kind: PropKind, x: number, z: number, radius: number, rotation = 0, scale = 1, shape = 0): Prop {
  return { kind, x, z, y: terrainHeight(x, z), radius, rotation, scale, shape };
}

/** The camp around the fire, placed by hand. */
const CAMP: Prop[] = [
  place('campfire', CAMPFIRE.x, CAMPFIRE.z, 0.95),
  place('log', -3.1, 0.35, 0.75, Math.PI / 2 + 0.16),
  place('log', 3, 0.75, 0.7, Math.PI / 2 - 0.24, 0.92),
  place('log', 0.2, -3.2, 0.82, 0.08, 1.1),
  ...TENTS.map(({ x, z, rotation }) => place('tent', x, z, 2.4, rotation)),
  place('sign', 4.3, 9.5, 0.35, 0.25),
  place('rack', RACK.x, RACK.z, 0.4, -0.75),
];

/** Metres to the edge of the path from the camp to the dock, below 0 on it. */
export function pathDistance(x: number, z: number) {
  const beyond = Math.max(0, -z, z - (DOCK.minZ + 2));
  return Math.abs(x - pathCenter(z)) - 1.4 + beyond;
}

/** Whether a spot is on the path, which is kept free. */
export function isOnPath(x: number, z: number, margin = 0) {
  return pathDistance(x, z) < margin;
}

/** The path swings gently, and is straight where it meets the camp and the dock. */
function pathCenter(z: number) {
  const t = Math.min(1, Math.max(0, z / DOCK.minZ));
  return Math.sin(t * Math.PI * 2) * 2.6 * Math.sin(t * Math.PI);
}

/** How deep in the woods a spot is: 1 among the trees, 0 out in a clearing. */
export function woods(x: number, z: number) {
  const wave = Math.sin(x * 0.19 + Math.sin(z * 0.11 + 1) * 1.6) + Math.sin(z * 0.17 + Math.sin(x * 0.14) * 1.5 + 2);
  return smoothstep(-0.35, 0.45, wave);
}

/** How far branches reach, in metres, for a tree that isn't scaled. */
const BRANCHES: Partial<Record<PropKind, number>> = { pine: 1.35, oak: 2.1 };

function scatter() {
  const random = createRandom(2412);
  const placed: Prop[] = [];

  const add = (kind: 'pine' | 'oak' | 'rock', x: number, z: number, size: number, lowest: number) => {
    const radius = (kind === 'rock' ? 0.85 : 0.45) * size;
    if (terrainHeight(x, z) < lowest) return false;
    if (Math.hypot(x, z) < CAMP_RADIUS + 1.5 || isOnPath(x, z, 1.8)) return false;
    // Branches may touch, but not grow through each other
    const isTooClose = placed.some((prop) => {
      const isRock = kind === 'rock' || prop.kind === 'rock';
      const room = isRock
        ? radius + prop.radius + 0.2
        : (BRANCHES[kind] ?? 0) * size + (BRANCHES[prop.kind] ?? 0) * prop.scale;
      return Math.hypot(prop.x - x, prop.z - z) < room;
    });
    if (isTooClose) return false;
    // One after the other, for no two next to each other to be the same
    const shape = kind === 'rock' ? placed.filter((prop) => prop.kind === kind).length % ROCKS.length : 0;
    placed.push(place(kind, x, z, radius, random() * Math.PI * 2, size, shape));
    return true;
  };
  const anywhere = () => between(random, -SHORE_RADIUS, SHORE_RADIUS);
  const fill = (count: number, put: (x: number, z: number) => boolean) => {
    let left = count;
    for (let attempt = 0; attempt < count * 100 && left > 0; attempt++) if (put(anywhere(), anywhere())) left--;
  };

  // Oaks out in the open, pines close together with small ones at the edge of the woods
  fill(16, (x, z) => woods(x, z) < 0.4 && add('oak', x, z, between(random, 0.85, 1.4), 1.2));
  fill(135, (x, z) => {
    const depth = woods(x, z);
    if (random() > depth ** 2) return false;
    return add('pine', x, z, between(random, 0.6, 0.95) + depth * 0.4, 1);
  });
  // Rocks lie together, a big one with smaller ones around it
  fill(13, (x, z) => {
    if (!add('rock', x, z, between(random, 0.95, 1.4), 0.1)) return false;
    for (let i = Math.floor(between(random, 0, 3)); i > 0; i--) {
      const turn = random() * Math.PI * 2;
      add('rock', x + Math.cos(turn) * 2.1, z + Math.sin(turn) * 2.1, between(random, 0.45, 0.75), 0.1);
    }
    return true;
  });
  return placed;
}

export const PROPS: readonly Prop[] = [...CAMP, ...scatter()];
