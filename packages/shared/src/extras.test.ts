import { expect, test } from 'bun:test';

import { extrasIn } from './extras';
import { STANDING, step } from './movement';
import { SEASONS } from './season';
import { isBlocked, isOnPath } from './world';

test('extras stand where nothing else does, and off the path', () => {
  for (const { x, z, radius } of SEASONS.flatMap(extrasIn)) {
    for (let turn = 0; turn < 6; turn++)
      expect(isBlocked(x + Math.cos(turn) * radius, z + Math.sin(turn) * radius)).toBe(false);
    expect(isOnPath(x, z, radius)).toBe(false);
  }
});

test('nobody walks through them, but only while they are there', () => {
  const [snowman] = extrasIn('winter');
  if (!snowman) throw new Error('No snowman');
  const walk = (season: 'summer' | 'winter') => {
    const body = { ...STANDING, x: snowman.x - 2, y: snowman.y, z: snowman.z };
    for (let i = 0; i < 60; i++) step(body, { x: 1, z: 0, run: false, jump: false }, 1 / 60, extrasIn(season));
    return body.x;
  };
  expect(walk('summer')).toBeGreaterThan(snowman.x + 1);
  expect(walk('winter')).toBeLessThan(snowman.x - snowman.radius);
});
