import { describe, expect, test } from 'bun:test';

import { isReachable, step, WALK_SPEED, type Body, type MoveInput } from './movement';
import { createRandom } from './random';
import { BED, isInFire, surfaceAt, tentAround, topOf } from './surfaces';
import { floorHeight, PROPS, SPAWN, type Prop, type PropKind } from './world';

const FRAME = 1 / 60;
const all = (kind: PropKind) => PROPS.filter((prop) => prop.kind === kind);

const heightOf = (prop: Prop) => (topOf(prop, prop.x, prop.z) ?? 0) - prop.y;

/** A player next to a prop, `distance` away in a direction, on the ground. */
function beside(prop: Prop, angle: number, distance: number): Body {
  const [x, z] = [prop.x + Math.cos(angle) * distance, prop.z + Math.sin(angle) * distance];
  return { x, z, y: floorHeight(x, z), rise: 0, grounded: true, pace: WALK_SPEED };
}

/** Walks to a prop's middle, jumping if asked to, and says whether the player got to stand on it. */
function climbs(prop: Prop, angle: number, jump: boolean, lowest = 0.25) {
  const body = beside(prop, angle, 2.6 * prop.scale);
  for (let time = 0; time < 3; time += FRAME) {
    const [dx, dz] = [prop.x - body.x, prop.z - body.z];
    const left = Math.hypot(dx, dz);
    const far = left > 0.08;
    const input: MoveInput = { x: far ? dx / left : 0, z: far ? dz / left : 0, run: false, jump };
    step(body, input, FRAME);
    if (body.grounded && body.y > prop.y + lowest && surfaceAt(body.x, body.z, body.y, 0.01).prop === prop) return true;
  }
  return false;
}

const around = Array.from({ length: 12 }, (_, i) => (i / 12) * Math.PI * 2);

describe('jumping on things', () => {
  test('logs, from any side', () => {
    for (const log of all('log')) for (const angle of around) expect(climbs(log, angle, true)).toBe(true);
  });

  test('tents', () => {
    for (const tent of all('tent')) expect(around.some((angle) => climbs(tent, angle, true, 0.6))).toBe(true);
  });

  test('tents can be walked into from the front, and only from there', () => {
    for (const tent of all('tent')) {
      const from = (angle: number, jump = false) => {
        // Straight at its middle, from the front at 0
        const [dx, dz] = [Math.sin(tent.rotation + angle), Math.cos(tent.rotation + angle)];
        const [x, z] = [tent.x + dx * 3.4, tent.z + dz * 3.4];
        const body: Body = { x, z, y: floorHeight(x, z), rise: 0, grounded: true, pace: WALK_SPEED };
        for (let time = 0; time < 1.6; time += FRAME) step(body, { x: -dx, z: -dz, run: false, jump }, FRAME);
        return body;
      };
      const inside = from(0);
      expect(tentAround(inside)).toBe(tent);
      // On the bed
      expect(inside.y).toBeCloseTo(tent.y + BED.height);
      for (const angle of [Math.PI / 2, Math.PI, -Math.PI / 2]) expect(tentAround(from(angle))).toBeNull();

      // Nobody jumps through the roof from inside, and everybody gets out again
      let highest = 0;
      for (let i = 0; i < 90; i++) {
        step(inside, { x: 0, z: 0, run: false, jump: true }, FRAME);
        highest = Math.max(highest, inside.y - tent.y);
        expect(tentAround(inside)).toBe(tent);
      }
      expect(highest).toBeGreaterThan(0.4);
      for (const way of around) {
        const body = { ...inside };
        for (let i = 0; i < 60; i++)
          step(body, { x: Math.cos(way), z: Math.sin(way), run: true, jump: i % 7 === 0 }, FRAME);
        const out = { x: Math.sin(tent.rotation), z: Math.cos(tent.rotation) };
        if (Math.cos(way) * out.x + Math.sin(way) * out.z > 0.8) expect(tentAround(body)).toBeNull();
        else if (Math.cos(way) * out.x + Math.sin(way) * out.z < -0.1) expect(tentAround(body)).toBe(tent);
      }
    }
  });

  test('every rock with room around it', () => {
    for (const rock of all('rock')) expect(around.some((angle) => climbs(rock, angle, true))).toBe(true);
  });

  test('walking alone gets nobody up there', () => {
    for (const prop of [...all('log'), ...all('tent')]) {
      for (const angle of around) expect(climbs(prop, angle, false)).toBe(false);
    }
  });

  test('trees stay solid all the way up', () => {
    for (const pine of all('pine')) expect(topOf(pine, pine.x, pine.z)).toBeNull();
  });

  test('whoever stands on a log stays there', () => {
    const [log] = all('log');
    if (!log) throw new Error('No logs');
    const body: Body = { x: log.x, y: log.y + heightOf(log), z: log.z, rise: 0, grounded: true, pace: WALK_SPEED };
    for (let i = 0; i < 120; i++) step(body, { x: 0, z: 0, run: false, jump: false }, FRAME);
    expect(body).toEqual({ x: log.x, y: log.y + heightOf(log), z: log.z, rise: 0, grounded: true, pace: WALK_SPEED });
  });

  test('the fire can be jumped over, and throws back whoever lands in it', () => {
    const body: Body = { x: 0, y: floorHeight(0, 2.4), z: 2.4, rise: 0, grounded: true, pace: WALK_SPEED };
    for (let i = 0; i < 60; i++) step(body, { x: 0, z: -1, run: true, jump: i === 0 }, FRAME);
    expect(body.z).toBeLessThan(-1);

    const landing: Body = { x: 0, y: floorHeight(0, 0) + 1.5, z: 0, rise: 0, grounded: false, pace: WALK_SPEED };
    let bounced = false;
    for (let i = 0; i < 60; i++) {
      step(landing, { x: 0, z: 0, run: false, jump: false }, FRAME);
      expect(landing.grounded).toBe(false);
      bounced ||= landing.rise > 3 && isInFire(landing);
    }
    expect(bounced).toBe(true);
  });
});

