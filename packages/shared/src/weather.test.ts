import { expect, test } from 'bun:test';

import { SEASONS } from './season';
import { lightningAt, SPELL, weatherAt } from './weather';

test('weather comes and goes, the same for everyone, and it suits the season', () => {
  const camp = { picked: null, seed: 12 };
  const found = SEASONS.map((season) => {
    expect(weatherAt(camp, season, 0)).toBe('clear');
    expect(weatherAt(camp, season, SPELL * 7.9)).toBe(weatherAt(camp, season, SPELL * 7));
    const spells = Array.from({ length: 2000 }, (_, i) => weatherAt(camp, season, (i + 1) * SPELL));
    return (kind: string) => spells.filter((weather) => weather === kind).length / spells.length;
  });
  for (const share of found) expect(share('clear')).toBeGreaterThan(0.35);
  expect(found.map((share) => share('snow') > 0)).toEqual([false, false, false, true, true]);
  expect(found.map((share) => share('rain') > 0)).toEqual([true, true, true, false, false]);
});

test('weather someone has picked stays', () => {
  for (const now of [0, SPELL, SPELL * 50]) expect(weatherAt({ picked: 'snow', seed: 3 }, 'summer', now)).toBe('snow');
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
