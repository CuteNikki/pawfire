import { describe, expect, test } from 'bun:test';

import { PARTS, refreshOf, summarize, type Frame, type Part } from './frames';

const frame = (gap: number, spent: Partial<Record<Part, number>> = {}, at = 0): Frame => ({
  at,
  gap,
  work: Object.values(spent).reduce((total, time) => total + time, 0),
  page: 0,
  spent: PARTS.map((part) => spent[part] ?? 0),
  shaders: 0,
  pictures: 0,
});
const REFRESH = 1000 / 60;

describe('How a while went', () => {
  test('counts frames, and how long the slowest hundredth takes', () => {
    const frames = [...Array.from({ length: 99 }, () => frame(10)), frame(100)];
    const { fps, low, slowest } = summarize(frames, 10);
    expect(fps).toBeCloseTo(1000 / 10.9);
    expect(low).toBeCloseTo(10);
    expect(slowest).toBe(100);
  });

  test('tells an even 30 from 60 with gaps', () => {
    expect(
      summarize(
        [33.3, 33.4, 33.3].map((gap) => frame(gap)),
        REFRESH,
      ).stays,
    ).toEqual([[2, 1]]);
    expect(
      summarize(
        [16.7, 16.6, 33.4, 50].map((gap) => frame(gap)),
        REFRESH,
      ).stays,
    ).toEqual([
      [1, 0.5],
      [2, 0.25],
      [3, 0.25],
    ]);
  });

  test('says what caused the worst ones, in the order they came in', () => {
    const usual = Array.from({ length: 50 }, () => frame(16));
    const frames = [...usual, frame(200, { decorations: 150, drawing: 20, sky: 1, names: 2 }, 5), frame(90, {}, 9)];
    const { hitches, hitchCount } = summarize(frames, REFRESH);
    expect(hitchCount).toBe(2);
    expect(hitches.map(({ gap }) => gap)).toEqual([200, 90]);
    expect(hitches[0]?.most).toEqual([
      ['decorations', 150],
      ['drawing', 20],
      ['names', 2],
    ]);
  });

  test('has nothing to say about nothing', () => {
    expect(summarize([], REFRESH)).toMatchObject({ frames: 0, fps: 0, low: 0, slowest: 0, stays: [], hitchCount: 0 });
  });
});

test('Finds out how fast a screen is, also with a coarse clock and something in between', () => {
  expect(refreshOf([16, 17, 17, 16, 17, 17, 80])).toBeCloseTo(16.67, 1);
  expect(refreshOf([8.3, 8.4, 8.3, 16.7, 8.3])).toBeCloseTo(8.33, 1);
});
