import * as THREE from 'three';

import type { Look } from '@campfire/shared';

import { catShapes, isCovered, stretchBy } from './cat-shapes';
import { once } from './shape-store';

/** A shape on its way from the worker, in parts that can be handed over without copying them. */
export interface MadeShape {
  key: string;
  /** Whether it's part of an animal, or anything else. */
  isAnimal: boolean;
  attributes: { name: string; array: THREE.TypedArray; itemSize: number }[];
  /** How far each corner moves when it's stretched, for what can be. */
  stretched: THREE.TypedArray | null;
  index: THREE.TypedArray | null;
}

let worker: Worker | null = null;

/**
 * Has the shapes of all animals, clothes, boots and food that was bitten into made next to the game, and those that are
 * only there in some seasons. That takes seconds. Whoever needs one before it's done makes it right away.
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
    if (data.stretched) stretchBy(geometry, data.stretched);
    if (data.isAnimal) catShapes.keep(data.key, geometry);
    else once(data.key, () => geometry);
  };
  worker.onerror = stopMakingShapes;
}

export function stopMakingShapes() {
  worker?.terminate();
  worker = null;
}

/** Whether there's still something being made. */
export const isMakingShapes = () => worker !== null;

/** Whether a character can be shown without waiting for its shape, or there's nothing left to wait for. */
export const isShapeMade = ({ species, hat }: Look) => !worker || catShapes.has(species, isCovered(hat));
