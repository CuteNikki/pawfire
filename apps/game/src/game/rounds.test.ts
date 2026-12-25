import { expect, test } from 'bun:test';

import { chanceOf, Rounds, seedOf } from './rounds';

const LENGTHS = [1, 2.5, 4, 0.5, 3];
const GAP = [2, 5] as const;

test('whoever starts to watch later sees the same', () => {
  const whole = new Rounds(LENGTHS, GAP);
  for (let time = 0; time < 500; time += 1.7) {
    const seen = whole.at(7, time);
    expect(new Rounds(LENGTHS, GAP).at(7, time)).toEqual(seen);
  }
});

test('everything stays for as long as it takes and a little longer, and never comes twice in a row', () => {
  for (const count of [2, 3, 4, 5]) {
    const lengths = LENGTHS.slice(0, count);
    const rounds = new Rounds(lengths, GAP);
    let last = rounds.at(3, 0);
    const seen = new Set<number>();
    for (let time = 0; time < 2000; time += 0.01) {
      const now = rounds.at(3, time);
      expect(now.since).toBeGreaterThanOrEqual(0);
      if (now.count !== last.count) {
        expect(now.count).toBe(last.count + 1);
        expect(now.which).not.toBe(last.which);
        const stayed = last.since - (lengths[last.which] ?? 0);
        expect(stayed).toBeGreaterThan(GAP[0] - 0.02);
        expect(stayed).toBeLessThan(GAP[1] + 0.02);
      }
      seen.add(now.which);
      last = now;
    }
    expect(seen.size).toBe(count);
  }
});

test('not everyone does the same at the same time', () => {
  const rounds = [1, 2, 3, 4].map((seed) => new Rounds(LENGTHS, GAP).at(seedOf(seed, 'someone'), 100).which);
  expect(new Set(rounds).size).toBeGreaterThan(1);
});

test('chances are spread evenly', () => {
  const chances = Array.from({ length: 2000 }, (_, i) => chanceOf('cat', i));
  expect(chances.filter((chance) => chance < 0.25).length / 2000).toBeCloseTo(0.25, 1);
  expect(chanceOf('cat', 3)).toBe(chances[3] ?? -1);
});
