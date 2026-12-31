import { describe, expect, test } from 'bun:test';

import { EVERYONES_CAMP, landOf } from '../camps/camps';
import { Land } from '../land/land';
import type { PropKind } from '../land/props';
import { topOf } from '../land/surfaces';
import { aimAt, canThrow, flightAt, hasSnow, landingOf, mayHit, SNOWBALL, type Place } from './snowballs';

const land = new Land(landOf(EVERYONES_CAMP));
const at = (x: number, z: number, up = 0): Place => ({ x, y: land.terrainHeight(x, z) + up, z });
/** Spots all over the island, on dry ground. */
const spots = Array.from({ length: 400 }, (_, i) => at(((i % 20) - 10) * 4, (Math.floor(i / 20) - 10) * 4)).filter(
  ({ y }) => y > 0.4,
);

/** Throws at a spot from a few metres away, from whichever side has nothing in the way. */
function throwAt(to: Place, far: number) {
  const ways = Array.from({ length: 24 }, (_, i) => (i / 24) * Math.PI * 2);
  return ways.map((way) => {
    const from = at(to.x + Math.sin(way) * far, to.z + Math.cos(way) * far, SNOWBALL.high);
    const velocity = aimAt(from, to);
    if (!velocity) throw new Error('Too far');
    return { from, velocity };
  });
}

describe('snow', () => {
  test('is there in winter and at Christmas', () => {
    expect(spots.length).toBeGreaterThan(50);
    const dry = spots.filter((spot) => land.inSpring(spot) === 0);
    for (const spot of dry) {
      expect(hasSnow(land, 'winter', spot)).toBe(true);
      expect(hasSnow(land, 'christmas', spot)).toBe(true);
      for (const season of ['spring', 'summer', 'fall'] as const) expect(hasSnow(land, season, spot)).toBe(false);
    }
  });

  test('is out of reach for whoever stands on something or in the sea', () => {
    const [spot] = spots;
    if (!spot) throw new Error('No spot');
    expect(hasSnow(land, 'winter', { ...spot, y: spot.y + 1 })).toBe(false);
    expect(hasSnow(land, 'winter', { x: 400, y: land.terrainHeight(400, 0), z: 0 })).toBe(false);
  });
});

describe('throwing', () => {
  test('gets to where it is aimed at, whatever the height', () => {
    const from = { x: 0, y: 1, z: 0 };
    for (const to of [
      { x: 0, y: 0.5, z: 3 },
      { x: 6, y: 2.5, z: -5 },
      { x: -10, y: 0, z: 4 },
    ]) {
      const velocity = aimAt(from, to);
      if (!velocity) throw new Error('Too far');
      expect(Math.hypot(velocity.x, velocity.y, velocity.z)).toBeCloseTo(SNOWBALL.speed);
      const time = Math.hypot(to.x, to.z) / Math.hypot(velocity.x, velocity.z);
      const end = flightAt({ from, velocity }, time);
      for (const axis of ['x', 'y', 'z'] as const) expect(end[axis]).toBeCloseTo(to[axis]);
    }
  });

  test('has an end to how far it goes', () => {
    expect(aimAt({ x: 0, y: 1, z: 0 }, { x: 26, y: 0, z: 0 })).not.toBeNull();
    expect(aimAt({ x: 0, y: 1, z: 0 }, { x: 29, y: 0, z: 0 })).toBeNull();
  });

  test('only works from close to where someone is, and not faster than anyone can', () => {
    const feet = { x: 5, y: 1, z: 5 };
    const from = { x: 5.2, y: 1 + SNOWBALL.high, z: 5.2 };
    const velocity = { x: 0, y: 0, z: SNOWBALL.speed };
    expect(canThrow({ from, velocity }, feet)).toBe(true);
    expect(canThrow({ from: { ...from, x: 9 }, velocity }, feet)).toBe(false);
    expect(canThrow({ from, velocity: { ...velocity, y: 9 } }, feet)).toBe(false);
  });
});

