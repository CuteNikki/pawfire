import { GAMES } from '../games';
import { hypot } from '../math/exact';
import { TABLE } from '../play/tables';
import { archAt, BEAMS, BRIDGE, deckTop } from './deck';
import type { Land } from './land';
import type { ClimbedKind } from './prop-kinds';
import { seenFrom, type Prop, type PropKind } from './props';
import { rockHeight, ROCKS } from './rock';
import { floorBelow, pushOutOf, roofOver, SHELTER_KINDS, shelterKind, SHELTERS, type Shelter } from './shelters';
import { OLD_TREE, WRECK, wreckWidth } from './spots';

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
/** How much of a player has to fit under the cloth, or under planks. */
export const PLAYER_HEIGHT = 1.15;
/** Below this, players are only as wide as their feet, and above it as their head, in metres. */
const HEAD_FROM = 0.55;
const FEET_RADIUS = 0.14;
/** The highest step players walk up without jumping. */
export const STEP_HEIGHT = 0.45;
const CLOTH = 0.045;
const FIRE = { radius: 0.95, height: 0.45 };
/** Nobody gets over a trunk, or jumps this high, in metres. */
const TREE_HEIGHT = 9;
const NO_JUMPING = 2;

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
  /** How high its underside is at a spot, for what is so thick that something can end up in between. */
  under?: (x: number, z: number) => number | null;
  /** What it takes up at a height, for those who are next to it on the side of a spot. */
  outline: (y: number, x: number, z: number) => Outline;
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

const makeShelter = (shelter: Shelter): Shape => ({
  height: shelter.top(0, 0),
  reach: hypot(
    Math.max(shelter.roof.half, shelter.step?.half ?? 0),
    Math.max(shelter.roof.depth, shelter.step?.depth ?? 0),
  ),
  top: (x, z) => (roofOver(shelter, x, z) === null ? null : shelter.top(x, z)),
  under: (x, z) => roofOver(shelter, x, z),
  outline: () => ({ halfX: shelter.roof.half, halfZ: shelter.roof.depth, radius: 0 }),
  floor: (x, z) => floorBelow(shelter, x, z),
  push: (x, z, y, radius) => pushOutOf(shelter, x, z, y, Math.min(radius, FEET_RADIUS), radius),
  ceiling: (x, z) => (roofOver(shelter, x, z) ?? shelter.roof.eaves) - PLAYER_HEIGHT,
});

