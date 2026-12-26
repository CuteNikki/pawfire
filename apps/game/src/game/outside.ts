import * as THREE from 'three';

import { isChanged, seeThrough, type Air } from './scatter';
import { snowy } from './settled';
import { isLineMaterial, lineLike } from './toon';

/** From how many metres in front of the player on something gives way to them, and its lines, which do so `wider` around them. */
export interface Clears {
  closest: number;
  lines: { closest: number; wider: number };
}
export const CLEARS = {
  /** Lines do so much closer to the player, as the far side of them would fill the hole with ink. */
  usual: { closest: 0.5, lines: { closest: 0.15, wider: 0.06 } },
  /** What players can stand on only does further away, or they'd lose the floor around them. */
  floors: { closest: 1, lines: { closest: 1, wider: 0.02 } },
} as const satisfies Record<string, Clears>;
/** Nobody can hide behind what's lower than this, in metres. */
const LOW = 0.7;

const [without, staying] = [new WeakSet<THREE.Material>(), new WeakSet<THREE.Material>()];
/** No snow settles on this, such as on what has a roof above it. */
export function snowless<Material extends THREE.Material>(material: Material) {
  without.add(material);
  return material;
}
/** This never gives way to the player, such as what they lie on. */
export function stays<Material extends THREE.Material>(material: Material) {
  staying.add(material);
  return material;
}

const alike = new WeakSet<THREE.InstancedMesh>();
/** Copies of something that are treated like everything else, such as the pieces of a string. */
export function together<Copies extends THREE.InstancedMesh>(copies: Copies) {
  alike.add(copies);
  return copies;
}

/** Those of an island are all the same, so there's one for each width and distance. */
const lines = new WeakMap<Air, Map<string, THREE.Material>>();
function clearLine(line: THREE.Material, air: Air, { closest, wider }: Clears['lines']) {
  const all = lines.get(air) ?? new Map<string, THREE.Material>();
  lines.set(air, all);
  const { width, make } = lineLike(line);
  const key = `${width} ${closest}`;
  const clear = all.get(key) ?? seeThrough(make(), air, closest, wider);
  all.set(key, clear);
  return clear;
}

/** With `clears` as null for what's too low to give way. */
function weatherproof(material: THREE.Material, air: Air, clears: Clears | null) {
  // Those take care of it themselves
  if (material instanceof THREE.ShaderMaterial) return material;
  const givesWay = !staying.has(material) && !isChanged(material, 'see-through') ? clears : null;
  if (isLineMaterial(material)) return givesWay ? clearLine(material, air, givesWay.lines) : material;
  const snows = material instanceof THREE.MeshToonMaterial && !without.has(material) && !isChanged(material, 'snow');
  if (!givesWay && !snows) return material;
  // What isn't outside may be made of the same
  const own = isChanged(material) ? material : material.clone();
  if (material.defines) own.defines = { ...material.defines };
  if (snows) snowy(own);
  return givesWay ? seeThrough(own, air, givesWay.closest) : own;
}

/**
 * For everything that stands in the world: snow settles on it, and it gives way to a player behind it. That's how it is
 * unless a material was marked as `snowless` or `stays`, or already has its own way of doing it.
 */
export function outside<Made extends THREE.Object3D>(root: Made, air: Air, clears: Clears = CLEARS.usual) {
  const isTall = new THREE.Box3().setFromObject(root).max.y - root.position.y > LOW;
  const made = new Map<THREE.Material, THREE.Material>();
  root.traverse((part) => {
    if (!(part instanceof THREE.Mesh) || Array.isArray(part.material)) return;
    // Many copies of something are made for where they are
    if (part instanceof THREE.InstancedMesh && !alike.has(part)) return;
    const material: THREE.Material = part.material;
    const own = made.get(material) ?? weatherproof(material, air, isTall ? clears : null);
    made.set(material, own);
    part.material = own;
  });
  return root;
}