describe('landing', () => {
  test('is on the ground where nothing else is, and always over at some point', () => {
    for (const from of spots) {
      const end = landingOf(land, { from: { ...from, y: from.y + 1 }, velocity: { x: 6, y: 5, z: -6 } });
      expect(end.time).toBeLessThan(3);
      expect(end.at.y).toBeGreaterThanOrEqual(Math.min(land.terrainHeight(end.at.x, end.at.z), 0) - 0.2);
    }
  });

  test('is in the sea out there', () => {
    const velocity = { x: 3, y: 3, z: 0 };
    expect(landingOf(land, { from: { x: 400, y: 1, z: 0 }, velocity }).hit).toBe('water');
  });

  const firsts = (kind: PropKind, count: number) => land.props.filter((prop) => prop.kind === kind).slice(0, count);

  test('is in front of trunks and logs, not behind them', () => {
    for (const kind of ['birch', 'oak', 'log', 'rock'] as const) {
      const props = firsts(kind, 12);
      expect(props.length).toBeGreaterThan(0);
      const stopped = props.filter((prop) => {
        const top = topOf(prop, prop.x, prop.z);
        const middle = {
          x: prop.x,
          y: kind === 'log' || kind === 'rock' ? (top ?? prop.y) - 0.08 : prop.y + 1,
          z: prop.z,
        };
        return throwAt(middle, 5).some((thrown) => {
          const { time, hit } = landingOf(land, thrown);
          const { x, y, z } = flightAt(thrown, time);
          const over = topOf(prop, x, z);
          const isIn = over === null ? Math.hypot(x - prop.x, z - prop.z) < prop.radius : y < over;
          return hit === 'solid' && isIn;
        });
      });
      expect([kind, stopped.length]).toEqual([kind, props.length]);
    }
  });

  test('is in the branches of a pine', () => {
    for (const pine of firsts('pine', 12)) {
      const middle = { x: pine.x, y: pine.y + 2.2 * pine.scale, z: pine.z };
      expect(throwAt(middle, 5).some((thrown) => landingOf(land, thrown).hit === 'branches')).toBe(true);
    }
  });

  test('is on top of a roof, not under it', () => {
    const [shelter] = firsts('shelter', 1);
    if (!shelter) throw new Error('No shelter');
    const top = topOf(shelter, shelter.x, shelter.z);
    if (top === null) throw new Error('No roof');
    const down = { from: { x: shelter.x, y: top + 1, z: shelter.z }, velocity: { x: 0, y: -2, z: 0 } };
    expect(Math.abs(landingOf(land, down).at.y - top)).toBeLessThan(0.2);
  });

  test('is at things that only are there for a while, too', () => {
    const [spot] = spots.filter(({ x, z }) => land.near(x, z).length === 0);
    if (!spot) throw new Error('No free spot');
    const snowman = { kind: 'snowman', ...spot, rotation: 0, radius: 0.5, scale: 1, shape: 0 } as const;
    const from = { ...spot, x: spot.x - 1.4, y: spot.y + 0.8 };
    const thrown = { from, velocity: { x: SNOWBALL.speed, y: 0, z: 0 } };
    expect(landingOf(land, thrown, [snowman]).time).toBeLessThan(0.1);
    expect(landingOf(land, thrown).time).toBeGreaterThan(0.15);
  });
});

test('whoever is close to where it flies may have been hit, but not before it gets there', () => {
  const thrown = { from: { x: 0, y: 1, z: 0 }, velocity: { x: 0, y: 2, z: 12 } };
  const there = { x: 0.3, y: 0, z: 9 };
  expect(mayHit(thrown, 1, there)).toBe(true);
  expect(mayHit(thrown, 0.2, there)).toBe(false);
  expect(mayHit(thrown, 1, { ...there, x: 6 })).toBe(false);
});
