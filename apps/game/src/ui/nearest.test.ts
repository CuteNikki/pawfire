import { expect, test } from 'bun:test';

import { nearest, type Box } from './nearest';

const box = (left: number, top: number, width = 40, height = 20): Box => ({
  left,
  top,
  right: left + width,
  bottom: top + height,
});

/** Three in a row, two below, and a wide one under those. */
const boxes = [box(0, 0), box(50, 0), box(100, 0), box(0, 40), box(50, 40), box(0, 90, 140)];
const from = (i: number) => boxes[i] as Box;

test('goes to the next one in a row, and stops at its end', () => {
  expect(nearest(from(0), boxes, 'right')).toBe(1);
  expect(nearest(from(2), boxes, 'left')).toBe(1);
  expect(nearest(from(2), boxes, 'right')).toBe(-1);
});

test('goes straight up and down', () => {
  expect(nearest(from(1), boxes, 'down')).toBe(4);
  expect(nearest(from(3), boxes, 'up')).toBe(0);
  expect(nearest(from(0), boxes, 'up')).toBe(-1);
});

test('finds something wide from anywhere above it', () => {
  expect(nearest(from(4), boxes, 'down')).toBe(5);
});

test('goes on in a shorter row where it ends', () => {
  expect(nearest(from(2), boxes, 'down')).toBe(4);
});
