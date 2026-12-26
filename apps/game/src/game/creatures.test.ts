import { describe, expect, test } from 'bun:test';
import { Object3D, Vector3 } from 'three';

import { isUnderRoof } from '@campfire/shared';

import { bodyAround, JOINTS, SKULL } from './cat-shapes';
import { Creatures, type Visitor } from './creatures';
import { Figure, reachOf } from './figure';
import { land } from './here';
import { onGround } from './scatter';

const STEP = 1 / 30;
const MINUTES = 5;

type Flying = Record<'butterflies' | 'bees' | 'dragonflies' | 'birds', { animals: { at: Vector3 }[] }> & {
  fireflies: { flies: { at: Vector3 }[] };
};

/** Someone standing at a spot, or lying there on their belly. */
function someoneAt({ x, y, z }: { x: number; y: number; z: number }, lies: boolean) {
  const [hips, head] = [new Object3D(), new Object3D()];
  hips.add(head.translateY(JOINTS.head[1] - JOINTS.hips[1]));
  hips.position.set(x, y + JOINTS.hips[1], z);
  if (lies) hips.rotation.x = Math.PI / 2;
  hips.updateMatrixWorld(true);
  const body = bodyAround('cat');
  const figure = new Figure(hips, head, [
    { on: head, field: SKULL, reach: reachOf(SKULL) },
    { on: hips, field: body.hips, reach: reachOf(body.hips) },
  ]);
  const visitor: Visitor = {
    x,
    y,
    z,
    still: 5,
    head: head.localToWorld(new Vector3(0, 0.3, 0)),
    awayFrom: figure.awayFrom.bind(figure),
  };
  return visitor;
}

test('nothing small flies through a tent', () => {
  const tents = land.props.filter(({ kind }) => kind === 'tent');
  // All around them, where their ways are the most likely to cross
  const flowers = tents.flatMap(({ x, z }) =>
    Array.from({ length: 16 }, (_, i) => {
      const turn = (i / 16) * Math.PI * 2;
      return onGround(x + Math.sin(turn) * 3.2, z + Math.cos(turn) * 3.2);
    }),
  );
  const free = flowers.filter(({ x, z }) => !isUnderRoof(land, x, z, 0.5));
  expect(free.length).toBeGreaterThan(10);
  const creatures = new Creatures(free);
  const eye = new Vector3(tents[0]?.x, 1, tents[0]?.z);
  const { butterflies, bees } = creatures as unknown as Record<string, { animals: { at: Vector3 }[] }>;
  let inside = 0;
  for (let time = 0; time < MINUTES * 60; time += STEP) {
    creatures.update(STEP, [], 0, 0, eye, 1000);
    for (const { at } of [...(butterflies?.animals ?? []), ...(bees?.animals ?? [])])
      if (isUnderRoof(land, at.x, at.z)) inside++;
  }
  expect(inside).toBe(0);
});

describe('nothing flies through someone', () => {
  // In the open, with flowers under them and all around
  const middle = onGround(land.spawn.x, land.spawn.z);
  const flowers = Array.from({ length: 40 }, (_, i) =>
    onGround(middle.x + Math.sin(i * 2.4) * i * 0.07, middle.z + Math.cos(i * 2.4) * i * 0.07),
  );

  for (const [name, lies, dark] of [
    ['who stands', false, 0],
    ['who lies in the flowers', true, 0],
    ['who lies there at night', true, 1],
  ] as const)
    test(name, () => {
      const visitor = someoneAt(middle, lies);
      const creatures = new Creatures(flowers);
      const { fireflies, ...flying } = creatures as unknown as Flying;
      const kinds = [flying.butterflies, flying.bees, flying.dragonflies, flying.birds];
      const all = dark ? fireflies.flies : kinds.flatMap(({ animals }) => animals);
      const eye = new Vector3(middle.x, middle.y + 2, middle.z);
      let [inside, close] = [0, 0];
      for (let time = 0; time < MINUTES * 60; time += STEP) {
        creatures.update(STEP, [visitor], dark, 0, eye, 1000);
        for (const { at } of all) {
          const distance = visitor.awayFrom(at, 1);
          if (distance < 0) inside++;
          else if (distance < 1) close++;
        }
      }
      expect(inside).toBe(0);
      // They still come close
      expect(close).toBeGreaterThan(1000);
    });
});
