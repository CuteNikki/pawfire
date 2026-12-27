import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { EVERYONES_CAMP, landOf, SNOWBALL, type Place, type Throw } from '@campfire/shared';

import { moveTo } from './here';
import { closestTo, Snowballs } from './snowballs';

moveTo(landOf(EVERYONES_CAMP));

const FRAME = 1 / 60;
/** High above the island, where nothing is in the way. */
const me = { x: 0, y: 60, z: 0 };

/** What the player hears of a ball that someone else throws, or they themselves, and when. */
function hear(thrown: Throw, id = 'other') {
  const balls = new Snowballs();
  const heard: { closest: Place; from: Place; skip: number; at: number }[] = [];
  let time = -SNOWBALL.windUp;
  balls.onComing = (closest, from, skip) => heard.push({ closest, from, skip, at: time });
  balls.add(id, thrown, []);
  const targets = new Map([['me', { cat: { root: { position: new THREE.Vector3(0, 60, 0) } } }]]);
  for (; time < 2;) {
    time += FRAME;
    balls.update(FRAME, 'me', targets as unknown as Parameters<Snowballs['update']>[2]);
  }
  return heard;
}

test('a snowball that flies past is heard once, the loudest when it is closest', () => {
  const thrown = { from: { x: 1, y: 63, z: -15 }, velocity: { x: 0, y: 2, z: 16 } };
  const [one, ...more] = hear(thrown);
  expect(more).toEqual([]);
  if (!one) throw new Error('Nothing was heard');
  const { time } = closestTo(me, thrown, 0, 3);
  expect(Math.abs(one.at + 0.55 - one.skip - time)).toBeLessThan(0.05);
  expect(one.skip).toBeLessThan(0.05);
  expect(one.from.z).toBeLessThan(one.closest.z);
});

test('one from close by is heard from its middle on', () => {
  const thrown = { from: { x: 1, y: 61, z: -5 }, velocity: { x: 0, y: 2, z: 16 } };
  const [one] = hear(thrown);
  if (!one) throw new Error('Nothing was heard');
  expect(one.skip).toBeGreaterThan(0.05);
  expect(Math.abs(one.at + 0.55 - one.skip - closestTo(me, thrown, 0, 3).time)).toBeLessThan(0.05);
});

test('one that flies away, and their own, are not', () => {
  expect(hear({ from: { x: 1, y: 61, z: 2 }, velocity: { x: 0, y: 2, z: 16 } })).toEqual([]);
  expect(hear({ from: { x: 1, y: 63, z: -15 }, velocity: { x: 0, y: 2, z: 16 } }, 'me')).toEqual([]);
});
