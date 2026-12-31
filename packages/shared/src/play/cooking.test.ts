import { expect, test } from 'bun:test';

import { doneness, isEdible, stageOf, type Snack } from './cooking';

const marshmallow: Snack = { food: 'marshmallow', since: 1000, taken: null };

test('food goes from raw to burning over the fire, and stays as it is once it is taken off', () => {
  const stages = [0, 5, 9, 13, 20].map((seconds) => stageOf(marshmallow, 1000 + seconds * 1000));
  expect(stages).toEqual(['raw', 'warm', 'golden', 'dark', 'burning']);
  const taken = { ...marshmallow, taken: 10_000 };
  expect(doneness(taken, 10_000)).toBe(1);
  expect(stageOf(taken, 99_000)).toBe('golden');
  // The clock of someone else may be a little behind
  expect(doneness(marshmallow, 500)).toBe(0);
});

test('fish can be cooked, but nobody eats boots or sharks', () => {
  expect(isEdible({ kind: 'perch', size: 20, style: 0 })).toBe(true);
  expect(isEdible({ kind: 'boot', size: 28, style: 0 })).toBe(false);
  expect(isEdible({ kind: 'blahaj', size: 100, style: 0 })).toBe(false);
});