test('running and jumping around at random never gets anyone stuck, or anywhere the server refuses', () => {
  const random = createRandom(5);
  for (let player = 0; player < 15; player++) {
    const body: Body = {
      x: SPAWN.x,
      y: floorHeight(SPAWN.x, SPAWN.z),
      z: SPAWN.z,
      rise: 0,
      grounded: true,
      pace: WALK_SPEED,
    };
    for (let turn = 0; turn < 40; turn++) {
      // Often at something to jump on
      const target = PROPS[Math.floor(random() * PROPS.length)];
      const angle =
        target && random() < 0.6 ? Math.atan2(target.z - body.z, target.x - body.x) : random() * Math.PI * 2;
      const input = { x: Math.cos(angle), z: Math.sin(angle), run: random() < 0.6, jump: random() < 0.6 };
      for (let i = 0; i < 45; i++) {
        const before = { ...body };
        step(body, input, FRAME);
        expect(Math.hypot(body.x - before.x, body.z - before.z)).toBeLessThan(0.4);
        expect(isReachable(body.x, body.y, body.z)).toBe(true);
      }
      // Left alone they come to rest: on the ground, or on something
      for (let i = 0; i < 90; i++) step(body, { x: 0, z: 0, run: false, jump: false }, FRAME);
      if (Math.hypot(body.x, body.z) < 1) continue;
      expect(body.grounded).toBe(true);
      // And they can always get away again
      const ways = around.filter((way) => {
        const copy = { ...body };
        const away = { x: Math.cos(way), z: Math.sin(way), run: true, jump: true };
        for (let i = 0; i < 40; i++) step(copy, away, FRAME);
        return Math.hypot(copy.x - body.x, copy.z - body.z) > 1.5;
      });
      expect(ways.length).toBeGreaterThan(2);
    }
  }
});
