import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { PLAYER_HEIGHT } from '@campfire/shared';

import { Dangling, Danglings } from './dangling';

const FRAME = 1 / 60;
const LENGTH = 0.8;
const egg = (x = 0) =>
  new Dangling({ from: new THREE.Vector3(x, 3.2, 0), length: LENGTH, radius: 0.22, top: 0.25, lowest: 0.3 });
const aside = ({ at, from }: Dangling) => Math.hypot(at.x - from.x, at.z - from.z);
/** Lets some time pass and calls something after every frame of it. */
function wait(hanging: Danglings, seconds: number, players: { x: number; y: number; z: number }[], each = () => {}) {
  for (let time = 0; time < seconds; time += FRAME) {
    hanging.update(FRAME, players);
    each();
  }
}

describe('things on strings', () => {
  test('just hang there while nobody is near', () => {
    const one = egg();
    const hanging = new Danglings([one]);
    expect(hanging.update(FRAME, [{ x: 9, y: 0, z: 0 }])).toBe(false);
    expect(one.at.y).toBeCloseTo(3.2 - LENGTH);
  });

  test('are out of reach for who walks below them', () => {
    const one = egg();
    const player = { x: -2, y: 0, z: 0 };
    wait(new Danglings([one]), 2, [player], () => (player.x += 3 * FRAME));
    expect(aside(one)).toBeLessThan(0.001);
  });

  test('get knocked away by a jump, on a string that never gets longer, and come to rest again', () => {
    const one = egg();
    const hanging = new Danglings([one]);
    const player = { x: -0.9, y: 1.25, z: 0 };
    let widest = 0;
    wait(hanging, 0.6, [player], () => {
      player.x += 3 * FRAME;
      widest = Math.max(widest, one.at.x);
      expect(one.at.distanceTo(one.from)).toBeLessThan(LENGTH + 0.001);
      expect(one.at.y).toBeLessThan(3.2 - 0.299);
    });
    expect(widest).toBeGreaterThan(0.3);
    player.x = 9;
    let back = 0;
    wait(hanging, 2, [player], () => (back = Math.min(back, one.at.x)));
    // Past the middle to the other side
    expect(back).toBeLessThan(-0.05);
    wait(hanging, 20, [player]);
    expect(aside(one)).toBe(0);
    expect(hanging.update(FRAME, [player])).toBe(false);
  });

  test('jump up when hit from right below, and fall back down', () => {
    const one = egg();
    const hanging = new Danglings([one]);
    const player = { x: 0, y: 0.6, z: 0 };
    let highest = 0;
    wait(hanging, 0.2, [player], () => {
      player.y += 3 * FRAME;
      highest = Math.max(highest, one.at.y);
    });
    expect(highest).toBeGreaterThan(3.2 - LENGTH + 0.1);
    player.y = 0;
    wait(hanging, 20, [player]);
    expect(one.at.y).toBeCloseTo(3.2 - LENGTH);
  });

  test('never stay inside a player, not in slow frames either', () => {
    for (const seconds of [1 / 144, 1 / 60, 1 / 15]) {
      const one = egg();
      const hanging = new Danglings([one]);
      const player = { x: -1, y: 1.1, z: 0.05 };
      for (let time = 0; time < 0.6; time += seconds) {
        player.x += 4 * seconds;
        hanging.update(seconds, [player]);
        const y = THREE.MathUtils.clamp(one.at.y, player.y + 0.35, player.y + PLAYER_HEIGHT - 0.2);
        expect(one.at.distanceTo(new THREE.Vector3(player.x, y, player.z))).toBeGreaterThan(0.35 + 0.22 - 0.12);
      }
    }
  });

  test('have a string that gets loose, and trembles before it is straight again', () => {
    for (const seconds of [1 / 360, 1 / 144, 1 / 60, 1 / 30]) {
      const one = egg();
      const hanging = new Danglings([one]);
      const player = { x: 0.1, y: 0.6, z: 0 };
      const { from, string, at, tied } = one;
      /** How far the string is from being straight. */
      const bent = () => {
        const line = new THREE.Line3(from, tied);
        return Math.max(
          ...string.map((point) => point.distanceTo(line.closestPointToPoint(point, true, new THREE.Vector3()))),
        );
      };
      let [loosest, trembling, tight] = [0, 0, 0];
      for (let time = 0; time < 20; time += seconds) {
        if (time < 0.2) player.y += 3 * seconds;
        else player.y = 0;
        hanging.update(seconds, [player]);
        const long = string.slice(1).reduce((sum, point, i) => sum + point.distanceTo(string[i] ?? point), 0);
        expect(long).toBeLessThan((LENGTH - 0.25) * 1.15);
        expect(string[0]?.distanceTo(from)).toBe(0);
        expect(tied.distanceTo(at)).toBeCloseTo(0.25);
        const isTight = at.distanceTo(from) > LENGTH - 0.001;
        if (!isTight) loosest = Math.max(loosest, bent());
        tight = isTight ? tight + seconds : 0;
        if (tight > 0.05 && tight < 0.15) trembling = Math.max(trembling, bent());
      }
      expect(loosest).toBeGreaterThan(0.05);
      expect(trembling).toBeGreaterThan(0.01);
      expect(bent()).toBeLessThan(0.0001);
    }
  });

  test('pass it on to the one next to them', () => {
    const [one, other] = [egg(), egg(0.6)];
    const player = { x: -0.9, y: 1.25, z: 0 };
    let widest = 0;
    wait(new Danglings([one, other]), 0.35, [player], () => {
      player.x += 3 * FRAME;
      widest = Math.max(widest, other.at.x - 0.6);
    });
    expect(widest).toBeGreaterThan(0.1);
  });

  test('stay calm when someone is put right into them', () => {
    const one = egg();
    const hanging = new Danglings([one]);
    const player = { x: 30, y: 0, z: 0 };
    hanging.update(FRAME, [player]);
    Object.assign(player, { x: 0.1, y: 1.3 });
    wait(hanging, 1, [player], () => expect(one.speed.length()).toBeLessThan(3));
  });
});
