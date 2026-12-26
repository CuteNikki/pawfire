import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { errorFor, finenessAt, startDetail } from './detail';

test('shapes are never off by more than a pixel', () => {
  for (const pixel of [0, 0.001, 0.005, 0.02, 0.3]) expect(errorFor(pixel)).toBeLessThanOrEqual(pixel);
});

test('there are all details close by, and fewer further away', () => {
  expect(errorFor(0)).toBe(0);
  const errors = [0.001, 0.006, 0.02, 0.1].map(errorFor);
  expect(errors).toEqual(errors.toSorted((a, b) => a - b));
  expect(new Set(errors).size).toBe(errors.length);
});

test('pictures on characters are as fine as the screen can show, and no finer', () => {
  const camera = new THREE.PerspectiveCamera(50);
  // A phone draws with more pixels than its pages are measured in
  startDetail(camera, 714, 1071);
  expect([0, 0.8, 2.5, 6, 30].map(finenessAt)).toEqual([1, 1, 0.5, 0.25, 0.25]);
  startDetail(camera, 2160);
  expect([0.8, 2.5, 6, 30].map(finenessAt)).toEqual([1, 1, 0.5, 0.25]);
});
