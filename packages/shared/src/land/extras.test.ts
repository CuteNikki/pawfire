import { expect, test } from 'bun:test';

import { STANDING, step } from '../play/movement';
import { natureOf, SEASONS } from '../sky/season';
import { Extras } from './extras';
import { ISLAND_SIZES, Land } from './land';

const LANDS = [1, 2, 3, 4, 5].map(
  (seed) => new Land({ size: ISLAND_SIZES[seed % ISLAND_SIZES.length] ?? 'medium', seed }),
);

test('extras stand where nothing else does, and off the paths', () => {
  for (const land of LANDS) {
    const extras = new Extras(land);
    for (const { x, z, radius } of SEASONS.flatMap((season) => extras.in(season))) {
      for (let turn = 0; turn < 6; turn++)
        expect(land.isBlocked(x + Math.cos(turn) * radius, z + Math.sin(turn) * radius)).toBe(false);
      expect(land.isOnPath(x, z, radius)).toBe(false);
    }
  }
});

test('every season but the plain ones has something in the middle and poles for the lights', () => {
  for (const land of LANDS) {
    const extras = new Extras(land);
    for (const season of SEASONS) {
      const isHoliday = natureOf(season) !== season;
      expect(extras.in(season).length).toBeGreaterThanOrEqual(isHoliday ? 6 : 0);
    }
  }
});

test('nobody walks through them, but only while they are there', () => {
  for (const land of LANDS) {
    const extras = new Extras(land);
    const snowman = extras.in('winter').find(({ kind }) => kind === 'snowman');
    if (!snowman) throw new Error('There is no snowman');
    const walk = (season: 'summer' | 'winter') => {
      // Towards the fire, which it looks at
      const [dx, dz] = [Math.sin(snowman.rotation), Math.cos(snowman.rotation)];
      const body = { ...STANDING, x: snowman.x - dx * 1.5, y: snowman.y, z: snowman.z - dz * 1.5 };
      for (let i = 0; i < 45; i++)
        step(land, body, { x: dx, z: dz, run: false, jump: false }, 1 / 60, extras.in(season));
      return (body.x - snowman.x) * dx + (body.z - snowman.z) * dz;
    };
    expect(walk('summer')).toBeGreaterThan(0.5);
    expect(walk('winter')).toBeLessThan(-snowman.radius);
  }
});
