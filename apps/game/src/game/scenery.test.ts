import { expect, test } from 'bun:test';

import { errorFor } from './scenery';

test('shapes are never off by more than a pixel', () => {
  for (const pixel of [0, 0.001, 0.005, 0.02, 0.3]) expect(errorFor(pixel)).toBeLessThanOrEqual(pixel);
});

test('there are all details close by, and fewer further away', () => {
  expect(errorFor(0)).toBe(0);
  const errors = [0.001, 0.006, 0.02, 0.1].map(errorFor);
  expect(errors).toEqual(errors.toSorted((a, b) => a - b));
  expect(new Set(errors).size).toBe(errors.length);
});
