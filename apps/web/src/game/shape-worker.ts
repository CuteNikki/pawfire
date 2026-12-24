import { catShapes } from './cat-shapes';
import type { MadeShape } from './shape-maker';

// Works out the shape of every animal while the game goes on, and hands over each as soon as it's done
for (const { key, make } of catShapes.animals()) {
  const geometry = make();
  const attributes = Object.entries(geometry.attributes).map(([name, { array, itemSize }]) => ({
    name,
    array,
    itemSize,
  }));
  const index = geometry.index?.array ?? null;
  const shape: MadeShape = { key, attributes, index };
  const buffers = [...attributes.map(({ array }) => array.buffer), ...(index ? [index.buffer] : [])];
  self.postMessage(shape, { transfer: buffers as ArrayBuffer[] });
}
self.postMessage(null);
