import * as THREE from 'three';
import { MeshoptSimplifier } from 'three/addons/libs/meshopt_simplifier.module.js';

/** Something the corners of a shape know that can be seen. */
export interface Seen {
  array: THREE.TypedArray;
  itemSize: number;
  normalized: boolean;
  /** How far off the shape counts as where this is off by 1: in metres, or as a share of its size, as the error is. */
  weight: number;
  /** More than this, up or down, makes no difference anymore. */
  most: number;
}

export interface SimpleTask {
  id: number;
  position: Float32Array;
  index: THREE.TypedArray;
  /** How much of the triangles has to be left, from 0 to 1. */
  share: number;
  /** How far off it may be, in metres if it's absolute and as a share of its size otherwise. */
  error: number;
  isAbsolute: boolean;
  seen: Seen[];
}

export interface SimplerIndex {
  id: number;
  index: Uint16Array<ArrayBuffer> | Uint32Array<ArrayBuffer>;
}

/** Everything the corners know, one corner after the other. */
function mix(seen: readonly Seen[], corners: number) {
  const each = seen.reduce((sum, { itemSize }) => sum + itemSize, 0);
  const values = new Float32Array(corners * each);
  let start = 0;
  for (const { array, itemSize, normalized, most } of seen) {
    const attribute = new THREE.BufferAttribute(array, itemSize, normalized);
    for (let i = 0; i < corners; i++)
      for (let k = 0; k < itemSize; k++)
        values[i * each + start + k] = THREE.MathUtils.clamp(attribute.getComponent(i, k), -most, most);
    start += itemSize;
  }
  return { values, each };
}

/** Joins the same corners with fewer triangles, so what each corner knows stays right. */
function simplify({ position, index, share, error, isAbsolute, seen }: SimpleTask) {
  const all = Uint32Array.from(index);
  const target = Math.floor(all.length * share);
  const count = target - (target % 3);
  const flags = isAbsolute ? (['LockBorder', 'ErrorAbsolute'] as const) : (['LockBorder'] as const);
  if (!seen.length) return MeshoptSimplifier.simplify(all, position, 3, count, error, flags)[0];
  const { values, each } = mix(seen, position.length / 3);
  const size = isAbsolute ? MeshoptSimplifier.getScale(position, 3) : 1;
  const weights = seen.flatMap(({ itemSize, weight }) => Array<number>(itemSize).fill(weight / size));
  return MeshoptSimplifier.simplifyWithAttributes(
    all,
    position,
    3,
    values,
    each,
    weights,
    null,
    count,
    error,
    flags,
  )[0];
}

/** The most corners that numbers of 16 bits can tell apart. */
const SMALL = 2 ** 16 - 1;

self.onmessage = async ({ data }: MessageEvent<SimpleTask>) => {
  await MeshoptSimplifier.ready;
  const simpler = simplify(data);
  const index = data.position.length / 3 < SMALL ? Uint16Array.from(simpler) : Uint32Array.from(simpler);
  self.postMessage({ id: data.id, index } satisfies SimplerIndex, { transfer: [index.buffer] });
};
