import type * as THREE from 'three';

const made = new Map<string, THREE.BufferGeometry>();

/** Shapes take a moment to sculpt, so each of them is only made once, when it's first needed or before that by the worker. */
export function once(key: string, make: () => THREE.BufferGeometry) {
  let geometry = made.get(key);
  if (!geometry) made.set(key, (geometry = make()));
  return geometry;
}

/** Everything made so far. */
export const allMade = () => [...made];
