import { archAt, BRIDGE, deckTop } from './deck';
import { CAMPFIRE, type Land } from './land';
import type { Prop, PropKind } from './props';
import { rockHeight, ROCKS } from './rock';

/** The log's roundness and half its length, and how high its middle lies. */
const LOG = { radius: 0.28, half: 0.95, middle: 0.24 };
/** Half the tent's width, its height and half its depth. Its cloth lies a little above that. */
export const TENT = {
  half: 1.7,
  height: 2.3,
  depth: 1.75,
  /** How high the sheet lies on the ground in it. */ floor: 0.03,
};
/** The bed in it: half its width, where it starts and ends, and its height. */
export const BED = { half: 0.56, back: -1.55, front: 0.6, height: 0.2 };
/** How far from its middle players get inside a tent, before their head touches the cloth. */
const ROOM = 0.66;
/** How much of a player has to fit under the cloth. */
const PLAYER_HEIGHT = 1.15;
/** The highest step players walk up without jumping. */
export const STEP_HEIGHT = 0.45;
const CLOTH = 0.045;
const FIRE = { radius: 0.95, height: 0.45 };

/** A flat shape: a rectangle with round corners, or a circle if it has no sides. */
interface Outline {
  halfX: number;
  halfZ: number;
  radius: number;
}

/** Something players can get on top of, around 0, 0 and not turned. */
interface Shape {
  height: number;
  /** How far it reaches from its middle. */
  reach: number;
  /** How high its top is at a spot, or null where there's nothing to stand on. */
  top: (x: number, z: number) => number | null;
  /** What it takes up at a height, for those who are next to it. */
  outline: (y: number) => Outline;
  /** How high what lies inside it is at a spot, below its top. */
  floor?: (x: number, z: number) => number | null;
  /** Its own way of keeping players out of its sides, for what they can walk into. */
  push?: (x: number, z: number, y: number, radius: number) => { x: number; z: number } | null;
  /** The highest a player inside it can get their feet, at a spot. */
  ceiling?: (x: number, z: number) => number;
}

const log: Shape = {
  height: LOG.middle + LOG.radius,
  reach: 1,
  top: (x, z) =>
    Math.abs(x) > LOG.half || Math.abs(z) > LOG.radius ? null : LOG.middle + Math.sqrt(LOG.radius ** 2 - z ** 2),
  outline: (y) => ({
    halfX: LOG.half,
    halfZ: Math.sqrt(Math.max(0, LOG.radius ** 2 - Math.max(0, y - LOG.middle) ** 2)),
    radius: 0,
  }),
};

const tent: Shape = {
  height: TENT.height + CLOTH,
  reach: 2.5,
  top: (x, z) =>
    Math.abs(x) > TENT.half || Math.abs(z) > TENT.depth ? null : TENT.height * (1 - Math.abs(x) / TENT.half) + CLOTH,
  outline: (y) => ({
    halfX: TENT.half * (1 - Math.min(1, Math.max(0, y) / TENT.height)),
    halfZ: TENT.depth,
    radius: 0,
  }),
  floor: (x, z) => (Math.abs(x) < BED.half && z > BED.back && z < BED.front ? BED.height : TENT.floor),
  push: (x, z, y, radius) => {
    const cloth = TENT.half * (1 - Math.min(1, Math.max(0, y) / TENT.height));
    const [side, beside] = [x < 0 ? -1 : 1, Math.abs(x)];
    const inwards = { x: side * Math.min(0, ROOM - beside), z: 0 };
    if (z > TENT.depth || z < -TENT.depth) {
      // In front of it or behind it
      const [outX, outZ] = [Math.max(0, beside - cloth), Math.abs(z) - TENT.depth];
      const far = Math.hypot(outX, outZ);
      if (far >= radius || (z > 0 && beside <= ROOM)) return null;
      const depth = (radius - far) / Math.max(far, 0.001);
      // Through the opening, if that's closer
      if (z > 0 && beside - ROOM < radius - far) return inwards;
      return { x: side * outX * depth, z: Math.sign(z) * Math.max(outZ, 0.001) * depth };
    }
    if (beside >= cloth + radius) return null;
    // Out through the cloth for those who are outside, and back in for everyone else
    if (beside > (ROOM + cloth + radius) / 2) return { x: side * (cloth + radius - beside), z: 0 };
    const back = Math.max(0, radius - TENT.depth - z);
    return inwards.x || back ? { x: inwards.x, z: back } : null;
  },
  ceiling: (x) => TENT.height * (1 - Math.abs(x) / TENT.half) - PLAYER_HEIGHT,
};

const campfire: Shape = {
  height: FIRE.height,
  reach: FIRE.radius,
  top: (x, z) => (Math.hypot(x, z) > FIRE.radius ? null : FIRE.height),
  outline: () => ({ halfX: 0, halfZ: 0, radius: FIRE.radius }),
};

