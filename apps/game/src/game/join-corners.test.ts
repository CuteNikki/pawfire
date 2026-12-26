import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { joinCorners } from './join-corners';

/** Where every corner of every triangle is, with its normal. */
const cornersOf = (shape: THREE.BufferGeometry) => {
  const flat = shape.index ? shape.toNonIndexed() : shape;
  return ['position', 'normal'].map((name) =>
    Array.from(flat.getAttribute(name).array, (value) => Math.round(value * 1e4) + 0),
  );
};

test('the triangles stay where they are, with fewer corners between them', () => {
  const ball = new THREE.SphereGeometry(1, 16, 12).toNonIndexed();
  const joined = joinCorners(ball);
  if (!joined) throw new Error('Nothing was joined');
  expect(cornersOf(joined)).toEqual(cornersOf(ball));
  expect(joined.getAttribute('position').count).toBeLessThan(ball.getAttribute('position').count / 4);
});

test('hard edges stay hard', () => {
  // Three faces meet in each corner of a box, each with a normal of its own
  expect(joinCorners(new THREE.BoxGeometry().toNonIndexed())?.getAttribute('position').count).toBe(24);
});

test('what belongs to the copies of a shape is left alone', () => {
  const ball = new THREE.SphereGeometry(1, 8, 6).toNonIndexed();
  const beats = new THREE.InstancedBufferAttribute(new Float32Array([1, 2, 3]), 1);
  expect(joinCorners(ball.setAttribute('beat', beats))?.getAttribute('beat')).toBe(beats);
});

test('a shape that shares its corners needs nothing', () => {
  expect(joinCorners(new THREE.SphereGeometry(1, 8, 6))).toBeNull();
});
