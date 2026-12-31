import { expect, test } from 'bun:test';

import { natureOf, SEASONS } from './season';
import { lightningAt, setSpells, SPELL, weatherAt, type CampWeather } from './weather';

const weather: CampWeather = { picked: null, seed: 12, length: SPELL, spell: 0, since: 0, auroras: 'rare' };

test('weather comes and goes, the same for everyone, and it suits the season', () => {
  const isWinter = SEASONS.map((season) => natureOf(season) === 'winter');
  const found = SEASONS.map((season) => {
    expect(weatherAt(weather, season, 0)).toBe('clear');
    expect(weatherAt(weather, season, SPELL * 7.9)).toBe(weatherAt(weather, season, SPELL * 7));
    const spells = Array.from({ length: 2000 }, (_, i) => weatherAt(weather, season, (i + 1) * SPELL));
    return (kind: string) => spells.filter((weather) => weather === kind).length / spells.length;
  });
  for (const share of found) expect(share('clear')).toBeGreaterThan(0.35);
  expect(found.map((share) => share('snow') > 0)).toEqual(isWinter);
  // Much rarer than snow that just falls
  expect(found.map((share) => share('blizzard') > 0)).toEqual(isWinter.map((is, i) => is && SEASONS[i] !== 'newyear'));
  for (const share of found.filter((_, i) => isWinter[i])) expect(share('blizzard')).toBeLessThan(share('snow') / 2);
  expect(found.map((share) => share('rain') > 0)).toEqual(isWinter.map((is) => !is));
});

test('nothing hides the fireworks at New Year, unless someone picks it', () => {
  const spells = Array.from({ length: 2000 }, (_, i) => weatherAt(weather, 'newyear', (i + 1) * SPELL));
  expect([...new Set(spells)].sort()).toEqual(['clear', 'cloudy', 'snow']);
  expect(weatherAt({ ...weather, picked: 'fog' }, 'newyear', SPELL)).toBe('fog');
});

test('weather someone has picked stays', () => {
  for (const now of [0, SPELL, SPELL * 50])
    expect(weatherAt({ ...weather, picked: 'snow' }, 'summer', now)).toBe('snow');
});

test('it stays what it is while its spells get longer or shorter, and then goes on', () => {
  for (let i = 0; i < 40; i++) {
    const now = SPELL * (i + 0.5);
    const quick = setSpells(weather, SPELL / 10, now);
    expect(weatherAt(quick, 'fall', now)).toBe(weatherAt(weather, 'fall', now));
    expect(weatherAt(quick, 'fall', now + SPELL / 10)).toBe(weatherAt(weather, 'fall', now + SPELL));
  }
});

test('lightning strikes now and then, never twice within a second', () => {
  const strikes: number[] = [];
  for (let now = 0; now < 600_000; now += 50) {
    const lightning = lightningAt(weather, now);
    if (!lightning) continue;
    const at = Math.round(now - lightning.ago);
    if (at !== strikes.at(-1)) strikes.push(at);
  }
  expect(strikes.length).toBeGreaterThan(50);
  expect(strikes.length).toBeLessThan(75);
  strikes.slice(1).forEach((at, i) => expect(at - (strikes[i] ?? 0)).toBeGreaterThan(1000));
});
