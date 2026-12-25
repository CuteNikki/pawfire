import { describe, expect, test } from 'bun:test';

import { BRIDGE, DOCK } from './deck';
import { CELL } from './field';
import { Land, SEA_REACH, WADE_DEPTH } from './land';
import { beside } from './props';
import { ROCKS } from './rock';

const LANDS = [
  ...Array.from({ length: 12 }, (_, i) => new Land({ kind: 'camp', seed: 7 + i * 1009 })),
  new Land({ kind: 'hub', seed: 4 }),
];
const each = LANDS.map((land) => [`${land.kind} ${land.seed}`, land] as const);

test('the same seed makes the same island, and another one another', () => {
  const [a, b, c] = [1, 1, 2].map((seed) => new Land({ kind: 'camp', seed }));
  expect(a?.props).toEqual(b?.props ?? []);
  expect(a?.decks).toEqual(b?.decks ?? []);
  expect(a?.terrainHeight(31.7, -12.3)).toBe(b?.terrainHeight(31.7, -12.3) ?? 0);
  expect(a?.props).not.toEqual(c?.props ?? []);
});

describe.each(each)('the island of %s', (_, land) => {
  const all = (kind: string) => land.props.filter((prop) => prop.kind === kind);

  test('has its trees and rocks, all on dry land and out of the river', () => {
    const pines = all('pine');
    expect(pines.length).toBeGreaterThan(120);
    // They stand in groups, with clearings in between
    expect(pines.every(({ x, z }) => land.woods(x, z) > 0)).toBe(true);
    expect(pines.filter(({ x, z }) => land.woods(x, z) > 0.5).length).toBeGreaterThan(pines.length * 0.75);
    expect(all('rock').length).toBeGreaterThan(15);
    expect(new Set(all('rock').map(({ shape }) => shape)).size).toBe(ROCKS.length);
    expect(all('oak').length).toBeGreaterThan(15);
    for (const { y } of land.props) expect(y).toBeGreaterThan(0);
  });

  test('has sea all around, deep enough that nobody walks off the map', () => {
    for (let i = -land.half; i <= land.half; i += 2) {
      for (const [x, z] of [
        [i, -land.half],
        [i, land.half],
        [-land.half, i],
        [land.half, i],
      ] as const) {
        expect(land.terrainHeight(x, z)).toBeLessThan(-2);
        expect(land.isDeep(x, z)).toBe(true);
      }
    }
  });

  test('has buoys all around it, evenly apart and never close to the coast', () => {
    const buoys = land.buoys(9);
    expect(buoys.length).toBeGreaterThan(40);
    buoys.forEach((buoy, i) => {
      const next = buoys[(i + 1) % buoys.length] ?? buoy;
      expect(Math.abs(Math.hypot(next.x - buoy.x, next.z - buoy.z) - 9)).toBeLessThan(0.6);
      expect(land.outAtSea(buoy.x, buoy.z)).toBeCloseTo(SEA_REACH + 0.7, 5);
      expect(land.isDeep(buoy.x, buoy.z)).toBe(true);
    });
  });

  test('has a camp on level, dry and free ground, to start on', () => {
    expect(land.isBlocked(land.spawn.x, land.spawn.z)).toBe(false);
    for (let angle = 0; angle < Math.PI * 2; angle += 0.2)
      for (const distance of [2, 5, 8]) {
        const { x, z } = beside({ x: 0, z: 0 }, angle, distance);
        expect(Math.abs(land.terrainHeight(x, z) - 1.6)).toBeLessThan(0.25);
      }
  });

  test('has free ways, the first one to a dock that meets the beach', () => {
    for (const prop of land.props) {
      if (prop.kind === 'pine' || prop.kind === 'rock') expect(land.isOnPath(prop.x, prop.z, prop.radius)).toBe(false);
    }
    expect(land.ways[0]?.to).toBe('dock');
    const [dock] = land.decks;
    if (!dock) throw new Error('No dock');
    const at = (along: number) => beside(dock, dock.rotation, along);
    const [before, end] = [at(-0.1), at(dock.length - 1)];
    expect(land.terrainHeight(before.x, before.z)).toBeGreaterThan(DOCK.top - 0.45);
    expect(land.isOnPath(before.x, before.z)).toBe(true);
    expect(land.floorHeight(end.x, end.z)).toBe(DOCK.top);
    expect(land.terrainHeight(end.x, end.z)).toBeLessThan(-1);
    expect(land.racks.length).toBe(land.decks.filter(({ kind }) => kind === 'dock').length);
  });

  test('has bridges over water, with both ends on the ground', () => {
    const bridges = land.decks.filter(({ kind }) => kind === 'bridge');
    expect(bridges.length).toBeGreaterThan(0);
    for (const bridge of bridges) {
      const at = (along: number) => beside(bridge, bridge.rotation, along);
      const middle = at(BRIDGE.length / 2);
      expect(land.terrainHeight(middle.x, middle.z)).toBeLessThan(-0.35);
      expect(land.terrainHeight(middle.x, middle.z)).toBeGreaterThan(-WADE_DEPTH);
      expect(land.isOnPath(middle.x, middle.z)).toBe(true);
      for (const along of [0, BRIDGE.length]) {
        const end = at(along);
        expect(Math.abs(land.terrainHeight(end.x, end.z) - BRIDGE.top)).toBeLessThan(0.2);
      }
    }
  });

  test('can be walked on nearly everywhere from the camp', () => {
    let [dry, home] = [0, 0];
    for (let x = -land.half; x < land.half; x += 3) {
      for (let z = -land.half; z < land.half; z += 3) {
        if (land.terrainHeight(x, z) < 0.5) continue;
        dry++;
        home += Number(land.isHome({ x, z }));
      }
    }
    expect(home / dry).toBeGreaterThan(0.85);
  });
});

test('the ground is made of the triangles that it is drawn as', () => {
  const [land] = LANDS;
  if (!land) throw new Error('No island');
  // Halfway between three corners of a square
  const [x, z] = [20 + CELL / 3, 14 + CELL / 3];
  const corners = [land.terrainHeight(20, 14), land.terrainHeight(20 + CELL, 14), land.terrainHeight(20, 14 + CELL)];
  expect(land.terrainHeight(x, z)).toBeCloseTo(
    corners.reduce((sum, height) => sum + height / 3, 0),
    5,
  );
});
