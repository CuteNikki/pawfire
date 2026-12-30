import {
  beside,
  between,
  CAMPFIRE,
  isReachable,
  shelterKind,
  SHELTERS,
  TENT,
  type Land,
  type Point,
  type Pose,
  type Prop,
} from '@campfire/shared';

/** Where players start around the fire: how far from it, and from the edge of its clearing, in metres. */
const AROUND = { least: 4, edge: 1 };
/** How far apart players start, and what everyone needs around them, in metres. */
const APART = 1.6;
const ROOM = 1;
/** How many spots to look at for one that's free. */
const SPOTS = 200;
/** The widest things may begin so far behind the camera, in metres. */
const SPREADS = 4;
/** How far to turn from one to the next, for them to fill a circle evenly, in radians. */
const GOLDEN = Math.PI * (3 - Math.sqrt(5));

/**
 * The first thing they see is the camp, from a camera that's so far behind them in metres. A metre ahead of it, the picture reaches
 * so far to each side. What's closer to it than `close` covers no more than that.
 */
const CAMERA = { behind: 5, wide: 0.83, close: 0.8 };
/** How much of the picture may have something tall in front of it, as a share of its width. */
const COVERED = 0.12;
/**
 * How far what's too tall to look over gets from its middle, in metres. Every season has something else at the same few spots:
 * a tree, something small, and posts for lights. Those are thin, but a post right across the picture is worse than its size.
 */
const TALL: Partial<Record<Prop['kind'], number>> = {
  pine: 1.5,
  oak: 1.2,
  birch: 0.7,
  oldTree: 1.5,
  sign: 0.7,
  rack: 0.6,
};
const FESTIVE = { tree: 2.2, corner: 0.6, post: 0.35 };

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

/** Everything tall that's close enough to the fire to be in front of someone who comes there, and how far each reaches. */
function tallAround(land: Land) {
  const far = land.clearing + CAMERA.behind + SPREADS;
  const { tree, snowman, canes } = land.winter;
  const found = [
    { x: tree.x, z: tree.z, reach: FESTIVE.tree },
    { x: snowman.x, z: snowman.z, reach: FESTIVE.corner },
    ...canes.map(({ x, z }) => ({ x, z, reach: FESTIVE.post })),
  ];
  for (const prop of land.props) {
    if (Math.hypot(prop.x, prop.z) > far) continue;
    const reach = reachOf(prop);
    if (reach) found.push({ x: prop.x, z: prop.z, reach: reach * prop.scale });
  }
  return found;
}

function reachOf(prop: Prop) {
  if (prop.kind === 'tent') return TENT.half;
  if (prop.kind !== 'shelter') return TALL[prop.kind];
  const { half, depth } = SHELTERS[shelterKind(prop.shape)].roof;
  return Math.max(half, depth);
}

/** How much of the first picture is covered for someone there who looks at the fire, as a share of its width. */
function coveredAt(x: number, z: number, tall: ReturnType<typeof tallAround>) {
  const out = Math.hypot(x, z) || 1;
  const [awayX, awayZ] = [x / out, z / out];
  let covered = 0;
  for (const { x: itsX, z: itsZ, reach } of tall) {
    const [fromX, fromZ] = [itsX - x, itsZ - z];
    const ahead = CAMERA.behind - fromX * awayX - fromZ * awayZ;
    if (ahead < -reach || ahead > CAMERA.behind) continue;
    const aside = fromX * awayZ - fromZ * awayX;
    const edge = CAMERA.wide * Math.max(ahead, CAMERA.close);
    covered += Math.max(0, Math.min(edge, aside + reach) - Math.max(-edge, aside - reach)) / (edge * 2);
  }
  return covered;
}

/** Somewhere around the fire in the middle, where nobody else is, and with a free view of the camp if there's a spot like that. */
export function spawnPose(land: Land, others: readonly Point[], random: () => number): Pose {
  const isFree = (x: number, z: number, room: number) =>
    !land.isBlocked(x, z) &&
    land.terrainHeight(x, z) >= 0.3 &&
    others.every((other) => Math.hypot(other.x - x, other.z - z) >= room);
  let spot: Point | null = null;
  let least = Infinity;
  const tall = tallAround(land);
  for (let i = 0; i < SPOTS * 2 && least > COVERED; i++) {
    if (i === SPOTS && spot) break;
    const { x, z } = beside(
      CAMPFIRE,
      random() * Math.PI * 2,
      between(random, AROUND.least, land.clearing - AROUND.edge),
    );
    if (!isFree(x, z, i < SPOTS ? APART : ROOM)) continue;
    const covered = coveredAt(x, z, tall);
    if (covered >= least) continue;
    spot = { x, z };
    least = covered;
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
