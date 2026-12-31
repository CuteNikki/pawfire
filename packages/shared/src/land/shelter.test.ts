import { describe, expect, test } from 'bun:test';

import { createRandom } from '../math/random';
import { isReachable, STANDING, step, type Body } from '../play/movement';
import { Land } from './land';
import { beside } from './props';
import { HUT, PLANKS, SHELTER_KINDS, shelterKind, SHELTERS, type ShelterKind } from './shelters';
import { hasRoofAbove, isUnderRoof, surfaceAt } from './surfaces';

const FRAME = 1 / 60;
const lands = [
  ...[2, 7].map((seed) => new Land({ size: 'huge', seed })),
  ...[2, 7].map((seed) => new Land({ size: 'large', seed })),
  ...[2, 7].map((seed) => new Land({ size: 'small', seed })),
  ...[1, 5, 12, 33].map((seed) => new Land({ size: 'medium', seed })),
];
const all = lands.flatMap((land) =>
  land.props.filter(({ kind }) => kind === 'shelter').map((shelter) => ({ land, shelter })),
);
const those = (...kinds: ShelterKind[]) => all.filter(({ shelter }) => kinds.includes(shelterKind(shelter.shape)));

describe('shelters', () => {
  test('are on every island, one of them close to the fire', () => {
    for (const land of lands) {
      const away = land.props.filter(({ kind }) => kind === 'shelter').map(({ x, z }) => Math.hypot(x, z));
      expect(away.length).toBeGreaterThanOrEqual(2);
      expect(Math.min(...away)).toBeLessThan(land.clearing + 8);
    }
  });

  test('come in every kind', () => {
    expect(new Set(all.map(({ shelter }) => shelterKind(shelter.shape)))).toEqual(new Set(SHELTER_KINDS));
  });

  test('can be walked into from the front, and the bench in the way hopped onto', () => {
    for (const { land, shelter } of those('hut')) {
      const start = beside(shelter, shelter.rotation, 2.6);
      const body: Body = { ...start, y: land.floorHeight(start.x, start.z), ...STANDING };
      const [x, z] = [-Math.sin(shelter.rotation), -Math.cos(shelter.rotation)];
      for (let time = 0; time < 2; time += FRAME) {
        step(land, body, { x, z, run: false, jump: false }, FRAME);
        expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
      }
      expect(body.y).toBeCloseTo(shelter.y + PLANKS.floor);
      // And not over its back, even by those who keep going
      for (let i = 0; i < 90; i++) step(land, body, { x, z, run: true, jump: i === 0 }, FRAME);
      expect(body.y).toBeCloseTo(shelter.y + HUT.bench.height);
    }
  });

  test('all of their step is above the ground, and low enough to walk up', () => {
    for (const { land, shelter } of those('hut', 'long', 'round')) {
      const { step: edge, floor } = SHELTERS[shelterKind(shelter.shape)];
      if (!edge) throw new Error('There is no step');
      for (let turn = 0; turn < Math.PI * 2; turn += 0.1) {
        const [x, z] = [Math.sin(turn), Math.cos(turn)];
        const out = floor?.round ? edge.half : Math.min(edge.half / Math.abs(x), edge.depth / Math.abs(z));
        const at = beside(shelter, shelter.rotation, z * out, x * out);
        const up = shelter.y + PLANKS.step - land.terrainHeight(at.x, at.z);
        expect(up).toBeGreaterThan(0.03);
        expect(up).toBeLessThan(0.1);
      }
    }
  });

  test('nobody gets through a post, or jumps through the roof', () => {
    for (const { land, shelter } of all) {
      const { rounds, roof } = SHELTERS[shelterKind(shelter.shape)];
      const post = rounds.find(({ height, x }) => height === undefined && x >= 0)!;
      const at = beside(shelter, shelter.rotation, post.z, post.x);
      const from = beside(shelter, shelter.rotation, post.z + post.radius + 0.7, post.x);
      const body: Body = { ...from, y: land.floorHeight(from.x, from.z), ...STANDING };
      const way = { x: -Math.sin(shelter.rotation), z: -Math.cos(shelter.rotation) };
      for (let time = 0; time < 1; time += FRAME) {
        step(land, body, { ...way, run: false, jump: false }, FRAME);
        expect(Math.hypot(body.x - at.x, body.z - at.z)).toBeGreaterThan(post.radius);
      }

      const under = beside(shelter, shelter.rotation, 0.95, 0.5);
      const jumper: Body = { ...under, y: shelter.y + PLANKS.floor, ...STANDING };
      let highest = 0;
      for (let i = 0; i < 120; i++) {
        step(land, jumper, { x: 0, z: 0, run: false, jump: true }, FRAME);
        highest = Math.max(highest, jumper.y - shelter.y);
      }
      expect(highest).toBeGreaterThan(0.5);
      expect(highest).toBeLessThan(roof.ridge - 1);
      expect(isUnderRoof(land, jumper.x, jumper.z)).toBe(true);
      expect(hasRoofAbove(land, jumper)).toBe(true);
      // On top of it, they're out in the rain
      const top = surfaceAt(land, jumper.x, jumper.z, shelter.y + 9, 0).height;
      expect(top).toBeGreaterThan(shelter.y + roof.eaves);
      expect(hasRoofAbove(land, { ...jumper, y: top })).toBe(false);
    }
  });

  test('whoever runs around in one never ends up below its floor, or stuck', () => {
    const random = createRandom(4);
    for (const { land, shelter } of all) {
      const start = beside(shelter, shelter.rotation, 3.2);
      const body: Body = { ...start, y: land.floorHeight(start.x, start.z), ...STANDING };
      let moved = 0;
      for (let i = 0; i < 40; i++) {
        // Always back to somewhere in it
        const to = beside(shelter, random() * 7, random() * 1.8);
        const before = { x: body.x, z: body.z };
        for (let k = 0; k < 24; k++) {
          const [dx, dz] = [to.x - body.x, to.z - body.z];
          const far = Math.hypot(dx, dz) || 1;
          step(land, body, { x: dx / far, z: dz / far, run: i % 2 > 0, jump: i % 3 === 0 && k === 0 }, FRAME);
          expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
          const below = surfaceAt(land, body.x, body.z, body.y + 0.3, 0).height;
          if (body.grounded) expect(body.y).toBeGreaterThan(below - 0.21);
        }
        moved += Math.hypot(body.x - before.x, body.z - before.z);
      }
      expect(moved).toBeGreaterThan(8);
    }
  });

  test('nobody trembles in one, not even between a table and a bench', () => {
    const random = createRandom(6);
    for (const { land, shelter } of all) {
      for (let i = 0; i < 60; i++) {
        const at = beside(shelter, random() * 7, Math.sqrt(random()) * 3);
        const way = random() * 7;
        // Half of them just stand there, and the others keep walking into things
        const input = i % 2 ? { x: 0, z: 0 } : { x: Math.sin(way), z: Math.cos(way) };
        const body: Body = { ...at, y: shelter.y + PLANKS.floor, ...STANDING };
        for (let k = 0; k < 60; k++) step(land, body, { ...input, run: false, jump: false }, FRAME);
        const from = { x: body.x, z: body.z };
        let walked = 0;
        for (let k = 0; k < 30; k++) {
          const { x, z } = body;
          step(land, body, { ...input, run: false, jump: false }, FRAME);
          walked += Math.hypot(body.x - x, body.z - z);
        }
        expect(walked).toBeLessThan(Math.hypot(body.x - from.x, body.z - from.z) * 2 + 0.05);
      }
    }
  });
});
