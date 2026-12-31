import { expect, test } from 'bun:test';

import { DOCK } from '../land/deck';
import { CAMPFIRE, Land, SEA_REACH, WADE_DEPTH } from '../land/land';
import { beside } from '../land/props';
import { HIGHEST_TOP, topOf } from '../land/surfaces';
import {
  DistanceBudget,
  FLOAT_DEPTH,
  isReachable,
  JUMP_HEIGHT,
  RUN_SPEED,
  STANDING,
  step,
  WALK_SPEED,
  type Body,
  type MoveInput,
} from './movement';

const FRAME = 1 / 60;
const land = new Land({ size: 'medium', seed: 5 });
const { spawn: SPAWN, props: PROPS } = land;
const dock = land.decks[0] ?? { x: 0, z: 0, rotation: 0, length: 0 };
/** Along the dock, and out into the sea. */
const out = { x: Math.sin(dock.rotation), z: Math.cos(dock.rotation) };
const alongDock = (body: Body) => (body.x - dock.x) * out.x + (body.z - dock.z) * out.z;
const still: MoveInput = { x: 0, z: 0, run: false, jump: false };

function bodyAt(x: number, z: number): Body {
  return { x, z, y: land.floorHeight(x, z), ...STANDING };
}

function walk(body: Body, input: Partial<MoveInput>, seconds: number, eachFrame?: () => void) {
  for (let time = 0; time < seconds; time += FRAME) {
    step(land, body, { ...still, ...input }, FRAME);
    eachFrame?.();
  }
}

test('walking covers ground at walking speed', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  walk(body, { x: Math.sin(land.heading), z: Math.cos(land.heading) }, 1);
  expect(Math.hypot(body.x - SPAWN.x, body.z - SPAWN.z)).toBeCloseTo(WALK_SPEED, 0);
  expect(body.grounded).toBe(true);
});

test('the campfire is solid', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  const away = Math.hypot(SPAWN.x, SPAWN.z);
  walk(body, { x: -SPAWN.x / away, z: -SPAWN.z / away }, 3, () => {
    expect(Math.hypot(body.x - CAMPFIRE.x, body.z - CAMPFIRE.z)).toBeGreaterThan(0.95);
  });
});

test('a jump comes back down', () => {
  const body = bodyAt(SPAWN.x, SPAWN.z);
  const ground = body.y;
  let highest = 0;
  step(land, body, { ...still, jump: true }, FRAME);
  walk(body, {}, 1.5, () => (highest = Math.max(highest, body.y - ground)));
  expect(highest).toBeGreaterThan(0.8);
  expect(body.y).toBeCloseTo(ground);
  expect(body.grounded).toBe(true);
});

