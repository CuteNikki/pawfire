import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { LooseEnd, Pendulum } from './rope';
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

describe('a catch on the line', () => {
  const LINE = 0.45;
  const ROD = 1.1;

  test('stays below the rod, however fast its owner spins around', () => {
    for (const frame of [1 / 30, 1 / 60, 1 / 300]) {
      const swing = new Pendulum();
      for (let time = 0; time < 4; time += frame) {
        // Back and forth, half a turn at a time
        const yaw = Math.PI * Math.min(1, (time % 1) * 5) * (Math.floor(time) % 2 ? 1 : -1);
        const tip = new THREE.Vector3(Math.sin(yaw) * ROD, 1, Math.cos(yaw) * ROD);
        const hook = swing.update(tip, LINE, frame);
        expect(hook.distanceTo(tip)).toBeCloseTo(LINE);
        expect(tip.y - hook.y).toBeGreaterThan(LINE * 0.75);
      }
    }
  });

  test('bounces and swings when its owner jumps, and calms down again', () => {
    for (const frame of [1 / 30, 1 / 60, 1 / 300]) {
      const swing = new Pendulum();
      const [lengths, sides] = [[] as number[], [] as number[]];
      for (let time = 0; time < 8; time += frame) {
        // Up at 5 m/s, and back on the ground after half a second
        const height = time < 1 ? 0 : Math.max(0, 5 * (time - 1) - 10 * (time - 1) ** 2);
        const tip = new THREE.Vector3(0, 1 + height, 0);
        const hook = swing.update(tip, LINE, frame);
        if (time > 7.5) expect(hook.distanceTo(tip.setY(tip.y - LINE))).toBeLessThan(0.01);
        else if (time > 1) {
          lengths.push(hook.distanceTo(tip));
          sides.push(Math.hypot(hook.x, hook.z));
        }
      }
      expect(Math.max(...lengths)).toBeGreaterThan(LINE * 1.1);
      expect(Math.max(...lengths)).toBeLessThan(LINE * 1.4);
      expect(Math.min(...lengths)).toBeGreaterThan(LINE * 0.6);
      expect(Math.max(...sides)).toBeGreaterThan(LINE * 0.25);
    }
  });

  test('swings on after a stop, and then hangs still', () => {
    const swing = new Pendulum();
    const tip = new THREE.Vector3(0, 1, 0);
    let most = 0;
    for (let i = 0; i < 600; i++) {
      if (i < 60) tip.x += 0.05;
      const hook = swing.update(tip, LINE, FRAME);
      if (i > 60) most = Math.max(most, hook.x - tip.x);
      if (i > 500) expect(hook.x).toBeCloseTo(tip.x, 2);
    }
    expect(most).toBeGreaterThan(LINE * 0.1);
  });
});
