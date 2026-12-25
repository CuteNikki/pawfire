import { expect, test } from 'bun:test';

import { Footfalls } from './footfalls';

function count(height: (time: number) => number, fps: number) {
  const feet = new Footfalls();
  for (let i = 0; i < 2 * fps; i++) feet.update(height(i / fps));
  return feet.count;
}

test('counts a step for every time someone comes down', () => {
  const steps = (time: number) => Math.abs(Math.sin((time * 5 + 0.4) * Math.PI));
  for (const fps of [30, 60, 144]) expect(count(steps, fps)).toBe(10);
});

test('counts a hop once, however long it stays on the ground', () => {
  const hops = (time: number) => Math.max(0, Math.sin((time * 4 + 0.4) * Math.PI));
  for (const fps of [30, 60, 144]) expect(count(hops, fps)).toBe(4);
});

test('counts nothing for standing still', () => {
  expect(count(() => 0, 60)).toBe(0);
  expect(count(() => 0.02, 60)).toBe(0);
});
