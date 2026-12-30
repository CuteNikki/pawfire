import { beside, between, CAMPFIRE, isReachable, type Land, type Point, type Pose } from '@campfire/shared';

/** Where players start around the fire: how far from it, and from the edge of its clearing, in metres. */
const AROUND = { least: 4, edge: 1 };
/** How far apart players start, and what everyone needs around them, in metres. */
const APART = 1.6;
const ROOM = 1;
/** How many spots to look at for one that's free. */
const SPOTS = 200;
/** How far to turn from one to the next, for them to fill a circle evenly, in radians. */
const GOLDEN = Math.PI * (3 - Math.sqrt(5));

/** Where to put someone next to someone else: how far away in metres, and how many spots around them to look at. */
const BESIDE = { away: 1.4, spots: 8 };

/** They may have drifted a little further since they were last heard of, in metres. */
const DRIFTED = 3;

/** Whether someone who went under comes back on a beach close by, which is the only way to get far at once. */
export function isWashedAshore(land: Land, from: Pose, to: Pose) {
  if (!land.isDeep(from.x, from.z, from.y) || from.y > 0) return false;
  if (land.terrainHeight(to.x, to.z) < 0.3 || !land.isHome(to)) return false;
  const shore = land.shoreNear(from.x, from.z);
  return Math.hypot(to.x - from.x, to.z - from.z) < Math.hypot(shore.x - from.x, shore.z - from.z) + DRIFTED;
}

/** Nobody flies just because they say so. */
export const onFoot = ({ x, y, z, yaw, speed, grounded, gait, low, dozes }: Pose): Pose => ({
  x,
  y,
  z,
  yaw,
  speed,
  grounded,
  ...(gait && { gait }),
  ...(low && { low }),
  ...(dozes && { dozes }),
});

/** The first free spot around someone, looking at them, or right where they are. */
export function poseBeside(land: Land, other: Pose): Pose {
  for (let i = 0; i < BESIDE.spots; i++) {
    // In front of them comes first
    const angle = other.yaw + (i * 2 * Math.PI) / BESIDE.spots;
    const [x, z] = [other.x + Math.sin(angle) * BESIDE.away, other.z + Math.cos(angle) * BESIDE.away];
    const y = land.floorHeight(x, z, other.y + ROOM);
    if (land.isBlocked(x, z) || land.isDeep(x, z) || Math.abs(y - other.y) > ROOM) continue;
    if (isReachable(land, x, y, z)) return { x, y, z, yaw: angle + Math.PI, speed: 0, grounded: true };
  }
  return { ...other, speed: 0 };
}

/** Somewhere around the fire in the middle, where nobody else is. */
export function spawnPose(land: Land, others: readonly Point[], random: () => number): Pose {
  const isFree = (x: number, z: number, room: number) =>
    !land.isBlocked(x, z) &&
    land.terrainHeight(x, z) >= 0.3 &&
    others.every((other) => Math.hypot(other.x - x, other.z - z) >= room);
  let spot: Point | null = null;
  for (let i = 0; i < SPOTS * 2 && !spot; i++) {
    const { x, z } = beside(
      CAMPFIRE,
      random() * Math.PI * 2,
      between(random, AROUND.least, land.clearing - AROUND.edge),
    );
    if (isFree(x, z, i < SPOTS ? APART : ROOM)) spot = { x, z };
  }
  // It's crowded there: as close as there's room
  for (let i = 0; i < SPOTS && !spot; i++) {
    const [turned, out] = [i * GOLDEN, APART * Math.sqrt(i)];
    const x = land.spawn.x + Math.cos(turned) * out;
    const z = land.spawn.z + Math.sin(turned) * out;
    if (isFree(x, z, ROOM)) spot = { x, z };
  }
  const { x, z } = spot ?? land.spawn;
  // Facing the fire
  return { x, y: land.floorHeight(x, z), z, yaw: Math.atan2(-x, -z), speed: 0, grounded: true };
}
