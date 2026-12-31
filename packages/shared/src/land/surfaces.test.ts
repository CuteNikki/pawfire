import { describe, expect, test } from 'bun:test';

import { createRandom } from '../math/random';
import { isReachable, STANDING, step, type Body, type MoveInput } from '../play/movement';
import { Land } from './land';
import { beside as spotBeside, type Prop, type PropKind } from './props';
import { OLD_TREE } from './spots';
import { BED, isInFire, surfaceAt, tentAround, topOf } from './surfaces';

const FRAME = 1 / 60;
const land = new Land({ size: 'medium', seed: 5 });
const all = (kind: PropKind) => land.props.filter((prop) => prop.kind === kind);

const heightOf = (prop: Prop) => (topOf(prop, prop.x, prop.z) ?? 0) - prop.y;

/** A player next to a prop, `distance` away in a direction, on the ground. */
function beside(prop: Prop, angle: number, distance: number): Body {
  const [x, z] = [prop.x + Math.cos(angle) * distance, prop.z + Math.sin(angle) * distance];
  return { x, z, y: land.floorHeight(x, z), ...STANDING };
}

/** Walks to a prop's middle, jumping if asked to, and says whether the player got to stand on it. */
function climbs(prop: Prop, angle: number, jump: boolean, lowest = 0.25) {
  const body = beside(prop, angle, 2.6 * prop.scale);
  for (let time = 0; time < 3; time += FRAME) {
    const [dx, dz] = [prop.x - body.x, prop.z - body.z];
    const left = Math.hypot(dx, dz);
    const far = left > 0.08;
    const input: MoveInput = { x: far ? dx / left : 0, z: far ? dz / left : 0, run: false, jump };
    step(land, body, input, FRAME);
    if (body.grounded && body.y > prop.y + lowest && surfaceAt(land, body.x, body.z, body.y, 0.01).prop === prop)
      return true;
  }
  return false;
}

/** Those that nothing else is close to. */
const alone = (prop: Prop) =>
  land.props.every((other) => other === prop || Math.hypot(other.x - prop.x, other.z - prop.z) > 3.2 + other.radius);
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
        const body: Body = { x, z, y: land.floorHeight(x, z), ...STANDING };
        for (let time = 0; time < 1.6; time += FRAME) step(land, body, { x: -dx, z: -dz, run: false, jump }, FRAME);
        return body;
      };
      const inside = from(0);
      expect(tentAround(land, inside)).toBe(tent);
      // On the bed
      expect(inside.y).toBeCloseTo(tent.y + BED.height);
      for (const angle of [Math.PI / 2, Math.PI, -Math.PI / 2]) expect(tentAround(land, from(angle))).toBeNull();

      // Nobody jumps through the roof from inside, and everybody gets out again
      let highest = 0;
      for (let i = 0; i < 90; i++) {
        step(land, inside, { x: 0, z: 0, run: false, jump: true }, FRAME);
        highest = Math.max(highest, inside.y - tent.y);
        expect(tentAround(land, inside)).toBe(tent);
      }
      expect(highest).toBeGreaterThan(0.4);
      for (const way of around) {
        const body = { ...inside };
        for (let i = 0; i < 60; i++)
          step(land, body, { x: Math.cos(way), z: Math.sin(way), run: true, jump: i % 7 === 0 }, FRAME);
        const out = { x: Math.sin(tent.rotation), z: Math.cos(tent.rotation) };
        if (Math.cos(way) * out.x + Math.sin(way) * out.z > 0.8) expect(tentAround(land, body)).toBeNull();
        else if (Math.cos(way) * out.x + Math.sin(way) * out.z < -0.1) expect(tentAround(land, body)).toBe(tent);
      }
    }
  });

  test('every rock with room around it', () => {
    for (const rock of all('rock').filter(alone)) expect(around.some((angle) => climbs(rock, angle, true))).toBe(true);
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
    const body: Body = { x: log.x, y: log.y + heightOf(log), z: log.z, ...STANDING };
    for (let i = 0; i < 120; i++) step(land, body, { x: 0, z: 0, run: false, jump: false }, FRAME);
    expect(body).toEqual({ x: log.x, y: log.y + heightOf(log), z: log.z, ...STANDING });
  });

  test('the fire can be jumped over, and throws back whoever lands in it', () => {
    // From where nothing else is in the way, with a run-up
    const [sin, cos] = [Math.sin(land.heading), Math.cos(land.heading)];
    const body: Body = { x: sin * 4.5, y: land.floorHeight(sin * 4.5, cos * 4.5), z: cos * 4.5, ...STANDING };
    const left = () => body.x * sin + body.z * cos;
    for (let i = 0; i < 80; i++) step(land, body, { x: -sin, z: -cos, run: true, jump: left() < 2.4 }, FRAME);
    expect(left()).toBeLessThan(-1);

    const landing: Body = { x: 0, y: land.floorHeight(0, 0) + 1.5, z: 0, ...STANDING, grounded: false };
    let bounced = false;
    for (let i = 0; i < 60; i++) {
      step(land, landing, { x: 0, z: 0, run: false, jump: false }, FRAME);
      expect(landing.grounded).toBe(false);
      bounced ||= landing.rise > 3 && isInFire(land, landing);
    }
    expect(bounced).toBe(true);
  });
});

