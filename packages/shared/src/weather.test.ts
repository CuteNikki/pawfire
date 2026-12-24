import { expect, test } from 'bun:test';

import { lightningAt, SPELL, weatherAt, WEATHERS } from './weather';

test('weather comes and goes, the same for everyone, mostly clear', () => {
  const camp = { picked: null, seed: 12 };
  expect(weatherAt(camp, 0)).toBe('clear');
  const spells = Array.from({ length: 2000 }, (_, i) => weatherAt(camp, (i + 1) * SPELL));
  expect(new Set(spells)).toEqual(new Set(WEATHERS));
  expect(weatherAt(camp, SPELL * 7.9)).toBe(weatherAt(camp, SPELL * 7));
  const clear = spells.filter((weather) => weather === 'clear').length / spells.length;
  expect(clear).toBeGreaterThan(0.45);
  expect(clear).toBeLessThan(0.6);
});

test('weather someone has picked stays', () => {
  for (const now of [0, SPELL, SPELL * 50]) expect(weatherAt({ picked: 'snow', seed: 3 }, now)).toBe('snow');
});

test('lightning strikes now and then, never twice within a second', () => {
  const camp = { picked: null, seed: 5 };
  const strikes: number[] = [];
  for (let now = 0; now < 600_000; now += 50) {
    const lightning = lightningAt(camp, now);
    if (!lightning) continue;
    const at = Math.round(now - lightning.ago);
    if (at !== strikes.at(-1)) strikes.push(at);
  }
  expect(strikes.length).toBeGreaterThan(25);
  expect(strikes.length).toBeLessThan(60);
  strikes.slice(1).forEach((at, i) => expect(at - (strikes[i] ?? 0)).toBeGreaterThan(1000));
});
