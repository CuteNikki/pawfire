import { expect, test } from 'bun:test';

import { beside, PROP_KINDS, topOf, type LandSeed, type PropKind } from '@campfire/shared';

import { groundAt } from './ground';
import { land, moveTo } from './here';

moveTo({ size: 'medium', seed: 5 });
const on = ({ x, z }: { x: number; z: number }) => groundAt(x, land.floorHeight(x, z), z);
const [dock] = land.decks;
if (!dock) throw new Error('No dock');

test('knows what there is to walk on', () => {
  expect(on({ x: 0, z: 4 })).toBe('dirt');
  expect(on(land.ways[0]?.spots[4] ?? dock)).toBe('dirt');
  expect(on(beside(dock, dock.rotation, dock.length / 2))).toBe('wood');
  expect(on(beside(dock, dock.rotation, dock.length + 4))).toBeNull();
});

test('goes from sand over wet sand into the water beside the dock', () => {
  const found = Array.from({ length: 400 }, (_, i) => on(beside(dock, dock.rotation, -2 + i * 0.05, 5)));
  const kinds = [...new Set(found)];
  expect(kinds.slice(-3)).toEqual(['sand', 'wetSand', null]);
});

/** Those that have all of it on them, the old tree and the wreck as well. */
const LANDS: LandSeed[] = [
  { size: 'medium', seed: 5 },
  { size: 'large', seed: 8 },
];

test('tells what someone stands on, for everything there is to stand on', () => {
  const seen = new Set<PropKind>();
  for (const seed of LANDS) {
    moveTo(seed);
    for (const prop of land.props) {
      const { floor } = PROP_KINDS[prop.kind];
      if (!floor || seen.has(prop.kind)) continue;
      // Not everything has a top in its middle, such as a tree with a bench around it
      const spot = Array.from({ length: 24 }, (_, i) => beside(prop, 0, i * 0.1)).find(
        ({ x, z }) => topOf(prop, x, z) !== null && !land.deckAt(x, z),
      );
      const top = spot && topOf(prop, spot.x, spot.z);
      if (!spot || !top) continue;
      seen.add(prop.kind);
      expect([prop.kind, groundAt(spot.x, top, spot.z)]).toEqual([prop.kind, floor === 'cloth' ? null : floor]);
    }
  }
  expect([...seen]).toEqual(expect.arrayContaining(['rock', 'log', 'shelter', 'oldTree', 'wreck', 'tent', 'campfire']));
  moveTo({ size: 'medium', seed: 5 });
});
