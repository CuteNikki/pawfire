import { describe, expect, test } from 'bun:test';

import { Land } from './land';
import { isReachable, STANDING, step, type Body } from './movement';
import { beside } from './props';
import { isUnderRoof, SHELTER } from './surfaces';

const FRAME = 1 / 60;
const lands = [new Land({ kind: 'hub', seed: 2 }), ...[1, 5, 33].map((seed) => new Land({ kind: 'camp', seed }))];
const shelters = lands.flatMap((land) =>
  land.props.filter(({ kind }) => kind === 'shelter').map((shelter) => ({ land, shelter })),
);

describe('shelters', () => {
  test('are on every island, one of them close to the fire', () => {
    for (const land of lands) {
      const away = land.props.filter(({ kind }) => kind === 'shelter').map(({ x, z }) => Math.hypot(x, z));
      expect(away.length).toBeGreaterThanOrEqual(3);
      expect(Math.min(...away)).toBeLessThan(land.clearing + 8);
    }
  });

  test('can be walked into from the front, and the bench in the way hopped onto', () => {
    for (const { land, shelter } of shelters) {
      const start = beside(shelter, shelter.rotation, 2.6);
      const body: Body = { ...start, y: land.floorHeight(start.x, start.z), ...STANDING };
      const [x, z] = [-Math.sin(shelter.rotation), -Math.cos(shelter.rotation)];
      for (let time = 0; time < 2; time += FRAME) {
        step(land, body, { x, z, run: false, jump: false }, FRAME);
        expect(isReachable(land, body.x, body.y, body.z)).toBe(true);
      }
      expect(body.y).toBeCloseTo(shelter.y + SHELTER.floor.height);
      // And not over its back, even by those who keep going
      for (let i = 0; i < 90; i++) step(land, body, { x, z, run: true, jump: i === 0 }, FRAME);
      expect(body.y).toBeCloseTo(shelter.y + SHELTER.bench.height);
    }
  });

  test('nobody gets through a post, or jumps through the roof', () => {
    for (const { land, shelter } of shelters) {
      const { posts, floor } = SHELTER;
      const from = beside(shelter, shelter.rotation, 0.2, posts.x);
      const body: Body = { ...from, y: shelter.y + floor.height, ...STANDING };
      for (let time = 0; time < 1; time += FRAME)
        step(
          land,
          body,
          { x: Math.sin(shelter.rotation), z: Math.cos(shelter.rotation), run: false, jump: false },
          FRAME,
        );
      const post = beside(shelter, shelter.rotation, posts.z, posts.x);
      expect(Math.hypot(body.x - post.x, body.z - post.z)).toBeGreaterThan(posts.radius);

      const jumper: Body = { x: shelter.x, z: shelter.z, y: shelter.y + floor.height, ...STANDING };
      let highest = 0;
      for (let i = 0; i < 120; i++) {
        step(land, jumper, { x: 0, z: 0, run: false, jump: true }, FRAME);
        highest = Math.max(highest, jumper.y - shelter.y);
      }
      expect(highest).toBeGreaterThan(0.6);
      expect(highest).toBeLessThan(SHELTER.ridge - 1);
      expect(isUnderRoof(land, jumper.x, jumper.z)).toBe(true);
    }
  });
});
