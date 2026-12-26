import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { createRandom, LONG, PLANKS, ROUND, ROUND_POSTS, SHELTER_KINDS, type Prop } from '@campfire/shared';

import { bench } from './carpentry';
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