/** The rail of a bridge, along x: thin, as high above the planks everywhere, and nothing below them. */
const rail: Shape = {
  height: BRIDGE.arch + BRIDGE.rail,
  reach: BRIDGE.length / 2 + 0.1,
  top: (x, z) =>
    Math.abs(x) > BRIDGE.length / 2 || Math.abs(z) > BRIDGE.thick
      ? null
      : archAt(BRIDGE, x + BRIDGE.length / 2) + BRIDGE.rail,
  outline: () => ({ halfX: BRIDGE.length / 2, halfZ: BRIDGE.thick, radius: 0 }),
  push: (x, z, y, radius) => {
    const planks = archAt(BRIDGE, x + BRIDGE.length / 2);
    if (y > planks + BRIDGE.rail || y + PLAYER_HEIGHT < planks) return null;
    const [beyond, beside] = [Math.max(0, Math.abs(x) - BRIDGE.length / 2), Math.abs(z)];
    const reach = Math.sqrt(Math.max(0, radius ** 2 - beyond ** 2));
    if (!reach || beside >= BRIDGE.thick + reach) return null;
    return { x: 0, z: (z < 0 ? -1 : 1) * (BRIDGE.thick + reach - beside) };
  },
};

function makeRock(kind: number): Shape {
  const spots: { reach: number; y: number }[] = [];
  for (let x = -1.1; x <= 1.1; x += 0.04) {
    for (let z = -1.1; z <= 1.1; z += 0.04) {
      const y = rockHeight(kind, x, z);
      if (y !== null) spots.push({ reach: Math.hypot(x, z), y });
    }
  }
  const height = Math.max(...spots.map(({ y }) => y));
  // How far from its middle it still reaches each height
  const levels = Array.from({ length: 24 }, (_, i) => {
    const y = (height * i) / 24;
    return Math.max(...spots.filter((spot) => spot.y >= y).map(({ reach }) => reach));
  });
  const reachAt = (y: number) => levels[Math.min(23, Math.max(0, Math.floor((y / height) * 24)))] ?? 0;
  // Further out than this its sides are too steep to stand on
  const edge = reachAt(height * 0.35);
  return {
    height,
    reach: 1.6,
    top: (x, z) => (Math.hypot(x, z) > edge ? null : rockHeight(kind, x, z)),
    outline: (y) => ({ halfX: 0, halfZ: 0, radius: reachAt(y) }),
  };
}

const SHAPES: Partial<Record<PropKind, readonly Shape[]>> = {
  log: [log],
  tent: [tent],
  campfire: [campfire],
  rail: [rail],
  rock: ROCKS.map((_, kind) => makeRock(kind)),
};
const shapeOf = ({ kind, shape }: Prop) => SHAPES[kind]?.[shape];

/** The highest anything to stand on gets above the ground. */
export const HIGHEST_TOP = TENT.height + CLOTH;

/** A spot as a prop sees it, from its middle, before it was turned and scaled. */
function toLocal(prop: Prop, x: number, z: number) {
  const [dx, dz] = [(x - prop.x) / prop.scale, (z - prop.z) / prop.scale];
  const [sin, cos] = [Math.sin(prop.rotation), Math.cos(prop.rotation)];
  return { x: dx * cos - dz * sin, z: dx * sin + dz * cos };
}

/** A way to move as a prop sees it, turned and scaled like the prop. */
function toWorld(prop: Prop, { x, z }: { x: number; z: number }) {
  const [sin, cos] = [Math.sin(prop.rotation), Math.cos(prop.rotation)];
  return { x: (x * cos + z * sin) * prop.scale, z: (z * cos - x * sin) * prop.scale };
}

/** How high a prop's top is at a spot, or null if there's nothing of it to stand on. */
export function topOf(prop: Prop, x: number, z: number) {
  const shape = shapeOf(prop);
  if (!shape || Math.hypot(x - prop.x, z - prop.z) > shape.reach * prop.scale) return null;
  const local = toLocal(prop, x, z);
  const top = shape.top(local.x, local.z);
  return top === null ? null : prop.y + top * prop.scale;
}

/** Whether someone is in the campfire, or so close above it that they feel it. */
export function isInFire(land: Land, { x, y, z }: { x: number; y: number; z: number }) {
  return (
    Math.hypot(x - CAMPFIRE.x, z - CAMPFIRE.z) < FIRE.radius &&
    y < land.terrainHeight(CAMPFIRE.x, CAMPFIRE.z) + FIRE.height + 0.2
  );
}

