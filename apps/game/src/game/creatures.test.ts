import { describe, expect, test } from 'bun:test';
import { Object3D, Vector3 } from 'three';

import { isUnderRoof } from '@campfire/shared';

import { bodyAround, JOINTS, SKULL } from './cat-shapes';
import { Creatures, type Visitor } from './creatures';
import { Figure, reachOf } from './figure';
import { land } from './here';
import { onGround } from './scatter';
import { sharedTime } from './shared-time';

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
    id: 'someone',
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
    sharedTime.exact = time;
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
        sharedTime.exact = time;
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

describe('everyone sees the same animals', () => {
  const middle = onGround(land.spawn.x, land.spawn.z);
  const flowers = Array.from({ length: 400 }, (_, i) =>
    onGround(middle.x + Math.sin(i * 2.4) * i * 0.05, middle.z + Math.cos(i * 2.4) * i * 0.05),
  );
  type Kinds = Record<string, { animals: { at: Vector3; resting: boolean }[] }>;
  const KINDS = ['butterflies', 'bees', 'ladybugs', 'dragonflies', 'birds', 'gulls'] as const;
  const eye = new Vector3(middle.x, middle.y + 2, middle.z);

  /** Two screens, one of which is there from the start, and the other one from `later` on. How far apart are the animals? */
  function watch(later: number, until: number, from: number, visitors: (time: number) => Visitor[] = () => []) {
    const first = new Creatures(flowers);
    let second: Creatures | null = null;
    const most: Record<string, number> = {};
    for (let time = 0; time < until; time += STEP) {
      sharedTime.exact = 1000 + time;
      const there = visitors(time);
      first.update(STEP, there, 0, 0, eye, 1000);
      if (time < later) continue;
      second ??= new Creatures(flowers);
      second.update(STEP, there, 0, 0, eye, 1000);
      if (time < later + from) continue;
      for (const kind of KINDS) {
        const [one, other] = [first, second].map((all) => (all as unknown as Kinds)[kind]?.animals ?? []);
        one?.forEach(({ at }, i) => {
          if (at.distanceTo(eye) > 12 && kind !== 'gulls' && kind !== 'birds') return;
          most[kind] = Math.max(most[kind] ?? 0, at.distanceTo(other?.[i]?.at ?? new Vector3()));
        });
      }
    }
    return { most, first, second };
  }

  test('also those who come later', () => {
    const { most } = watch(61.3, 180, 12);
    for (const kind of ['butterflies', 'bees', 'gulls', 'birds']) expect(most[kind]).toBeLessThan(0.15);
  });

  test('a bird that someone scares goes to the same place', () => {
    const scout = new Creatures(flowers) as unknown as Kinds;
    sharedTime.exact = 1000;
    (scout as unknown as Creatures).update(STEP, [], 0, 0, eye, 1000);
    const at = scout.birds?.animals.find(({ resting }) => resting)?.at.clone() ?? new Vector3();
    const runner = { ...someoneAt(at, false), still: 0 };
    const { most } = watch(0, 40, 0, (time) => (time > 2 && time < 30 ? [runner] : []));
    expect(most.birds).toBeLessThan(0.15);
  });

  test('a butterfly visits the same head', () => {
    const visitors = ['one', 'two'].map((id, i) => ({
      ...someoneAt(onGround(middle.x + i * 2, middle.z), false),
      id,
      still: 60,
    }));
    const seen: Set<string>[] = [new Set(), new Set()];
    const all = [new Creatures(flowers), new Creatures(flowers)];
    for (let time = 0; time < 600; time += STEP) {
      sharedTime.exact = 1000 + time;
      all.forEach((creatures, i) => {
        if (i && time < 90) return;
        creatures.update(STEP, visitors, 0, 0, eye, 1000);
        for (const visitor of visitors)
          if (time > 100 && creatures.sitsOn(visitor))
            seen[i]?.add(`${Math.floor(sharedTime.exact / 100)} ${visitor.id}`);
      });
    }
    expect(seen[0]?.size).toBeGreaterThan(2);
    expect([...(seen[1] ?? [])]).toEqual([...(seen[0] ?? [])]);
  });
});
