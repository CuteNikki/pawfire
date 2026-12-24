import { expect, test } from 'bun:test';

import { DOCK, floorHeight, isBlocked, isOnPath, PROPS, SPAWN, terrainHeight, WORLD_HALF_SIZE } from './world';

test('the island has its trees and rocks, all on dry land', () => {
  expect(PROPS.filter((prop) => prop.kind === 'pine').length).toBe(130);
  expect(PROPS.filter((prop) => prop.kind === 'rock').length).toBe(26);
  for (const prop of PROPS) expect(prop.y).toBeGreaterThan(0);
});

test('the sea is all around, deep enough that nobody walks off the map', () => {
  for (let angle = 0; angle < Math.PI * 2; angle += 0.05) {
    const x = Math.cos(angle) * WORLD_HALF_SIZE;
    const z = Math.sin(angle) * WORLD_HALF_SIZE;
    expect(terrainHeight(x, z)).toBeLessThan(-2);
  }
});

test('players start on free ground', () => {
  expect(isBlocked(SPAWN.x, SPAWN.z)).toBe(false);
});

test('the path to the dock is free, and the beach meets the planks', () => {
  for (const prop of PROPS) {
    if (prop.kind === 'pine' || prop.kind === 'rock') expect(isOnPath(prop.x, prop.z, prop.radius)).toBe(false);
  }
  const beach = terrainHeight(0, DOCK.minZ - 0.1);
  expect(beach).toBeGreaterThan(DOCK.top - 0.4);
  expect(floorHeight(0, DOCK.maxZ - 1)).toBe(DOCK.top);
  expect(terrainHeight(0, DOCK.maxZ - 1)).toBeLessThan(-1);
});
