import { expect, test } from 'bun:test';

import { beside, topOf } from '@campfire/shared';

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

test('tells what someone stands on from what is around it', () => {
  const [rock, log] = (['rock', 'log'] as const).map((kind) => land.props.find((prop) => prop.kind === kind));
  if (!rock || !log) throw new Error('Nothing to stand on');
  expect(groundAt(rock.x, topOf(rock, rock.x, rock.z) ?? 0, rock.z)).toBe('stone');
  expect(groundAt(log.x, topOf(log, log.x, log.z) ?? 0, log.z)).toBe('wood');
});
