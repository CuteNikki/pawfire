import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

import {
  createRandom,
  LONG,
  PLANKS,
  roofOver,
  ROUND,
  ROUND_POSTS,
  SHELTER_KINDS,
  SHELTERS,
  type Prop,
} from '@campfire/shared';

import { bench } from './carpentry';
import { makeBoat } from './round-shelters';
import { makeShelter } from './shelter';

const corners = (geometry: THREE.BufferGeometry) => {
  const position = geometry.getAttribute('position');
  return Array.from({ length: position.count }, (_, i) => new THREE.Vector3().fromBufferAttribute(position, i));
};

test('the legs of the table end below its top', () => {
  const prop: Prop = {
    kind: 'shelter',
    x: 0,
    y: 0,
    z: 0,
    radius: 3,
    rotation: 0,
    scale: 1,
    shape: SHELTER_KINDS.indexOf('long'),
  };
  const { half, depth, height } = LONG.table;
  const [frame] = makeShelter(3, prop).children;
  if (!(frame instanceof THREE.Mesh)) throw new Error('There is no frame');
  const above = corners(frame.geometry).filter(
    ({ x, y, z }) => Math.abs(x) < half && Math.abs(z) < depth && y > height + 1e-4 && y < height + 0.5,
  );
  expect(above).toEqual([]);
});

test('benches at an angle meet without running into each other', () => {
  const { bench: seat } = ROUND;
  const sides = ROUND_POSTS.length;
  const parts = bench(createRandom(1), { ...seat, from: PLANKS.floor, sides }, seat.away);
  // Everything stays on its own side of the line between two of them
  for (const { x, z } of parts.flatMap(corners)) expect(Math.abs(x)).toBeLessThan(z * Math.tan(Math.PI / sides));
});

/** How far feet may be above or below what they stand on, in metres, on nearly all of a roof. */
const CLOSE = 0.12;

/** How many edges of a shape have a triangle on one side only. */
function openEdges(geometry: THREE.BufferGeometry) {
  const bare = new THREE.BufferGeometry();
  bare.setAttribute('position', geometry.getAttribute('position'));
  bare.setIndex(geometry.index);
  const index = mergeVertices(bare, 1e-4).index!;
  const sides = new Map<string, number>();
  for (let i = 0; i < index.count; i += 3) {
    const corners = [0, 1, 2].map((k) => index.getX(i + k));
    if (new Set(corners).size < 3) continue;
    corners.forEach((from, k) => {
      const to = corners[(k + 1) % 3]!;
      const edge = [from, to].toSorted((a, b) => a - b).join();
      sides.set(edge, (sides.get(edge) ?? 0) + Math.sign(to - from));
    });
  }
  return [...sides.values()].filter(Boolean).length;
}

test('there is no hole in the boat, nor in its keel', () => {
  for (const part of makeBoat(createRandom(9)).roof) expect(openEdges(part)).toBe(0);
});

describe('people stand on the roof they see', () => {
  test.each(SHELTER_KINDS.map((kind, shape) => [kind, shape] as const))('%s', (kind, shape) => {
    const shelter = SHELTERS[kind];
    const made = makeShelter(3, { shape } as Parameters<typeof makeShelter>[1]);
    made.updateMatrixWorld(true);
    const roof = made.children[1]!;
    const ray = new THREE.Raycaster();
    const down = new THREE.Vector3(0, -1, 0);
    const off: number[] = [];
    for (let i = -12; i <= 12; i++) {
      for (let k = -12; k <= 12; k++) {
        const [x, z] = [(i / 12.5) * shelter.roof.half, (k / 12.5) * shelter.roof.depth];
        if (roofOver(shelter, x, z) === null) continue;
        ray.set(new THREE.Vector3(x, 9, z), down);
        const [hit] = ray.intersectObject(roof, false);
        if (hit) off.push(Math.abs(hit.point.y - shelter.top(x, z)));
      }
    }
    expect(off.length).toBeGreaterThan(300);
    expect(off.filter((far) => far > CLOSE).length / off.length).toBeLessThan(0.03);
  });
});