/** A table with its benches: one block, as nobody fits in between, and too high to jump onto the board. */
const table: Shape = {
  height: NO_JUMPING,
  reach: hypot(TABLE.half, TABLE.bench.to),
  top: () => null,
  outline: () => ({ halfX: TABLE.half, halfZ: TABLE.bench.to, radius: 0 }),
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

const oldTree: Shape = {
  height: TREE_HEIGHT,
  reach: OLD_TREE.bench.to,
  top: (x, z) => {
    const away = Math.hypot(x, z);
    return away < OLD_TREE.bench.from || away > OLD_TREE.bench.to ? null : OLD_TREE.bench.height;
  },
  outline: (y) => ({ halfX: 0, halfZ: 0, radius: y < OLD_TREE.bench.height ? OLD_TREE.bench.to : OLD_TREE.trunk }),
};

/** Its deck leans to one side. */
const deckOfWreck = (x: number) => WRECK.deck + x * Math.tan(WRECK.tilt);
const wreck: Shape = {
  height: deckOfWreck(WRECK.wide),
  reach: WRECK.half,
  top: (x, z) => (Math.abs(z) > WRECK.half || Math.abs(x) > wreckWidth(z / WRECK.half) ? null : deckOfWreck(x)),
  outline: (_y, _x, z) => ({
    halfX: wreckWidth(Math.min(1, Math.max(-1, z / WRECK.half))),
    halfZ: WRECK.half,
    radius: 0,
  }),
};

/** In how many heights and ways around a rock is measured. */
const [LEVELS, WAYS] = [24, 40];
const levelOf = (part: number) => Math.min(LEVELS - 1, Math.max(0, Math.floor(part * LEVELS)));
const wayOf = (x: number, z: number) => Math.floor((Math.atan2(z, x) / (Math.PI * 2) + 1) * WAYS) % WAYS;

function makeRock(kind: number): Shape {
  const spots: { x: number; z: number; y: number }[] = [];
  for (let x = -1.1; x <= 1.1; x += 0.04) {
    for (let z = -1.1; z <= 1.1; z += 0.04) {
      const y = rockHeight(kind, x, z);
      if (y !== null) spots.push({ x, z, y });
    }
  }
  const height = Math.max(...spots.map(({ y }) => y));
  // How far from its middle it still reaches each height, all around it
  const levels = Array.from({ length: LEVELS }, () => new Float32Array(WAYS));
  for (const { x, z, y } of spots) {
    const reach = Math.hypot(x, z);
    const way = wayOf(x, z);
    for (let level = 0; level <= levelOf(y / height); level++) {
      const around = levels[level]!;
      around[way] = Math.max(around[way]!, reach);
    }
  }
  const reachAt = (y: number, x: number, z: number) => levels[levelOf(y / height)]![wayOf(x, z)]!;
  // Further out than this its sides are too steep to stand on
  const edge = Math.max(...levels[levelOf(0.35)]!);
  return {
    height,
    reach: 1.6,
    top: (x, z) => (Math.hypot(x, z) > edge ? null : rockHeight(kind, x, z)),
    outline: (y, x, z) => ({ halfX: 0, halfZ: 0, radius: reachAt(y, x, z) }),
  };
}

/** Everything else is round, and nobody gets on top of it. */
const SHAPES: Record<ClimbedKind, readonly Shape[]> = {
  log: [log],
  tent: [tent],
  shelter: SHELTER_KINDS.map((kind) => makeShelter(SHELTERS[kind])),
  campfire: [campfire],
  table: GAMES.map(() => table),
  rail: [rail],
  oldTree: [oldTree],
  wreck: [wreck],
  rock: ROCKS.map((_, kind) => makeRock(kind)),
};
const isClimbed = (kind: PropKind): kind is ClimbedKind => kind in SHAPES;
const shapeOf = ({ kind, shape }: Prop) => (isClimbed(kind) ? SHAPES[kind][shape] : undefined);

/** The highest anything to stand on gets above the ground. */
export const HIGHEST_TOP = Math.max(TENT.height + CLOTH, ...Object.values(SHELTERS).map(({ top }) => top(0, 0)));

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

/** How high its underside is there, which is as high as its top for most of them. */
export function undersideOf(prop: Prop, x: number, z: number) {
  const local = toLocal(prop, x, z);
  const under = shapeOf(prop)?.under?.(local.x, local.z) ?? null;
  return under === null ? topOf(prop, x, z) : prop.y + under * prop.scale;
}

/** Whether someone is in the campfire, or so close above it that they feel it. */
export function isInFire(land: Land, { x, y, z }: { x: number; y: number; z: number }) {
  const fire = land.fireNear(x, z);
  return Math.hypot(x - fire.x, z - fire.z) < FIRE.radius && y < land.terrainHeight(fire.x, fire.z) + FIRE.height + 0.2;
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
    // On top of it, also for those who got into its side, or on what lies below it
    const isOnTop = top <= y + step || y >= (undersideOf(prop, x, z) ?? top);
    const height = isOnTop ? top : floorOf(prop, x, z);
    if (height !== null && (isOnTop || height <= y + step) && height > surface.height) surface = { height, prop };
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

/** The roof a player with their feet at `y` is under, if any. */
const shelterAround = (land: Land, { x, y, z }: { x: number; y: number; z: number }) =>
  land.near(x, z).find((prop) => {
    if (prop.kind !== 'shelter' || topOf(prop, x, z) === null) return false;
    const under = undersideOf(prop, x, z);
    return under !== null && y < under - PLAYER_HEIGHT / 2;
  }) ?? null;

/** Whether a spot on the ground is in a tent or has another roof above it, or is within `margin` metres of that. */
export const isUnderRoof = (land: Land, x: number, z: number, margin = 0) =>
  isUnderTent(land, x, z, margin) ||
  land.near(x, z).some((prop) => {
    if (prop.kind !== 'shelter') return false;
    const local = toLocal(prop, x, z);
    return roofOver(SHELTERS[shelterKind(prop.shape)], local.x, local.z, margin) !== null;
  });

/** Whether someone at `y` has a tent or another roof above them, instead of being on top of it. */
export const hasRoofAbove = (land: Land, { x, y, z }: { x: number; y: number; z: number }) =>
  isUnderRoof(land, x, z) &&
  land.near(x, z).some((prop) => {
    const top = prop.kind === 'tent' || prop.kind === 'shelter' ? topOf(prop, x, z) : null;
    return top !== null && y < top - CLOTH * 2;
  });

/** The highest a player at a spot can get their feet, because of what's above them. */
export function ceilingAt(land: Land, x: number, z: number, y: number) {
  for (const deck of land.decks) {
    const top = deckTop(deck, x, z);
    if (top !== null && y < top - STEP_HEIGHT) return top - BEAMS - PLAYER_HEIGHT;
  }
  const roof = tentAround(land, { x, y, z }) ?? shelterAround(land, { x, y, z });
  const local = roof && toLocal(roof, x, z);
  const ceiling = local && shapeOf(roof)?.ceiling?.(local.x, local.z);
  return roof && ceiling !== undefined && ceiling !== null ? roof.y + ceiling * roof.scale : Infinity;
}

/** How high the planks are that someone is under, or within `margin` metres of being, or null if there are none. */
export function planksOver(land: Land, { x, y, z }: { x: number; y: number; z: number }, margin: number) {
  for (const deck of land.decks) {
    const { along, across } = seenFrom(deck, deck.rotation, { x, z });
    if (along < -margin || along > deck.length + margin || Math.abs(across) > deck.half + margin) continue;
    const bottom = deck.top + archAt(deck, along) - BEAMS;
    if (y < bottom) return bottom;
  }
  return null;
}

/**
 * Whether there's room for a player at `y`: on a dock or a bridge, up to a `step` below its planks, or all the way
 * under it, `ducking` by so many metres where it's deep enough.
 */
export function hasRoom(land: Land, x: number, z: number, y: number, step: number, ducking: number) {
  return land.decks.every((deck) => {
    const top = deckTop(deck, x, z);
    if (top === null || y >= top - step) return true;
    return Math.max(land.terrainHeight(x, z), y - ducking) + PLAYER_HEIGHT <= top - BEAMS;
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
  const beside = (y: number, wide: number) => pushFrom(shape, prop.scale, local, y, wide);
  const [low, high] = [beside(feet, Math.min(radius, FEET_RADIUS)), beside(feet + HEAD_FROM / prop.scale, radius)];
  const { depth, x: outX, z: outZ } = low.depth > high.depth ? low : high;
  return depth > 0 ? toWorld(prop, { x: (outX * depth) / prop.scale, z: (outZ * depth) / prop.scale }) : null;
}

/** How deep someone `wide` metres around is in a shape at a height, and the way out of it. */
function pushFrom(shape: Shape, scale: number, local: { x: number; z: number }, y: number, wide: number) {
  if (y >= shape.height) return { depth: 0, x: 0, z: 0 };
  const outline = shape.outline(y, local.x, local.z);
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
  return { depth: (outline.radius - distance) * scale + wide, x: outX, z: outZ };
}
