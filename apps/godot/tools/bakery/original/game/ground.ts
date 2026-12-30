import { isUnderTent, PROP_KINDS, smoothstep, surfaceAt, topOf } from '@campfire/shared';

import { burningNear, land } from './here';
import { isInPuddle } from './puddles';
import { MELTED, SETTLED } from './settled';

/** Once this much of the ground is covered, people walk on snow. */
const DEEP = 0.6;

export const GROUND_COLORS = { sand: '#efd9a4', wetSand: '#cfb27c', dirt: '#c99a67' };

/** Below these heights there's sand, and wet sand, in metres. Rivers only have a thin line of it. */
const SAND = { coast: 0.92, river: 0.26 };
const WET_SAND = 0.12;
/** Between these distances from the coast, the sand of the beach ends. */
const INLAND = { from: -8, to: -15 };
/** How much the edges of each kind waver. */
const RAGGED = { dirt: 1.6, sand: 0.6, wetSand: 0.15 };
/** Someone this far above the ground stands on something else, in metres. */
const ABOVE = 0.12;

/** Whether someone with their feet at `y` stands on the ground itself, instead of on something above it. */
export const isOnGround = ({ x, y, z }: { x: number; y: number; z: number }) => y <= land.terrainHeight(x, z) + ABOVE;

export type Ground = 'snow' | 'grass' | 'dirt' | 'sand' | 'wetSand' | 'wood' | 'stone';

/** Below this height there's sand at a spot. */
export function sandLine(x: number, z: number) {
  const inland = smoothstep(-INLAND.from, -INLAND.to, -land.coastDistance(x, z)) * (1 - land.onStrand(x, z));
  return SAND.coast + (SAND.river - SAND.coast) * inland;
}

const { sin } = Math;
/** The same as `ragged` in the shader below. */
const ragged = (x: number, z: number) =>
  sin(x * 2.3 + z * 1.1) * 0.1 +
  sin(z * 3.1 - x * 1.7) * 0.1 +
  sin(x * 9 + sin(z * 7) * 1.5) * 0.035 +
  sin(z * 11 + sin(x * 8) * 1.5) * 0.035;

/**
 * The ground's color at `spot`, with `edge` as its distance to the bare ground, `sandy` as the height sand ends at,
 * and grass in `vColor`.
 */
export const GROUND_SHADER = `vec2 p = spot.xz;
  float ragged = sin(p.x * 2.3 + p.y * 1.1) * 0.1 + sin(p.y * 3.1 - p.x * 1.7) * 0.1
    + sin(p.x * 9.0 + sin(p.y * 7.0) * 1.5) * 0.035 + sin(p.y * 11.0 + sin(p.x * 8.0) * 1.5) * 0.035;
  vec3 ground = mix(dirt, vColor.rgb, above(0.0, edge + ragged * ${RAGGED.dirt.toFixed(2)}));
  ground = mix(sand, ground, above(0.0, spot.y - sandy + ragged * ${RAGGED.sand.toFixed(2)}));
  ground = mix(wetSand, ground, above(${WET_SAND.toFixed(2)}, spot.y + ragged * ${RAGGED.wetSand.toFixed(2)}));
  diffuseColor.rgb *= ground;`;

/** What someone with their feet at `y` stands on, or null in the water, and on what nothing comes off. */
export function groundAt(x: number, y: number, z: number): Ground | null {
  const height = land.terrainHeight(x, z);
  const kind = surfaceAt(land, x, z, y, ABOVE).prop?.kind;
  // The step of a shelter is hardly higher than the ground
  if (kind === 'shelter' || !isOnGround({ x, y, z })) {
    if (!kind) return land.floorHeight(x, z, y + ABOVE) > height ? 'wood' : null;
    const { floor } = PROP_KINDS[kind];
    return floor === 'cloth' ? null : floor;
  }
  if (height < 0 || isUnderTent(land, x, z) || land.inSpring({ x, y, z }) > 0) return null;
  const wavers = ragged(x, z);
  if (height + wavers * RAGGED.wetSand < WET_SAND) return 'wetSand';
  if (height + wavers * RAGGED.sand < sandLine(x, z)) return 'sand';
  return land.bareDistance(x, z) + wavers * RAGGED.dirt < 0 ? 'dirt' : 'grass';
}

/** How far away the snow can be that someone reaches for, and in how many ways around them to look, in metres. */
const SNOW_REACH = 0.7;
const WAYS = 12;
/** Which ones snow stays on, unlike where everyone walks and where the waves get to. */
const KEEPS_SNOW = new Set<Ground | null>(['grass', 'sand']);

/** The closest way to where there's snow in winter, in radians around y, or null if there's none within reach. Right here is `yaw`. */
export function wayToSnow({ x, y, z }: { x: number; y: number; z: number }, yaw: number) {
  const lies = (atX: number, atZ: number) => {
    const fire = burningNear(atX, atZ);
    const isCold = Math.hypot(atX - fire.x, atZ - fire.z) > MELTED + SNOW_REACH;
    return isCold && KEEPS_SNOW.has(groundAt(atX, y, atZ));
  };
  if (lies(x, z)) return yaw;
  // Straight ahead first, and then further and further to both sides
  for (let i = 0; i < WAYS; i++) {
    const way = yaw + (Math.ceil(i / 2) * (i % 2 ? 1 : -1) * Math.PI * 2) / WAYS;
    if (lies(x + sin(way) * SNOW_REACH, z + Math.cos(way) * SNOW_REACH)) return way;
  }
  return null;
}

/** Whether they stand on something that snow never gets to: all of a shelter but its roof. */
function isDry(x: number, y: number, z: number) {
  const { prop } = surfaceAt(land, x, z, y, ABOVE);
  if (prop?.kind !== 'shelter') return false;
  const roof = topOf(prop, x, z);
  return roof === null || y < roof - ABOVE;
}

/** The same, but on snow once enough of it lies there, and in puddles after it poured. */
export function feltAt(x: number, y: number, z: number): Ground | 'puddle' | null {
  const ground = groundAt(x, y, z);
  if (ground === 'dirt' && isInPuddle(x, z)) return 'puddle';
  if (SETTLED.snowCover.value < DEEP || !ground || ground === 'wetSand' || isDry(x, y, z)) return ground;
  // It flies up from rocks and logs as well, where it's too thin for prints
  const fire = burningNear(x, z);
  // Nor is there much where everyone walks
  return ground === 'dirt' || Math.hypot(x - fire.x, z - fire.z) < MELTED ? ground : 'snow';
}
