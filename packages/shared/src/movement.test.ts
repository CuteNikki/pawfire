import { expect, test } from 'bun:test';

import {
  DistanceBudget,
  FLOAT_DEPTH,
  isReachable,
  RUN_SPEED,
  STANDING,
  step,
  WALK_SPEED,
  type Body,
  type MoveInput,
} from './movement';
import {
  CAMPFIRE,
  DOCK,
  floorHeight,
  isBlocked,
  isDeep,
  isOverDock,
  PROPS,
  SEA_END,
  shoreNear,
  SPAWN,
  terrainHeight,
  WADE_DEPTH,
} from './world';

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

test('the dock can be walked onto from the beach, and off its end into the sea', () => {
  const body = bodyAt(0, DOCK.minZ - 3);
  while (body.z < DOCK.maxZ - 0.2) step(body, { ...still, z: 1, run: true }, FRAME);
  expect(body.y).toBeCloseTo(DOCK.top);
  walk(body, { z: 1, run: true }, 0.8);
  expect(isDeep(body.x, body.z)).toBe(true);
  expect(body.y).toBeLessThan(-WADE_DEPTH);
});

test('the beach goes on into shallows to wade in, slower with every step, and then drops off', () => {
  // Away from the dock
  for (const angle of [0, 1, 2.6, 4, 5.5]) {
    const [dx, dz] = [Math.cos(angle), Math.sin(angle)];
    const heights = Array.from({ length: 300 }, (_, i) => terrainHeight(dx * (36 + i / 10), dz * (36 + i / 10)));
    const width = (from: number, to: number) => heights.filter((y) => y < -from && y >= -to).length / 10;
    // Up to the chin, for a few metres
    expect(width(0.3, WADE_DEPTH)).toBeGreaterThan(2.5);
    // And over a cat's head within a metre
    expect(width(WADE_DEPTH, 1.4)).toBeLessThan(1);
  }
  const body = bodyAt(40, 0);
  walk(body, { x: 1 }, 0.3);
  while (body.y > -0.55) step(body, { ...still, x: 1 }, FRAME);
  expect(body.grounded).toBe(true);
  expect(body.vx).toBeLessThan(WALK_SPEED * 0.65);
  expect(body.vx).toBeGreaterThan(WALK_SPEED * 0.5);
});

test('a floatie carries its wearer from the beach or the dock to the end of the sea, and back', () => {
  const swim = (body: Body, input: Partial<MoveInput>, seconds: number) =>
    walk(body, { ...input, floats: true }, seconds, () => {
      expect(body.y).toBeGreaterThanOrEqual(-FLOAT_DEPTH);
      expect(isReachable(body.x, body.y, body.z)).toBe(true);
    });
  const body = bodyAt(38, 0);
  swim(body, { x: 1 }, 20);
  expect(Math.hypot(body.x, body.z)).toBeGreaterThan(SEA_END - 0.5);
  expect(Math.hypot(body.x, body.z)).toBeLessThanOrEqual(SEA_END);
  expect(body.y).toBe(-FLOAT_DEPTH);
  // Nobody jumps off the water
  swim(body, { jump: true }, 0.5);
  expect(body.y).toBe(-FLOAT_DEPTH);
  swim(body, { x: -1 }, 20);
  expect(body.y).toBeGreaterThan(0.5);

  const diver = bodyAt(0, DOCK.maxZ - 1);
  swim(diver, { z: 1, run: true }, 1.5);
  expect(diver.z).toBeGreaterThan(DOCK.maxZ);
  expect(diver.y).toBe(-FLOAT_DEPTH);
});

test('whoever goes under washes up on dry, free sand', () => {
  for (let angle = 0; angle < Math.PI * 2; angle += 0.05) {
    for (const distance of [50, 58, SEA_END]) {
      const [x, z] = [Math.cos(angle) * distance, Math.sin(angle) * distance];
      const shore = shoreNear(x, z);
      expect(terrainHeight(shore.x, shore.z)).toBeGreaterThan(0.3);
      expect(terrainHeight(shore.x, shore.z)).toBeLessThan(1);
      expect(isBlocked(shore.x, shore.z) || isOverDock(shore.x, shore.z)).toBe(false);
      expect(Math.hypot(shore.x - x, shore.z - z)).toBeLessThan(distance - 30);
    }
  }
});

test('running in any direction ends in the sea, never in a prop or a place the server refuses', () => {
  for (let angle = 0; angle < Math.PI * 2; angle += 0.1) {
    const body = bodyAt(SPAWN.x, SPAWN.z);
    const input = { x: Math.cos(angle), z: Math.sin(angle), run: true, jump: false };
    for (let time = 0; time < 20 && !isDeep(body.x, body.z); time += FRAME) {
      step(body, input, FRAME);
      expect(isReachable(body.x, body.y, body.z)).toBe(true);
    }
    // Tents are there to walk into
    for (const prop of PROPS.filter(({ kind }) => kind !== 'tent')) {
      expect(Math.hypot(body.x - prop.x, body.z - prop.z)).toBeGreaterThan(prop.radius * 0.9);
    }
  }
});

test('the server refuses the open sea, the sky and the underground', () => {
  const ground = floorHeight(SPAWN.x, SPAWN.z);
  expect(isReachable(SPAWN.x, ground, SPAWN.z)).toBe(true);
  expect(isReachable(SPAWN.x, ground + 5, SPAWN.z)).toBe(false);
  expect(isReachable(SPAWN.x, ground - 1, SPAWN.z)).toBe(false);
  expect(isReachable(SEA_END + 1, 0, 0)).toBe(false);
  expect(isReachable(60, -4, 0)).toBe(false);
});

test('running is within the budget, teleporting is not', () => {
  const budget = new DistanceBudget(0);
  for (let time = 100; time <= 60_000; time += 100) expect(budget.spend(RUN_SPEED * 0.1, time)).toBe(true);
  expect(budget.spend(30, 60_100)).toBe(false);
  // Twice as fast works only until the savings are gone
  const fast = Array.from({ length: 100 }, (_, i) => budget.spend(RUN_SPEED * 0.2, 60_200 + i * 100));
  expect(fast.at(-1) && fast.at(-2)).toBe(false);
});
