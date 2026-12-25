import { expect, test } from 'bun:test';

import { QualityFinder } from './quality';
import type { Quality } from './settings';

/** Plays for a minute on a computer that draws this many frames with each quality. */
function play(frames: Record<Quality, number>, start: Quality = 'high') {
  const finder = new QualityFinder(start);
  let quality = start;
  const tried: Quality[] = [];
  for (let second = 0; second < 60; second++) {
    const next = finder.add(frames[quality]);
    if (next) tried.push((quality = next));
  }
  return { quality, tried, isDone: finder.isDone };
}

test('leaves a fast computer alone', () => {
  expect(play({ low: 300, medium: 200, high: 144 })).toEqual({ quality: 'high', tried: [], isDone: true });
});

test('goes down until it runs smoothly', () => {
  expect(play({ low: 60, medium: 48, high: 25 })).toEqual({ quality: 'medium', tried: ['medium'], isDone: true });
  expect(play({ low: 45, medium: 25, high: 15 }).quality).toBe('low');
});

test('goes as low as it can on a very slow one', () => {
  expect(play({ low: 24, medium: 15, high: 8 })).toMatchObject({ quality: 'low', isDone: true });
});

test("goes back if it wasn't the quality that made it slow", () => {
  expect(play({ low: 30, medium: 30, high: 30 })).toEqual({ quality: 'high', tried: ['medium', 'high'], isDone: true });
});

test('a short hiccup is no reason to change anything', () => {
  const finder = new QualityFinder('high');
  expect([60, 60, 60, 60, 8, 60, 60, 60, 9, 60, 60, 60, 60].map((frames) => finder.add(frames))).not.toContain(
    'medium',
  );
});
