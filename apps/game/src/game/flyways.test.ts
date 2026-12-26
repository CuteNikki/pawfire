import { afterAll, expect, test } from 'bun:test';

import { EVERYONES_CAMP, Extras, landOf, type LandSeed, type PropKind } from '@campfire/shared';

import { openSky, overTrees, waysAround } from './flyways';
import { land, moveTo } from './here';

const LANDS: LandSeed[] = [landOf(EVERYONES_CAMP), { size: 'small', seed: 3 }, { size: 'medium', seed: 42 }];
const WIDE = 0.45;
const AWAYS = [9, 11, 13, 15];
const roofs = () => land.props.filter(({ kind }) => kind === 'tent' || kind === 'shelter');
const trunks = () => land.props.filter(({ kind }) => kind === 'pine');
const MORE = (['small', 'medium', 'large'] as const).flatMap((size) =>
  [1, 2, 4, 5, 6, 7].map((seed): LandSeed => ({ size, seed })),
);
/** Closer than this to their middle, a ghost would be in them. */
const LEAST: Partial<Record<PropKind, number>> = {
  pine: 2.2,
  oak: 2,
  tent: 2.5,
  shelter: 2.6,
  sign: 1,
  table: 1,
  grinningTree: 2,
  lanternPole: 1.2,
};
const turns = Array.from({ length: 1440 }, (_, i) => (i / 1440) * Math.PI * 2);

afterAll(() => moveTo(landOf(EVERYONES_CAMP)));

// One for each island, as making those takes long
test.each([...LANDS, ...MORE])('ways around the camp lead around everything: $size $seed', (seed) => {
  moveTo(seed);
  const props = new Extras(land).in('halloween');
  const near = [...land.props, ...props].filter(({ kind }) => kind in LEAST);
  const through = new Set<PropKind>();
  for (const way of waysAround(AWAYS, WIDE, props)) {
    for (const turn of turns) {
      const { x, z } = way(turn);
      for (const prop of near)
        if (Math.hypot(prop.x - x, prop.z - z) < (LEAST[prop.kind] ?? 0) * prop.scale) through.add(prop.kind);
    }
  }
  expect([...through]).toEqual([]);
});

test('they have no jumps in them, not even where they start', () => {
  moveTo(LANDS[0] as LandSeed);
  for (const way of waysAround(AWAYS, WIDE, [])) {
    turns.forEach((turn, i) => {
      const [here, next] = [way(turn), way(turns[i + 1] ?? 0)];
      expect(Math.hypot(here.x - next.x, here.z - next.z)).toBeLessThan(0.35);
    });
  }
});

test('the sky is only open where no roof and no tree is, and high enough above those', () => {
  for (const seed of LANDS) {
    moveTo(seed);
    const [isOpen, lowest] = [openSky(30, 0.5, []), overTrees(30, 0.5, [])];
    for (const { x, z } of roofs().filter((roof) => Math.hypot(roof.x, roof.z) < 30)) expect(isOpen(x, z)).toBe(false);
    for (const { x, y, z, scale } of trunks().filter((tree) => Math.hypot(tree.x, tree.z) < 30)) {
      expect(isOpen(x, z)).toBe(false);
      expect(lowest(x, z)).toBeGreaterThan(y + 6 * scale);
    }
  }
});
