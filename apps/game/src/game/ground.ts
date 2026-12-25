import { CAMPFIRE, isOverDock, isUnderTent, pathDistance, surfaceAt, terrainHeight } from '@campfire/shared';

import { MELTED, SETTLED } from './settled';

/** Once this much of the ground is covered, people walk on snow. */
const DEEP = 0.6;

export const GROUND_COLORS = { sand: '#efd9a4', wetSand: '#cfb27c', dirt: '#c99a67' };

/** How far the bare ground around the fire reaches. */
const CLEARING = 6.6;
/** Below these heights there's sand, and wet sand, in metres. */
const SAND = 0.92;
const WET_SAND = 0.12;
/** How much the edges of each kind waver. */
const RAGGED = { dirt: 1.6, sand: 0.6, wetSand: 0.15 };
/** Someone this far above the ground stands on something else, in metres. */
const ABOVE = 0.12;

export type Ground = 'snow' | 'grass' | 'dirt' | 'sand' | 'wetSand' | 'wood' | 'stone';

/** Metres to the bare ground of the path and the camp, below 0 on it. */
export const troddenDistance = (x: number, z: number) => Math.min(pathDistance(x, z), Math.hypot(x, z) - CLEARING);

const { sin } = Math;
/** The same as `ragged` in the shader below. */
const ragged = (x: number, z: number) =>
  sin(x * 2.3 + z * 1.1) * 0.1 +
  sin(z * 3.1 - x * 1.7) * 0.1 +
  sin(x * 9 + sin(z * 7) * 1.5) * 0.035 +
  sin(z * 11 + sin(x * 8) * 1.5) * 0.035;

/** The ground's color at `spot`, with `edge` as its distance to the bare ground, and grass in `vColor`. */
export const GROUND_SHADER = `vec2 p = spot.xz;
  float ragged = sin(p.x * 2.3 + p.y * 1.1) * 0.1 + sin(p.y * 3.1 - p.x * 1.7) * 0.1
    + sin(p.x * 9.0 + sin(p.y * 7.0) * 1.5) * 0.035 + sin(p.y * 11.0 + sin(p.x * 8.0) * 1.5) * 0.035;
  vec3 ground = mix(dirt, vColor.rgb, above(0.0, edge + ragged * ${RAGGED.dirt.toFixed(2)}));
  ground = mix(sand, ground, above(${SAND.toFixed(2)}, spot.y + ragged * ${RAGGED.sand.toFixed(2)}));
  ground = mix(wetSand, ground, above(${WET_SAND.toFixed(2)}, spot.y + ragged * ${RAGGED.wetSand.toFixed(2)}));
  diffuseColor.rgb *= ground;`;

/** What someone with their feet at `y` stands on, or null in the water, and on what nothing comes off. */
export function groundAt(x: number, y: number, z: number): Ground | null {
  const height = terrainHeight(x, z);
  if (y > height + ABOVE) {
    const kind = surfaceAt(x, z, y, ABOVE).prop?.kind;
    if (kind === 'rock') return 'stone';
    return kind === 'log' || (!kind && isOverDock(x, z)) ? 'wood' : null;
  }
  if (height < 0 || isUnderTent(x, z)) return null;
  const wavers = ragged(x, z);
  if (height + wavers * RAGGED.wetSand < WET_SAND) return 'wetSand';
  if (height + wavers * RAGGED.sand < SAND) return 'sand';
  return troddenDistance(x, z) + wavers * RAGGED.dirt < 0 ? 'dirt' : 'grass';
}

/** The same, but on snow once enough of it lies there. */
export function feltAt(x: number, y: number, z: number): Ground | null {
  const ground = groundAt(x, y, z);
  if (SETTLED.snowCover.value < DEEP || !ground || ground === 'wetSand') return ground;
  // On rocks and logs it's too thin for prints, but it still flies up
  return Math.hypot(x - CAMPFIRE.x, z - CAMPFIRE.z) < MELTED ? ground : 'snow';
}
