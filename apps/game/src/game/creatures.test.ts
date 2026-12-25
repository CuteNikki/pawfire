import { expect, test } from 'bun:test';
import { Vector3 } from 'three';

import { isUnderTent } from '@campfire/shared';

import { Creatures } from './creatures';
import { land } from './here';
import { onGround } from './scatter';

const STEP = 1 / 30;
const MINUTES = 5;

test('nothing small flies through a tent', () => {
  const tents = land.props.filter(({ kind }) => kind === 'tent');
  // All around them, where their ways are the most likely to cross
  const flowers = tents.flatMap(({ x, z }) =>
    Array.from({ length: 16 }, (_, i) => {
      const turn = (i / 16) * Math.PI * 2;
      return onGround(x + Math.sin(turn) * 3.2, z + Math.cos(turn) * 3.2);
    }),
  );
  const free = flowers.filter(({ x, z }) => !isUnderTent(land, x, z, 0.5));
  expect(free.length).toBeGreaterThan(10);
  const creatures = new Creatures(free);
  const eye = new Vector3(tents[0]?.x, 1, tents[0]?.z);
  const { butterflies, bees } = creatures as unknown as Record<string, { animals: { at: Vector3 }[] }>;
  let inside = 0;
  for (let time = 0; time < MINUTES * 60; time += STEP) {
    creatures.update(STEP, [], 0, 0, eye, 1000);
    for (const { at } of [...(butterflies?.animals ?? []), ...(bees?.animals ?? [])])
      if (isUnderTent(land, at.x, at.z)) inside++;
  }
  expect(inside).toBe(0);
});
