import * as THREE from 'three';

import type { Look } from '@campfire/shared';

import { catShapes, isCovered } from './cat-shapes';

/** A shape on its way from the worker, in parts that can be handed over without copying them. */
export interface MadeShape {
  key: string;
  attributes: { name: string; array: THREE.TypedArray; itemSize: number }[];
  index: THREE.TypedArray | null;
}

let worker: Worker | null = null;

/**
 * Has the shapes of all animals made next to the game, which takes seconds. Whoever needs one before it's done makes
 * it right away.
 */
export function makeShapes() {
  worker = new Worker(new URL('./shape-worker.ts', import.meta.url), { type: 'module' });
  worker.onmessage = ({ data }: MessageEvent<MadeShape | null>) => {
    if (!data) {
      stopMakingShapes();
      return;
    }
    const geometry = new THREE.BufferGeometry();
    for (const { name, array, itemSize } of data.attributes) {
      geometry.setAttribute(name, new THREE.BufferAttribute(array, itemSize));
    }
    if (data.index) geometry.setIndex(new THREE.BufferAttribute(data.index, 1));
    catShapes.keep(data.key, geometry);
  };
  worker.onerror = stopMakingShapes;
}

export function stopMakingShapes() {
  worker?.terminate();
  worker = null;
}

/** Whether a character can be shown without waiting for its shape, or there's nothing left to wait for. */
export const isShapeMade = ({ species, hat }: Look) => !worker || catShapes.has(species, isCovered(hat));
