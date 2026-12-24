import { expect, test } from 'bun:test';

import { DOCK, floorHeight, PROPS, terrainHeight, topOf } from '@campfire/shared';

import { groundAt } from './ground';

const on = (x: number, z: number) => groundAt(x, floorHeight(x, z), z);

test('knows what there is to walk on', () => {
  expect(on(0, 4)).toBe('dirt');
  expect(on(20, 0)).toBe('grass');
  expect(on(0, 50)).toBe('wood');
  expect(on(0, DOCK.maxZ + 6)).toBeNull();
});

test('goes from grass over sand and wet sand into the water', () => {
  const found = Array.from({ length: 600 }, (_, i) => on(-20 - i * 0.05, 0));
  expect([...new Set(found)].filter((ground) => ground !== 'dirt')).toEqual(['grass', 'sand', 'wetSand', null]);
});

test('tells what someone stands on from what is around it', () => {
  const rock = PROPS.find(({ kind }) => kind === 'rock');
  if (!rock) throw new Error('No rocks');
  expect(groundAt(rock.x, topOf(rock, rock.x, rock.z) ?? 0, rock.z)).toBe('stone');
  expect(groundAt(3.1, terrainHeight(3.1, 0.4) + 0.52, 0.4)).toBe('wood');
});
