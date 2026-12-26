import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { outside, snowless, stays } from './outside';
import { isChanged, type Air } from './scatter';
import { isLine, outline, outlined, toon } from './toon';

const air: Air = { time: { value: 0 }, pushes: { value: [] }, sight: { value: new THREE.Vector3() } };
/** Something as high as that, standing on the ground. */
const made = (height: number, material: THREE.Material) =>
  outlined(new THREE.BoxGeometry(1, height, 1).translate(0, height / 2, 0), material);
const changesOf = ({ material }: THREE.Mesh) =>
  ['snow', 'see-through'].filter((name) => isChanged([material].flat()[0] as THREE.Material, name));

test('snow settles on everything, and what someone could be behind gives way', () => {
  expect(changesOf(outside(made(2, toon({})), air))).toEqual(['snow', 'see-through']);
  expect(changesOf(outside(made(0.4, toon({})), air))).toEqual(['snow']);
});

test('only what was marked is left out', () => {
  expect(changesOf(outside(made(2, snowless(toon({}))), air))).toEqual(['see-through']);
  expect(changesOf(outside(made(2, stays(toon({}))), air))).toEqual(['snow']);
  expect(changesOf(outside(made(2, stays(snowless(toon({})))), air))).toEqual([]);
});

test('lines give way along with it, and what others are made of stays as it is', () => {
  const shared = toon({});
  const thing = outside(made(2, shared), air);
  const [line] = thing.children;
  if (!(line instanceof THREE.Mesh)) throw new Error('There is no line');
  expect(isLine(line)).toBe(true);
  expect(changesOf(line)).toEqual(['see-through']);
  expect([isChanged(shared), isChanged(outline)]).toEqual([false, false]);
});