/** What carries a player with their feet at `y`: the ground, or a prop that isn't more than `step` above them. */
export function surfaceAt(
  land: Land,
  x: number,
  z: number,
  y: number,
  step: number,
): { height: number; prop: Prop | null } {
  let surface: { height: number; prop: Prop | null } = { height: land.floorHeight(x, z, y + STEP_HEIGHT), prop: null };
  for (const prop of land.near(x, z)) {
    const top = topOf(prop, x, z);
    if (top === null) continue;
    // On top of it, or on what lies inside it
    const height = top <= y + step ? top : floorOf(prop, x, z);
    if (height !== null && height <= y + step && height > surface.height) surface = { height, prop };
  }
  return surface;
}

function floorOf(prop: Prop, x: number, z: number) {
  const local = toLocal(prop, x, z);
  const floor = shapeOf(prop)?.floor?.(local.x, local.z) ?? null;
  return floor === null ? null : prop.y + floor * prop.scale;
}

/** The tent a player with their feet at `y` is in, if any. */
export function tentAround(land: Land, { x, y, z }: { x: number; y: number; z: number }) {
  return (
    land.near(x, z).find((prop) => {
      if (prop.kind !== 'tent') return false;
      const top = topOf(prop, x, z);
      return top !== null && y < top - PLAYER_HEIGHT / 2 && Math.abs(toLocal(prop, x, z).x) < ROOM + 0.1;
    }) ?? null
  );
}

/** Whether a spot on the ground is in a tent, or within `margin` metres of one. */
export const isUnderTent = (land: Land, x: number, z: number, margin = 0) =>
  land.near(x, z).some((prop) => {
    if (prop.kind !== 'tent') return false;
    const local = toLocal(prop, x, z);
    return Math.abs(local.x) < TENT.half + margin && Math.abs(local.z) < TENT.depth + margin;
  });

/** The highest a player at a spot can get their feet, because of what's above them. */
export function ceilingAt(land: Land, x: number, z: number, y: number) {
  for (const deck of land.decks) {
    const top = deck.kind === 'bridge' ? deckTop(deck, x, z) : null;
    if (top !== null && y < top - STEP_HEIGHT) return top - BRIDGE.beams - PLAYER_HEIGHT;
  }
  const tent = tentAround(land, { x, y, z });
  const local = tent && toLocal(tent, x, z);
  const ceiling = local && shapeOf(tent)?.ceiling?.(local.x, local.z);
  return tent && ceiling !== undefined && ceiling !== null ? tent.y + ceiling * tent.scale : Infinity;
}

/** Whether there's room for a player at `y`: not inside a dock, and on a bridge or all the way below it. */
export function hasRoom(land: Land, x: number, z: number, y: number) {
  return land.decks.every((deck) => {
    const top = deckTop(deck, x, z);
    if (top === null || y >= top - STEP_HEIGHT) return true;
    return deck.kind === 'bridge' && y + PLAYER_HEIGHT <= top - BRIDGE.beams;
  });
}

/**
 * How far a player of `radius` has to move to get out of a prop's side, with their feet at `y`. Null if they
 * aren't in it, are over it, or can get onto it with a small `step`.
 */
export function pushOut(prop: Prop, x: number, z: number, y: number, radius: number, step: number) {
  const shape = shapeOf(prop);
  const far = Math.hypot(x - prop.x, z - prop.z);
  if (!shape) {
    // A trunk or a post, too high to get on: a circle all the way up
    const depth = prop.radius + radius - far;
    if (depth <= 0) return null;
    return far === 0 ? { x: depth, z: 0 } : { x: ((x - prop.x) / far) * depth, z: ((z - prop.z) / far) * depth };
  }
  if (far > shape.reach * prop.scale + radius) return null;

  const feet = (y - prop.y + step) / prop.scale;
  if (feet >= shape.height) return null;
  const top = topOf(prop, x, z);
  if (top !== null && top <= y + step) return null;

  const local = toLocal(prop, x, z);
  if (shape.push) {
    const push = shape.push(local.x, local.z, feet, radius / prop.scale);
    return push && toWorld(prop, push);
  }
  const outline = shape.outline(feet);
  const [overX, overZ] = [Math.abs(local.x) - outline.halfX, Math.abs(local.z) - outline.halfZ];
  const [signX, signZ] = [local.x < 0 ? -1 : 1, local.z < 0 ? -1 : 1];
  let [outX, outZ] = [Math.max(0, overX) * signX, Math.max(0, overZ) * signZ];
  let distance = Math.hypot(outX, outZ);
  if (distance === 0) {
    // Inside it: out through the nearest side
    distance = Math.max(overX, overZ);
    [outX, outZ] = overX > overZ ? [signX, 0] : [0, signZ];
  } else {
    [outX, outZ] = [outX / distance, outZ / distance];
  }
  const depth = (outline.radius - distance) * prop.scale + radius;
  if (depth <= 0) return null;
  return toWorld(prop, { x: (outX * depth) / prop.scale, z: (outZ * depth) / prop.scale });
}
