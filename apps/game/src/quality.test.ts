import { expect, test } from 'bun:test';

import { QualityKeeper, smoothFor } from './quality';
import { levelOf, LEVELS, parseSettings, QUALITIES } from './settings';

const WANTED = smoothFor('all');

/** Plays for some minutes with as many frames as there are for a level by then, in minutes. */
function play(framesAt: (level: number, minute: number) => number, { minutes = 5, start = 0, best = 0 } = {}) {
  const keeper = new QualityKeeper(start, best);
  let level = start;
  const levels = [start];
  for (let second = 0; second < minutes * 60; second++) {
    const next = keeper.add(framesAt(level, second / 60), WANTED);
    if (next !== null) levels.push((level = next));
  }
  return { level, levels };
}

test('there is less to draw with each level, and all three qualities are among them', () => {
  expect(LEVELS.map((level) => JSON.stringify(level))).toHaveLength(
    new Set(LEVELS.map((level) => JSON.stringify(level))).size,
  );
  const places = [QUALITIES.high, QUALITIES.medium, QUALITIES.low].map((one) =>
    levelOf({ ...parseSettings(null), ...one }),
  );
  expect(places).toEqual([0, 3, LEVELS.length - 1]);
  expect(levelOf(parseSettings({ shadows: 'off' }))).toBeNull();
});

test('leaves a fast computer alone', () => {
  expect(play((level) => 144 + level * 20).levels).toEqual([0]);
});

test('goes down until it runs smoothly, and stays there', () => {
  const { level, levels } = play((level) => 38 + level * 6);
  expect(level).toBe(2);
  // Trying more now and then, but less and less often
  expect(levels.length).toBeLessThan(12);
});

test('goes as low as it can on a very slow one', () => {
  expect(play((level) => 8 * 1.3 ** level).level).toBe(LEVELS.length - 1);
});

test("goes back if it isn't the quality that makes it slow, and hardly tries again", () => {
  const { level, levels } = play(() => 30, { minutes: 20 });
  expect(level).toBe(0);
  expect(levels.length).toBeLessThan(25);
});

test('goes down for a crowd, and up again once it is gone', () => {
  const crowd = (level: number, minute: number) => (minute > 1 && minute < 3 ? 34 : 70) + level * 9;
  expect(play(crowd, { minutes: 2.9 }).level).toBe(2);
  expect(play(crowd, { minutes: 8 }).level).toBe(0);
});

test('never goes above what suits the device', () => {
  expect(Math.min(...play(() => 60, { start: 6, best: 3 }).levels)).toBe(3);
});

test('a short hiccup is no reason to change anything', () => {
  const keeper = new QualityKeeper(0, 0);
  const seconds = [60, 60, 60, 60, 8, 60, 60, 60, 9, 60, 60, 60, 60];
  expect(seconds.map((frames) => keeper.add(frames, WANTED))).toEqual(seconds.map(() => null));
});

test('a limit is smooth when it is nearly reached', () => {
  expect(smoothFor('30')).toBeLessThan(29);
  expect(smoothFor('60')).toBe(WANTED);
});
