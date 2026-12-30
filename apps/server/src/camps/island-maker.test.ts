import { expect, test } from 'bun:test';

import { Land, type LandSeed } from '@campfire/shared';

import { IslandMaker } from './island-maker';

test('an island from the worker is the same as any other, and the server goes on while it is made', async () => {
  const maker = new IslandMaker();
  const seeds: LandSeed[] = [
    { size: 'small', seed: 5 },
    { size: 'large', seed: 77 },
  ];
  let times = 0;
  const others = setInterval(() => times++, 1);
  const made = await Promise.all(seeds.map((seed) => maker.make(seed)));
  clearInterval(others);
  expect(times).toBeGreaterThan(20);
  for (const [i, seed] of seeds.entries()) {
    const [land, usual] = [made[i], new Land(seed)];
    expect(land?.props).toEqual(usual.props);
    expect(land?.ways).toEqual(usual.ways);
    for (let x = -120; x <= 120; x += 7.3)
      for (let z = -120; z <= 120; z += 7.3) {
        expect(land?.terrainHeight(x, z)).toBe(usual.terrainHeight(x, z));
        expect(land?.isBlocked(x, z)).toBe(usual.isBlocked(x, z));
        expect(land?.isHome({ x, z })).toBe(usual.isHome({ x, z }));
      }
  }
}, 30_000);

test('those who want the same island at once wait for the same one', () => {
  const maker = new IslandMaker();
  const seed: LandSeed = { size: 'small', seed: 6 };
  expect(maker.make({ ...seed })).toBe(maker.make(seed));
});
