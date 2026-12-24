import { expect, test } from 'bun:test';

import {
  DistanceBudget,
  isReachable,
  RUN_SPEED,
  STANDING,
  step,
  WALK_SPEED,
  type Body,
  type MoveInput,
} from './movement';
import { CAMPFIRE, DOCK, floorHeight, PROPS, SPAWN, WADE_DEPTH } from './world';

const FRAME = 1 / 60;
const still: MoveInput = { x: 0, z: 0, run: false, jump: false };

function bodyAt(x: number, z: number): Body {
  return { x, z, y: floorHeight(x, z), ...STANDING };
}

function walk(body: Body, input: Partial<MoveInput>, seconds: number, eachFrame?: () => void) {
  for (let time = 0; time < seconds; time += FRAME) {
    step(body, { ...still, ...input }, FRAME);
    eachFrame?.();
  }
}

test('walking covers ground at walking speed', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  walk(body, { z: 1 }, 1);
  expect(body.z - SPAWN.z).toBeCloseTo(WALK_SPEED, 0);
  expect(body.grounded).toBe(true);
});

test('the campfire is solid', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  walk(body, { z: -1 }, 3, () => {
    expect(Math.hypot(body.x - CAMPFIRE.x, body.z - CAMPFIRE.z)).toBeGreaterThan(0.95);
  });
});

test('a jump comes back down', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  const ground = body.y;
  let highest = 0;
  step(body, { ...still, jump: true }, FRAME);
  walk(body, {}, 1.5, () => (highest = Math.max(highest, body.y - ground)));
  expect(highest).toBeGreaterThan(0.8);
  expect(body.y).toBeCloseTo(ground);
  expect(body.grounded).toBe(true);
});

test('a jump keeps the speed it began with, whatever happens to the run key', () => {
  const jumpLength = (run: boolean, runInAir: boolean) => {
    const body = bodyAt(SPAWN.x - 2, SPAWN.z);
    walk(body, { x: 1, run }, 0.4);
    step(body, { ...still, x: 1, run, jump: true }, FRAME);
    const from = body.x;
    let frames = 0;
    while (!body.grounded) {
      step(body, { ...still, x: 1, run: runInAir }, FRAME);
      frames++;
    }
    return (body.x - from) / (frames * FRAME);
  };
  expect(jumpLength(false, true)).toBeCloseTo(WALK_SPEED);
  expect(jumpLength(true, false)).toBeCloseTo(RUN_SPEED);
});

test('speeding up and slowing down take a moment, but not a long one', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  const speed = () => Math.hypot(body.vx, body.vz);
  walk(body, { x: 1, run: true }, 0.05);
  expect(speed()).toBeGreaterThan(1);
  expect(speed()).toBeLessThan(RUN_SPEED * 0.6);
  walk(body, { x: 1, run: true }, 0.15);
  expect(speed()).toBeCloseTo(RUN_SPEED);
  const from = body.x;
  walk(body, {}, 0.25);
  expect(speed()).toBe(0);
  expect(body.x - from).toBeGreaterThan(0.2);
  expect(body.x - from).toBeLessThan(0.8);
});

test('nobody speeds up to a run in the air', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  step(body, { ...still, x: 1, run: true, jump: true }, FRAME);
  walk(body, { x: 1, run: true }, 0.4);
  expect(body.grounded).toBe(false);
  expect(Math.hypot(body.vx, body.vz)).toBeCloseTo(WALK_SPEED);
});

test('the dock can be walked onto from the beach, and its end stops nobody from standing there', () => {
  const body = bodyAt(0, DOCK.minZ - 3);
  walk(body, { z: 1, run: true }, 6);
  expect(body.y).toBeCloseTo(DOCK.top);
  expect(body.z).toBeGreaterThan(DOCK.maxZ - 1);
  expect(body.z).toBeLessThanOrEqual(DOCK.maxZ);
});

test('running in any direction from anywhere never ends in deep water, a prop or a place the server refuses', () => {
  for (let angle = 0; angle < Math.PI * 2; angle += 0.1) {
    const body = bodyAt(SPAWN.x, SPAWN.z);
    const input = { x: Math.cos(angle), z: Math.sin(angle), run: true };
    walk(body, input, 14, () => {
      expect(floorHeight(body.x, body.z)).toBeGreaterThanOrEqual(-WADE_DEPTH);
      expect(isReachable(body.x, body.y, body.z)).toBe(true);
    });
    // Tents are there to walk into
    for (const prop of PROPS.filter(({ kind }) => kind !== 'tent')) {
      expect(Math.hypot(body.x - prop.x, body.z - prop.z)).toBeGreaterThan(prop.radius * 0.9);
    }
  }
});

test('the server refuses the sea and the sky', () => {
  const ground = floorHeight(SPAWN.x, SPAWN.z);
  expect(isReachable(SPAWN.x, ground, SPAWN.z)).toBe(true);
  expect(isReachable(SPAWN.x, ground + 5, SPAWN.z)).toBe(false);
  expect(isReachable(SPAWN.x, ground - 1, SPAWN.z)).toBe(false);
  expect(isReachable(60, 0, 0)).toBe(false);
});

test('running is within the budget, teleporting is not', () => {
  const budget = new DistanceBudget(0);
  for (let time = 100; time <= 60_000; time += 100) expect(budget.spend(RUN_SPEED * 0.1, time)).toBe(true);
  expect(budget.spend(30, 60_100)).toBe(false);
  // Twice as fast works only until the savings are gone
  const fast = Array.from({ length: 100 }, (_, i) => budget.spend(RUN_SPEED * 0.2, 60_200 + i * 100));
  expect(fast.at(-1) && fast.at(-2)).toBe(false);
});
