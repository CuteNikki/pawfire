import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { GivingWay, isInTheWay } from './giving-way';
import { seeThrough, type Air } from './scatter';
import { makeOutline, showLines, toon } from './toon';

const camera = new THREE.Vector3(0, 1, 0);
const eyes = new THREE.Vector3(0, 1, -6);
const ball = (x: number, z: number, radius = 1) => new THREE.Sphere(new THREE.Vector3(x, 1, z), radius);

test('only what is between the camera and the player is in the way, or right at the camera', () => {
  expect(isInTheWay(ball(0, -3), camera, eyes)).toBe(true);
  expect(isInTheWay(ball(0, 1), camera, eyes)).toBe(true);
  // Behind the player, off to the side, and behind the camera
  expect(isInTheWay(ball(0, -14), camera, eyes)).toBe(false);
  expect(isInTheWay(ball(9, -3), camera, eyes)).toBe(false);
  expect(isInTheWay(ball(0, 8), camera, eyes)).toBe(false);
  // Large enough to reach there
  expect(isInTheWay(ball(9, -3, 8), camera, eyes)).toBe(true);
});

test('copies of something give way wherever one of them is', () => {
  const air = { sight: { value: new THREE.Vector3() } } as Air;
  const clear = seeThrough(toon({}), air);
  const copies = new THREE.InstancedMesh(new THREE.BoxGeometry(), clear, 2);
  copies.setMatrixAt(0, new THREE.Matrix4().makeTranslation(0, 1, 60));
  copies.setMatrixAt(1, new THREE.Matrix4().makeTranslation(0, 1, -3));
  new GivingWay(new THREE.Group().add(copies)).look(camera, eyes);
  expect(copies.material).toBe(clear);
});

test('things get their holes only while they are in the way, and lines still come and go together', () => {
  const air = { sight: { value: new THREE.Vector3() } } as Air;
  const at = (z: number, material: THREE.Material): THREE.Mesh => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(), material);
    mesh.position.set(0, 1, z);
    return mesh;
  };
  const near = at(0, seeThrough(toon({}), air));
  const far = at(-30, seeThrough(makeOutline(), air));
  const other = at(-60, toon({}));
  const before = [near, far, other].map(({ material }) => material as THREE.Material);
  const givingWay = new GivingWay(new THREE.Group().add(near, far, other));
  givingWay.look(camera, eyes);
  expect(near.material).toBe(before[0] as THREE.Material);
  expect(far.material).not.toBe(before[1] as THREE.Material);
  expect(other.material).toBe(before[2] as THREE.Material);
  showLines(false);
  expect((far.material as THREE.Material).visible).toBe(false);
  showLines(true);
  givingWay.dispose();
  expect(far.material).toBe(before[1] as THREE.Material);
});
