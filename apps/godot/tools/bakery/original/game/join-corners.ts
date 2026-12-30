import * as THREE from 'three';

/** Corners that are closer than this in everything they know are the same one. */
const SAME = 1e-5;

/** Mixes a number into a hash. */
const mix = (hash: number, value: number) => Math.imul(hash ^ value, 0x01000193) >>> 0;

/**
 * The same shape, but with each corner that several triangles share only there once. Only then can it be made simpler, and
 * the graphics card has less to work out. Returns null for one that has it that way already.
 */
export function joinCorners(shape: THREE.BufferGeometry) {
  if (shape.index || shape.morphAttributes.position) return null;
  const all = Object.entries(shape.attributes);
  // What belongs to each copy of a shape isn't about its corners
  const known = all.filter(([, attribute]) => !(attribute instanceof THREE.InstancedBufferAttribute));
  if (!known.every(([, attribute]) => attribute instanceof THREE.BufferAttribute)) return null;
  const { count } = shape.getAttribute('position');
  const each = known.reduce((sum, [, { itemSize }]) => sum + itemSize, 0);
  const values = new Int32Array(count * each);
  let start = 0;
  for (const [, { array, itemSize }] of known) {
    for (let i = 0; i < count; i++)
      for (let k = 0; k < itemSize; k++)
        values[i * each + start + k] = Math.round((array[i * itemSize + k] ?? 0) / SAME);
    start += itemSize;
  }

  const isSame = (a: number, b: number) => {
    for (let k = 0; k < each; k++) if (values[a * each + k] !== values[b * each + k]) return false;
    return true;
  };
  // Twice as many places as corners, for most of them to be free
  const places = new Int32Array(2 ** Math.ceil(Math.log2(count * 2 + 1))).fill(-1);
  const kept: number[] = [];
  const index = new Uint32Array(count);
  for (let i = 0; i < count; i++) {
    let hash = 0x811c9dc5;
    for (let k = 0; k < each; k++) hash = mix(hash, values[i * each + k] ?? 0);
    let place = (hash ^ (hash >>> 15)) & (places.length - 1);
    let found = places[place] ?? -1;
    while (found >= 0 && !isSame(kept[found] ?? 0, i)) {
      place = (place + 1) & (places.length - 1);
      found = places[place] ?? -1;
    }
    if (found < 0) {
      found = places[place] = kept.length;
      kept.push(i);
    }
    index[i] = found;
  }

  const joined = new THREE.BufferGeometry();
  for (const [name, attribute] of all) {
    const { array, itemSize, normalized } = attribute;
    if (attribute instanceof THREE.InstancedBufferAttribute) {
      joined.setAttribute(name, attribute);
      continue;
    }
    const Values = array.constructor as new (length: number) => THREE.TypedArray;
    const less = new Values(kept.length * itemSize);
    kept.forEach((corner, i) => {
      for (let k = 0; k < itemSize; k++) less[i * itemSize + k] = array[corner * itemSize + k] ?? 0;
    });
    joined.setAttribute(name, new THREE.BufferAttribute(less, itemSize, normalized));
  }
  joined.setIndex(new THREE.BufferAttribute(index, 1));
  joined.boundingSphere = shape.boundingSphere;
  return joined;
}
