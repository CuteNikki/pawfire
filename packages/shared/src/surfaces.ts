import { rockHeight } from './rock';
import { CAMPFIRE, floorHeight, PROPS, terrainHeight, type Prop, type PropKind } from './world';

/** The log's roundness and half its length, and how high its middle lies. */
const LOG = { radius: 0.28, half: 0.95, middle: 0.24 };
/** Half the tent's width, its height and half its depth. Its cloth lies a little above that. */
export const TENT = { half: 1.35, height: 1.75, depth: 1.45 };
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
  /** How high its top is at a spot, or null where there's nothing to stand on. */
  top: (x: number, z: number) => number | null;
  /** What it takes up at a height, for those who are next to it. */
  outline: (y: number) => Outline;
}

const log: Shape = {
  height: LOG.middle + LOG.radius,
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
  top: (x, z) =>
    Math.abs(x) > TENT.half || Math.abs(z) > TENT.depth ? null : TENT.height * (1 - Math.abs(x) / TENT.half) + CLOTH,
  outline: (y) => ({
    halfX: TENT.half * (1 - Math.min(1, Math.max(0, y) / TENT.height)),
    halfZ: TENT.depth,
    radius: 0,
  }),
};

const campfire: Shape = {
  height: FIRE.height,
  top: (x, z) => (Math.hypot(x, z) > FIRE.radius ? null : FIRE.height),
  outline: () => ({ halfX: 0, halfZ: 0, radius: FIRE.radius }),
};

function makeRock(): Shape {
  const spots: { reach: number; y: number }[] = [];
  for (let x = -1.1; x <= 1.1; x += 0.04) {
    for (let z = -1.1; z <= 1.1; z += 0.04) {
      const y = rockHeight(x, z);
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
    top: (x, z) => (Math.hypot(x, z) > edge ? null : rockHeight(x, z)),
    outline: (y) => ({ halfX: 0, halfZ: 0, radius: reachAt(y) }),
  };
}

const SHAPES: Partial<Record<PropKind, Shape>> = { log, tent, campfire, rock: makeRock() };

/** The highest anything to stand on gets above the ground. */
export const HIGHEST_TOP = Math.max(...PROPS.map(({ kind, scale }) => (SHAPES[kind]?.height ?? 0) * scale));

/** A spot as a prop sees it, from its middle, before it was turned and scaled. */
function toLocal(prop: Prop, x: number, z: number) {
  const [dx, dz] = [(x - prop.x) / prop.scale, (z - prop.z) / prop.scale];
  const [sin, cos] = [Math.sin(prop.rotation), Math.cos(prop.rotation)];
  return { x: dx * cos - dz * sin, z: dx * sin + dz * cos };
}

/** How high a prop's top is at a spot, or null if there's nothing of it to stand on. */
export function topOf(prop: Prop, x: number, z: number) {
  const shape = SHAPES[prop.kind];
  if (!shape || Math.hypot(x - prop.x, z - prop.z) > 2.2 * prop.scale) return null;
  const local = toLocal(prop, x, z);
  const top = shape.top(local.x, local.z);
  return top === null ? null : prop.y + top * prop.scale;
}

/** Whether someone is in the campfire, or so close above it that they feel it. */
export function isInFire({ x, y, z }: { x: number; y: number; z: number }) {
  return (
    Math.hypot(x - CAMPFIRE.x, z - CAMPFIRE.z) < FIRE.radius &&
    y < terrainHeight(CAMPFIRE.x, CAMPFIRE.z) + FIRE.height + 0.2
  );
}

/** What carries a player with their feet at `y`: the ground, or a prop that isn't more than `step` above them. */
export function surfaceAt(x: number, z: number, y: number, step: number): { height: number; prop: Prop | null } {
  let surface: { height: number; prop: Prop | null } = { height: floorHeight(x, z), prop: null };
  for (const prop of PROPS) {
    const top = topOf(prop, x, z);
    if (top !== null && top <= y + step && top > surface.height) surface = { height: top, prop };
  }
  return surface;
}

/**
 * How far a player of `radius` has to move to get out of a prop's side, with their feet at `y`. Null if they
 * aren't in it, are over it, or can get onto it with a small `step`.
 */
export function pushOut(prop: Prop, x: number, z: number, y: number, radius: number, step: number) {
  const shape = SHAPES[prop.kind];
  const far = Math.hypot(x - prop.x, z - prop.z);
  if (!shape) {
    // A trunk or a post, too high to get on: a circle all the way up
    const depth = prop.radius + radius - far;
    if (depth <= 0) return null;
    return far === 0 ? { x: depth, z: 0 } : { x: ((x - prop.x) / far) * depth, z: ((z - prop.z) / far) * depth };
  }
  if (far > 2.2 * prop.scale + radius) return null;

  const feet = (y - prop.y + step) / prop.scale;
  if (feet >= shape.height) return null;
  const top = topOf(prop, x, z);
  if (top !== null && top <= y + step) return null;

  const local = toLocal(prop, x, z);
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
  const [sin, cos] = [Math.sin(prop.rotation), Math.cos(prop.rotation)];
  return { x: (outX * cos + outZ * sin) * depth, z: (outZ * cos - outX * sin) * depth };
}