describe('bridges', () => {
  const [bridge] = land.decks.filter(({ kind }) => kind === 'bridge');
  if (!bridge) throw new Error('No bridge');
  const at = (along: number, across = 0) => spotBeside(bridge, bridge.rotation, along, across);
  const [ahead, aside] = [
    { x: Math.sin(bridge.rotation), z: Math.cos(bridge.rotation) },
    { x: Math.cos(bridge.rotation), z: -Math.sin(bridge.rotation) },
  ];

  test('can be walked across without getting wet', () => {
    const body: Body = { ...at(-2), y: 0, ...STANDING };
    body.y = land.floorHeight(body.x, body.z);
    let highest = 0;
    for (let i = 0; i < 260; i++) {
      step(land, body, { ...ahead, run: false, jump: false }, FRAME);
      expect(body.y).toBeGreaterThan(1);
      expect(body.grounded).toBe(true);
      expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
      highest = Math.max(highest, body.y);
    }
    expect(highest).toBeCloseTo(bridge.top + bridge.arch, 1);
    expect((body.x - bridge.x) * ahead.x + (body.z - bridge.z) * ahead.z).toBeGreaterThan(bridge.length + 1);
  });

  test('have rails, which take a jump to get over', () => {
    const middle = at(bridge.length / 2);
    const start = (): Body => ({ ...middle, y: land.floorHeight(middle.x, middle.z), ...STANDING });
    const out = (body: Body) => Math.abs((body.x - middle.x) * aside.x + (body.z - middle.z) * aside.z);
    const body = start();
    for (let i = 0; i < 60; i++) step(land, body, { ...aside, run: true, jump: false }, FRAME);
    expect(out(body)).toBeLessThan(bridge.half);
    const jumper = start();
    for (let i = 0; i < 90; i++) step(land, jumper, { ...aside, run: true, jump: i < 8 }, FRAME);
    expect(out(jumper)).toBeGreaterThan(bridge.half);
    expect(jumper.y).toBeLessThan(0.6);
  });

  test('can be waded under, along the river', () => {
    const from = at(bridge.length / 2, -4);
    const body: Body = { ...from, y: land.terrainHeight(from.x, from.z), ...STANDING };
    for (let i = 0; i < 300; i++) {
      step(land, body, { ...aside, run: false, jump: i % 40 === 0 }, FRAME);
      expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
    }
    expect((body.x - from.x) * aside.x + (body.z - from.z) * aside.z).toBeGreaterThan(6);
  });
});

test('running and jumping around at random never gets anyone stuck, or anywhere the server refuses', () => {
  const random = createRandom(5);
  for (let player = 0; player < 15; player++) {
    const body: Body = {
      x: land.spawn.x,
      y: land.floorHeight(land.spawn.x, land.spawn.z),
      z: land.spawn.z,
      ...STANDING,
    };
    for (let turn = 0; turn < 40; turn++) {
      // Often at something to jump on
      const target = land.props[Math.floor(random() * land.props.length)];
      const angle =
        target && random() < 0.6 ? Math.atan2(target.z - body.z, target.x - body.x) : random() * Math.PI * 2;
      const input = { x: Math.cos(angle), z: Math.sin(angle), run: random() < 0.6, jump: random() < 0.6 };
      for (let i = 0; i < 45; i++) {
        const before = { ...body };
        step(land, body, input, FRAME);
        expect(Math.hypot(body.x - before.x, body.z - before.z)).toBeLessThan(0.4);
        expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
      }
      // Left alone they come to rest: on the ground, or on something
      for (let i = 0; i < 90; i++) step(land, body, { x: 0, z: 0, run: false, jump: false }, FRAME);
      if (Math.hypot(body.x, body.z) < 1) continue;
      expect(body.grounded).toBe(true);
      // And they can always get away again
      const ways = around.filter((way) => {
        const copy = { ...body };
        const away = { x: Math.cos(way), z: Math.sin(way), run: true, jump: true };
        for (let i = 0; i < 40; i++) step(land, copy, away, FRAME);
        return Math.hypot(copy.x - body.x, copy.z - body.z) > 1.5;
      });
      expect(ways.length).toBeGreaterThan(2);
    }
  }
});

test('the bench around the old tree and the deck of the wreck can be stood on', () => {
  const lands = [3, 7, 21, 1016].map((seed) => new Land({ size: 'large', seed }));
  for (const [kind, away] of [
    ['oldTree', (OLD_TREE.bench.from + OLD_TREE.bench.to) / 2],
    ['wreck', 0],
  ] as const) {
    const those = lands.flatMap((one) =>
      one.props.filter((prop) => prop.kind === kind).map((prop) => ({ on: one, prop })),
    );
    expect(those.length).toBeGreaterThan(0);
    for (const { on, prop } of those) {
      const { x, z } = spotBeside(prop, 1, away);
      const { height, prop: below } = surfaceAt(on, x, z, prop.y + 3, 0);
      expect(below).toBe(prop);
      const body: Body = { x, z, y: height + 0.5, ...STANDING, grounded: false };
      for (let i = 0; i < 90; i++) step(on, body, { x: 0, z: 0, run: false, jump: false }, FRAME);
      expect(body.grounded).toBe(true);
      expect(body.y).toBeGreaterThan(on.terrainHeight(body.x, body.z) + 0.2);
    }
  }
});
