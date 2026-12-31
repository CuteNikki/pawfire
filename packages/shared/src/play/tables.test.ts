import { expect, test } from 'bun:test';

import { EVERYONES_CAMP, landOf } from '../camps/camps';
import { GAMES } from '../games';
import { Extras } from '../land/extras';
import { Land } from '../land/land';
import { beside } from '../land/props';
import { surfaceAt } from '../land/surfaces';
import { createRandom } from '../math/random';
import { SEASONS } from '../sky/season';
import { STANDING, step, type Body } from './movement';
import { landingOf } from './snowballs';
import { seatAt, SEATS, TABLE, TABLE_ROOM, TABLES, tablesOn } from './tables';

const FRAME = 1 / 60;
const land = new Land(landOf(EVERYONES_CAMP));
const tables = tablesOn(land.props);

test('everyone has one for each game, and other islands have none', () => {
  expect(tables.map(({ shape }) => GAMES[shape]!).toSorted()).toEqual([...GAMES].toSorted());
  expect(tables.length).toBe(TABLES.length);
  expect(tablesOn(new Land({ size: 'small', seed: 153 }).props)).toEqual([]);
});

test('they stand on even ground by the fire, with room to walk around them', () => {
  const extras = new Extras(land);
  const others = [...land.props, ...SEASONS.flatMap((season) => extras.in(season))].filter(
    ({ kind }) => kind !== 'table',
  );
  for (const table of tables) {
    expect(Math.hypot(table.x, table.z)).toBeLessThan(land.clearing);
    expect(land.isOnPath(table.x, table.z, TABLE_ROOM)).toBe(false);
    expect(Math.hypot(table.x - land.spawn.x, table.z - land.spawn.z)).toBeGreaterThan(4);
    for (const other of others) {
      const gap = Math.hypot(other.x - table.x, other.z - table.z) - Math.min(2.4, other.radius);
      expect(gap).toBeGreaterThan(TABLE_ROOM);
    }
    for (const along of [-TABLE.bench.to, 0, TABLE.bench.to]) {
      for (const across of [-TABLE.half, TABLE.half]) {
        const { x, z } = beside(table, table.rotation, along, across);
        expect(Math.abs(land.terrainHeight(x, z) - table.y)).toBeLessThan(0.07);
      }
    }
  }
});

test('those who sit there look at each other', () => {
  for (const table of tables) {
    const [a, b] = [seatAt(table, 0), seatAt(table, 1)];
    expect(Math.hypot(a.x - b.x, a.z - b.z)).toBeCloseTo(TABLE.bench.from + TABLE.bench.to);
    for (const [one, other] of [
      [a, b],
      [b, a],
    ] as const) {
      expect(Math.sin(one.yaw - Math.atan2(other.x - one.x, other.z - one.z))).toBeCloseTo(0);
      expect(Math.cos(one.yaw - Math.atan2(other.x - one.x, other.z - one.z))).toBeCloseTo(1);
    }
    expect(SEATS.length).toBe(2);
  }
});

test('nobody gets onto one or into it, and nobody trembles next to it', () => {
  const random = createRandom(9);
  for (const table of tables) {
    for (let i = 0; i < 40; i++) {
      const body: Body = { ...beside(table, random() * 7, 2.4), y: 0, ...STANDING };
      body.y = land.floorHeight(body.x, body.z);
      const [dx, dz] = [table.x - body.x, table.z - body.z];
      const away = Math.hypot(dx, dz);
      const input = { x: dx / away, z: dz / away, run: i % 3 === 0, jump: i % 2 === 0 };
      for (let k = 0; k < 90; k++) step(land, body, input, FRAME);
      expect(surfaceAt(land, body.x, body.z, body.y, 0.2).prop).toBe(null);
      expect(Math.hypot(body.x - table.x, body.z - table.z)).toBeGreaterThan(TABLE.half);
      const from = { x: body.x, z: body.z };
      let walked = 0;
      for (let k = 0; k < 30; k++) {
        const { x, z } = body;
        step(land, body, { ...input, jump: false }, FRAME);
        walked += Math.hypot(body.x - x, body.z - z);
      }
      expect(walked).toBeLessThan(Math.hypot(body.x - from.x, body.z - from.z) * 2 + 0.05);
    }
  }
});

test('snowballs break on the board', () => {
  for (const table of tables) {
    const thrown = { from: { x: table.x, y: table.y + 2, z: table.z }, velocity: { x: 0, y: 0, z: 0 } };
    const landing = landingOf(land, thrown);
    expect(landing.hit).toBe('solid');
    expect(landing.at.y - table.y).toBeCloseTo(TABLE.height, 0);
    expect(landing.at.y - table.y).toBeGreaterThan(TABLE.height - 0.2);
  }
});
