import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { LONG, SHELTER_KINDS, type Prop } from '@campfire/shared';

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
