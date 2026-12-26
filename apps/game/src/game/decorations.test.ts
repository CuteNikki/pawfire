import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { SEASONS } from '@campfire/shared';

import { Decorations } from './decorations';
import { FESTIVITIES } from './festive';
import { extras } from './here';

test('everything that stands at the camp for part of the year looks like something', () => {
  for (const season of SEASONS) {
    const kinds = new Set<string>(extras.in(season).map(({ kind }) => kind));
    // Balloons move, so they aren't made with the rest
    kinds.delete('balloons');
    const made: string[] = Object.keys(FESTIVITIES[season]?.make ?? {});
    expect([season, [...kinds].toSorted()]).toEqual([season, made.toSorted()]);
  }
});

test('a season that begins while the game goes on is there once all of it is made', async () => {
  const air = { time: { value: 0 }, pushes: { value: [] }, sight: { value: new THREE.Vector3() } };
  const decorations = new Decorations(air);
  let isWaiting = false;
  decorations.onMade = async ({ root }) => {
    isWaiting = !root.visible;
  };
  const moment = { seconds: 0, now: 0, dark: 0, height: 1000, visitors: [] };
  const look = () => decorations.update('winter', moment, new THREE.Vector3(0, 2, 5), new THREE.Vector3());
  look();
  const [root] = decorations.root.children;
  expect(root?.visible).toBe(false);
  for (let i = 0; i < 1000 && !isWaiting; i++) look();
  expect(isWaiting).toBe(true);
  await Promise.resolve();
  look();
  expect(root?.visible).toBe(true);
  const made = extras.in('winter').filter(({ kind }) => kind === 'snowman').length;
  expect(root?.children.length).toBe(made);
  decorations.dispose();
});
