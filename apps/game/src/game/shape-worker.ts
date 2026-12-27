import type * as THREE from 'three';

import { catShapes } from './cat-shapes';
import { festiveTasks } from './festive/sculpted';
import { biteTasks } from './foods';
import { glassesTasks } from './glasses';
import type { MadeShape } from './shape-maker';
import { allMade } from './shape-store';
import { shoeTasks } from './shoes';
import { wardrobeTasks } from './wardrobe';

const partsOf = ([name, { array, itemSize }]: [string, THREE.BufferAttribute | THREE.InterleavedBufferAttribute]) => ({
  name,
  array,
  itemSize,
});

function handOver(key: string, geometry: THREE.BufferGeometry, isAnimal: boolean) {
  const shape: MadeShape = {
    key,
    isAnimal,
    attributes: Object.entries(geometry.attributes).map(partsOf),
    stretched: geometry.morphAttributes.position?.[0]?.array ?? null,
    index: geometry.index?.array ?? null,
  };
  const arrays = [...shape.attributes.map(({ array }) => array), shape.stretched, shape.index];
  self.postMessage(shape, { transfer: arrays.flatMap((array) => array?.buffer ?? []) as ArrayBuffer[] });
}

// Sculpts everything that takes a while, next to the game, and hands over each shape as soon as it's done
for (const { key, make } of catShapes.animals()) handOver(key, make(), true);
const handedOver = new Set<string>();
for (const make of [...wardrobeTasks(), ...glassesTasks(), ...shoeTasks(), ...biteTasks(), ...festiveTasks()]) {
  make();
  for (const [key, geometry] of allMade()) {
    if (handedOver.has(key)) continue;
    handedOver.add(key);
    handOver(key, geometry, false);
  }
}
self.postMessage(null);