test('a jump keeps the speed it began with, whatever happens to the run key', () => {
  const jumpLength = (run: boolean, runInAir: boolean) => {
    const body = bodyAt(SPAWN.x - 2, SPAWN.z);
    walk(body, { x: 1, run }, 0.4);
    step(land, body, { ...still, x: 1, run, jump: true }, FRAME);
    const from = body.x;
    let frames = 0;
    while (!body.grounded) {
      step(land, body, { ...still, x: 1, run: runInAir }, FRAME);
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
  step(land, body, { ...still, x: 1, run: true, jump: true }, FRAME);
  walk(body, { x: 1, run: true }, 0.4);
  expect(body.grounded).toBe(false);
  expect(Math.hypot(body.vx, body.vz)).toBeCloseTo(WALK_SPEED);
});

test('the dock can be walked onto from the beach, and off its end into the sea', () => {
  const start = beside(dock, dock.rotation, -3);
  const body = bodyAt(start.x, start.z);
  for (let i = 0; i < 600 && alongDock(body) < dock.length - 0.2; i++)
    step(land, body, { ...still, ...out, run: true }, FRAME);
  expect(alongDock(body)).toBeGreaterThan(dock.length - 0.3);
  expect(body.y).toBeCloseTo(DOCK.top);
  walk(body, { ...out, run: true }, 0.8);
  expect(land.isDeep(body.x, body.z)).toBe(true);
  expect(body.y).toBeLessThan(-WADE_DEPTH);
});

test('nobody gets onto the dock from below it, but over its edge from beside it', () => {
  // Where it's deep enough to stand under it
  let along = 0;
  const under = () => beside(dock, dock.rotation, along);
  while (land.terrainHeight(under().x, under().z) > -0.45) along += 0.1;
  const { x, z } = under();
  const body: Body = { x, z, y: land.terrainHeight(x, z), ...STANDING };
  step(land, body, { ...still, jump: true }, FRAME);
  let highest = body.y;
  walk(body, {}, 1, () => (highest = Math.max(highest, body.y)));
  expect(highest).toBeLessThan(DOCK.top - 1);

  const next = beside(dock, dock.rotation, along, DOCK.half + 0.7);
  const jumper: Body = { ...next, y: land.terrainHeight(next.x, next.z), ...STANDING };
  const way = { x: -Math.cos(dock.rotation), z: Math.sin(dock.rotation) };
  step(land, jumper, { ...still, ...way, jump: true }, FRAME);
  let last = jumper.y;
  walk(jumper, way, 1, () => {
    // Never up in a flash
    expect(jumper.y - last).toBeLessThan(0.25);
    last = jumper.y;
  });
  expect(jumper.y).toBeCloseTo(DOCK.top);
});

test('a floatie carries someone under the dock and out on the other side', () => {
  const start = beside(dock, dock.rotation, 14, -4);
  const body: Body = { ...start, y: -FLOAT_DEPTH, ...STANDING };
  const way = { x: Math.cos(dock.rotation), z: -Math.sin(dock.rotation) };
  walk(body, { ...way, floats: true }, 3, () => {
    expect(body.y).toBeCloseTo(-FLOAT_DEPTH);
    expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
  });
  expect((body.x - dock.x) * way.x + (body.z - dock.z) * way.z).toBeGreaterThan(3);
});

test('players get close to logs with their feet, and to trees with their head', () => {
  const log = PROPS.find(({ kind }) => kind === 'log')!;
  const start = beside(log, log.rotation, 2);
  const body = bodyAt(start.x, start.z);
  walk(body, { x: -Math.sin(log.rotation), z: -Math.cos(log.rotation) }, 1.5);
  const away = Math.hypot(body.x - log.x, body.z - log.z);
  expect(away).toBeGreaterThan(0.3);
  expect(away).toBeLessThan(0.45);
});

test('the beach goes on into shallows to wade in, slower with every step, and then drops off', () => {
  // Next to the dock
  const start = beside(dock, dock.rotation, -4, 6);
  const heights = Array.from({ length: 300 }, (_, i) => {
    const { x, z } = beside(start, dock.rotation, i / 10);
    return land.terrainHeight(x, z);
  });
  const width = (from: number, to: number) => heights.filter((y) => y < -from && y >= -to).length / 10;
  // Up to the chin, for a few metres
  expect(width(0.3, WADE_DEPTH)).toBeGreaterThan(1.8);
  // And over a cat's head within a metre or so
  expect(width(WADE_DEPTH, 1.4)).toBeLessThan(1.5);
  const body = bodyAt(start.x, start.z);
  for (let i = 0; i < 600 && body.y > -0.55; i++) step(land, body, { ...still, ...out }, FRAME);
  expect(body.y).toBeLessThanOrEqual(-0.55);
  expect(body.grounded).toBe(true);
  const speed = Math.hypot(body.vx, body.vz);
  expect(speed).toBeLessThan(WALK_SPEED * 0.65);
  expect(speed).toBeGreaterThan(WALK_SPEED * 0.5);
});

test('whoever swims against the end of the sea at an angle goes along it, without a stop or a zigzag', () => {
  for (const island of [land, new Land({ size: 'huge', seed: 153 }), new Land({ size: 'small', seed: 7 })]) {
    for (let i = 0; i < 24; i++) {
      const angle = (i * Math.PI) / 12 + 0.05;
      const out = { x: Math.cos(angle), z: Math.sin(angle) };
      let far = island.half * 0.5;
      while (!island.isTooFar(out.x * (far + 1), out.z * (far + 1))) far += 0.5;
      const way = angle + (i % 2 ? 0.9 : -0.9);
      const input = { ...still, x: Math.cos(way), z: Math.sin(way), floats: true };
      const body: Body = { x: out.x * far, y: -FLOAT_DEPTH, z: out.z * far, ...STANDING };
      for (let frame = 0; frame < 300; frame++) {
        const last = { ...body };
        step(island, body, input, FRAME);
        const now = island.outAtSea(body.x, body.z);
        // Further out than that, a rounded spot could be one that the server doesn't believe
        expect(now).toBeLessThan(SEA_REACH - 0.005);
        if (frame < 120 || !island.isTooFar(last.x + input.x * 0.1, last.z + input.z * 0.1)) continue;
        expect(Math.abs(now - island.outAtSea(last.x, last.z))).toBeLessThan(0.002);
        expect(Math.hypot(body.x - last.x, body.z - last.z)).toBeGreaterThan(0.005);
      }
    }
  }
});

test('whoever is up to their chin in water gets ashore over its steep edge, however short a frame is', () => {
  const ways = [
    { x: 1, z: 0 },
    { x: -1, z: 0 },
    { x: 0, z: 1 },
    { x: 0, z: -1 },
  ];
  for (const island of [land, new Land({ size: 'huge', seed: 153 }), new Land({ size: 'small', seed: 7 })]) {
    let tried = 0;
    for (let i = 0; tried < 60; i++) {
      // Somewhere a little too deep to stand, with ground to stand on ahead
      const way = ways[i % 4]!;
      const across = ((i * 7.3) % (island.half * 2)) - island.half;
      const at = (along: number) => ({ x: way.x * along || across, z: way.z * along || across });
      let along = -island.half;
      const height = () => island.terrainHeight(at(along).x, at(along).z);
      while (along < 0 && height() < -0.645) along += 0.01;
      if (along >= 0 || height() > -0.6 || island.deckAt(at(along).x, at(along).z)) continue;
      const start = at(along);
      if (island.near(start.x, start.z).length) continue;
      tried++;
      for (const rate of [30, 60, 144, 360]) {
        const body: Body = { ...start, y: height(), ...STANDING };
        for (let time = 0; time < 1; time += 1 / rate) step(island, body, { ...still, ...way }, 1 / rate);
        expect(Math.hypot(body.x - start.x, body.z - start.z)).toBeGreaterThan(0.8);
      }
    }
  }
});

test('a floatie carries its wearer from the beach or the dock to the end of the sea, and back', () => {
  const swim = (body: Body, input: Partial<MoveInput>, seconds: number) =>
    walk(body, { ...input, floats: true }, seconds, () => {
      expect(body.y).toBeGreaterThanOrEqual(-FLOAT_DEPTH);
      expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
    });
  const start = beside(dock, dock.rotation, 0, -6);
  const body = bodyAt(start.x, start.z);
  for (let i = 0; i < 60 && land.outAtSea(body.x, body.z) < SEA_REACH - 0.5; i++) swim(body, out, 1);
  swim(body, out, 0.5);
  expect(land.outAtSea(body.x, body.z)).toBeGreaterThan(SEA_REACH - 0.6);
  expect(land.outAtSea(body.x, body.z)).toBeLessThanOrEqual(SEA_REACH);
  expect(body.y).toBe(-FLOAT_DEPTH);
  // Nobody jumps off the water
  swim(body, { jump: true }, 0.5);
  expect(body.y).toBe(-FLOAT_DEPTH);
  for (let i = 0; i < 60 && body.y < 0.5; i++) swim(body, { x: -out.x, z: -out.z }, 1);
  expect(body.y).toBeGreaterThan(0.5);

  const end = beside(dock, dock.rotation, dock.length - 1);
  const diver = bodyAt(end.x, end.z);
  swim(diver, { ...out, run: true }, 1.5);
  expect(alongDock(diver)).toBeGreaterThan(dock.length);
  expect(diver.y).toBe(-FLOAT_DEPTH);
});

test('whoever goes under washes up on dry, free sand that they get home from', () => {
  for (const island of [land, new Land({ size: 'medium', seed: 21 }), new Land({ size: 'huge', seed: 4 })]) {
    let tried = 0;
    for (let x = -island.half; x < island.half; x += 5.3) {
      for (let z = -island.half; z < island.half; z += 5.3) {
        if (!island.isDeep(x, z) || island.isTooFar(x, z)) continue;
        tried++;
        const shore = island.shoreNear(x, z);
        const height = island.terrainHeight(shore.x, shore.z);
        expect(height).toBeGreaterThan(0.3);
        expect(height).toBeLessThan(1.4);
        expect(island.isBlocked(shore.x, shore.z) || island.deckAt(shore.x, shore.z) !== null).toBe(false);
        expect(island.isHome(shore)).toBe(true);
      }
    }
    expect(tried).toBeGreaterThan(200);
  }
});

test('running in any direction never ends in a prop or a place the server refuses', () => {
  for (let angle = 0; angle < Math.PI * 2; angle += 0.1) {
    const body = bodyAt(SPAWN.x, SPAWN.z);
    const input = { x: Math.cos(angle), z: Math.sin(angle), run: true, jump: false };
    for (let time = 0; time < 25 && !land.isDeep(body.x, body.z, body.y); time += FRAME) {
      step(land, body, input, FRAME);
      expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
    }
    // Tents and shelters are there to walk into, and bridges to walk on
    for (const prop of PROPS.filter(({ kind }) => !['tent', 'shelter', 'rail'].includes(kind))) {
      // On top of something is fine, but nobody gets onto the logs around the fire without a jump. On a slope they do from further up.
      const top = topOf(prop, body.x, body.z);
      const isFlat = prop.kind === 'log' && Math.hypot(prop.x, prop.z) < land.clearing;
      if (top !== null && !isFlat && top <= body.y) continue;
      // Logs are long and thin, so someone beside one may be close to its middle
      if (prop.kind === 'log') expect(top).toBeNull();
      else expect(Math.hypot(body.x - prop.x, body.z - prop.z)).toBeGreaterThan(prop.radius * 0.9);
    }
  }
});

test('the server refuses the open sea, the sky and the underground', () => {
  const ground = land.floorHeight(SPAWN.x, SPAWN.z);
  expect(isReachable(land, SPAWN.x, ground, SPAWN.z)).toBe(true);
  expect(isReachable(land, SPAWN.x, ground + JUMP_HEIGHT + HIGHEST_TOP + 1, SPAWN.z)).toBe(false);
  expect(isReachable(land, SPAWN.x, ground - 1, SPAWN.z)).toBe(false);
  const far = beside(dock, dock.rotation, dock.length + land.half);
  expect(isReachable(land, far.x, 0, far.z)).toBe(false);
  const near = beside(dock, dock.rotation, dock.length + 3);
  expect(isReachable(land, near.x, 0, near.z)).toBe(true);
  expect(isReachable(land, near.x, -4, near.z)).toBe(false);
});

test('running is within the budget, teleporting is not', () => {
  const budget = new DistanceBudget(0);
  for (let time = 100; time <= 60_000; time += 100) expect(budget.spend(RUN_SPEED * 0.1, time)).toBe(true);
  expect(budget.spend(30, 60_100)).toBe(false);
  // Twice as fast works only until the savings are gone
  const fast = Array.from({ length: 100 }, (_, i) => budget.spend(RUN_SPEED * 0.2, 60_200 + i * 100));
  expect(fast.at(-1) && fast.at(-2)).toBe(false);
});
