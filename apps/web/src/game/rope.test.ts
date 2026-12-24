import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { LooseEnd } from './rope';
import { ball } from './sculpt';

const LENGTH = 0.2;
const FRAME = 1 / 60;

function hang(radius: number, tilt = 0) {
  const from = new THREE.Object3D();
  from.rotation.z = tilt;
  const at = new THREE.Vector3(0, radius, 0);
  const solid = ball([0, 0, 0], [radius, radius, radius]);
  const end = new LooseEnd({ at, length: LENGTH, thickness: 0.005, solid }, new THREE.MeshBasicMaterial());
  /** Where its tube is, in the world. */
  const places = () => Array.from(end.mesh.geometry.getAttribute('position').array);
  const run = (seconds: number, frame = FRAME) => {
    for (let time = 0; time < seconds; time += frame) end.update(from, frame);
  };
  return { from, end, places, run };
}

const farthest = (a: number[], b: number[]) => Math.max(...a.map((value, i) => Math.abs(value - (b[i] ?? 0))));

describe('the loose end of a lace', () => {
  for (const [name, radius, tilt] of [
    ['in the air', 0.001, 0],
    ['over something round', 0.1, 0.6],
  ] as const) {
    test(`comes to rest ${name}`, () => {
      const { from, places, run } = hang(radius, tilt);
      run(1);
      from.position.x = 0.4;
      run(6);
      const before = places();
      run(FRAME);
      expect(farthest(before, places())).toBeLessThan(0.0005);
    });
  }

  test('swings behind when what it hangs from moves', () => {
    const { from, places, run } = hang(0.001);
    run(1);
    let behind = 0;
    for (let i = 0; i < 30; i++) {
      from.position.x += 0.05;
      run(FRAME);
      behind = Math.max(behind, from.position.x - (places().at(-3) ?? 0));
    }
    expect(behind).toBeGreaterThan(LENGTH * 0.5);
  });

  test('keeps its length at any frame rate', () => {
    for (const frame of [1 / 20, 1 / 60, 1 / 240, 1 / 900]) {
      const { places, run } = hang(0.001);
      run(3, frame);
      expect(-(places().at(-2) ?? 0)).toBeGreaterThan(LENGTH * 0.95);
      expect(-(places().at(-2) ?? 0)).toBeLessThan(LENGTH * 1.12);
    }
  });
});
