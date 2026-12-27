// bun tools/bakery/sky.ts: the shapes of the clouds and of the islands along the horizon, as Pawfire makes them, once.
// Writes raw/sky.bin, which tools/bakery/sky.gd turns into made/clouds.res, made/cloud-places.res and made/far-islands.res.
import { mkdirSync } from 'node:fs';
import type * as THREE from '../../../pawfire/apps/game/node_modules/three';
import { mergeVertices } from '../../../pawfire/apps/game/node_modules/three/examples/jsm/utils/BufferGeometryUtils.js';
import { Sky } from '../../../pawfire/apps/game/src/game/sky';

const ROOT = `${import.meta.dir}/../..`;
const parts: Uint8Array[] = [];
let size = 0;
/** Where it is in the file, and how long it is, in bytes. */
function keep(values: Float32Array | Uint32Array) {
  const at = size;
  parts.push(new Uint8Array(values.buffer, values.byteOffset, values.byteLength));
  size += values.byteLength;
  return [at, values.byteLength];
}
const floats = (geometry: THREE.BufferGeometry, name: string) => keep(Float32Array.from(geometry.getAttribute(name).array));
const corners = (geometry: THREE.BufferGeometry) => keep(Uint32Array.from(geometry.index!.array));

const sky = new Sky() as any;
const shapes = new Map<THREE.BufferGeometry, number>();
const clouds: { shape: number; matrix: number[] }[] = [];
for (const cloud of sky.clouds.root.children as THREE.Mesh[]) {
  if (!shapes.has(cloud.geometry)) shapes.set(cloud.geometry, shapes.size);
  cloud.updateMatrix();
  clouds.push({ shape: shapes.get(cloud.geometry)!, matrix: cloud.matrix.toArray() });
}
const info = {
  clouds,
  shapes: [...shapes.keys()].map((shape) => {
    const joined = mergeVertices(shape as any, 1e-3);
    return { position: floats(joined, 'position'), normal: floats(joined, 'normal'), index: corners(joined) };
  }),
  islands: { position: floats(sky.islands.geometry, 'position'), color: floats(sky.islands.geometry, 'color'), index: corners(sky.islands.geometry) },
};
const text = new TextEncoder().encode(JSON.stringify(info));
mkdirSync(`${ROOT}/raw`, { recursive: true });
await Bun.write(`${ROOT}/raw/sky.bin`, Buffer.concat([new Uint8Array(new Uint32Array([text.length]).buffer), text, ...parts]));
console.log(`${clouds.length} clouds of ${shapes.size} shapes, ${size} bytes`);
