import { describe, expect, test } from 'bun:test';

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

describe('a worker that fails', () => {
  const seeds: LandSeed[] = [
    { size: 'small', seed: 7 },
    { size: 'small', seed: 8 },
  ];
  /** The first one does that with what it's asked for, and those after it are fine. */
  const makerWith = (does: string, patience = 20_000) => {
    let opened = 0;
    const maker = new IslandMaker(() => {
      const bad = URL.createObjectURL(new Blob([`self.onmessage = () => { ${does} };`]));
      return new Worker(opened++ ? new URL('./island-worker.ts', import.meta.url).href : bad);
    }, patience);
    return { maker, opened: () => opened };
  };

  test.each([
    ['ends by itself', 'process.exit(0)'],
    ['throws', 'throw new Error("nothing works")'],
    ['answers nonsense', 'self.postMessage("an island")'],
    ['answers with nothing', 'self.postMessage(null)'],
    ['answers with too little', 'self.postMessage([new Float32Array(3)])'],
  ])(
    'one that %s keeps nobody waiting, and there is a new one after it',
    async (_, does) => {
      const { maker, opened } = makerWith(does);
      expect(await Promise.all(seeds.map((seed) => maker.make(seed)))).toEqual([null, null]);
      expect((await maker.make(seeds[0]!))?.props).toEqual(new Land(seeds[0]!).props);
      expect(opened()).toBe(2);
    },
    30_000,
  );

  test('one that hangs does so neither', async () => {
    const { maker, opened } = makerWith('for (;;);', 3000);
    expect(await Promise.all(seeds.map((seed) => maker.make(seed)))).toEqual([null, null]);
    expect(await maker.make(seeds[0]!)).not.toBeNull();
    expect(opened()).toBe(2);
  }, 30_000);
});
