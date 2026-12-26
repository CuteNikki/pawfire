import { afterAll, expect, test } from 'bun:test';

import { EVERYONES_CAMP, Extras, landOf, type LandSeed, type Prop } from '@campfire/shared';

import { openSky, overTrees, waysAround } from './flyways';
import { land, moveTo } from './here';

const LANDS: LandSeed[] = [landOf(EVERYONES_CAMP), { size: 'small', seed: 3 }, { size: 'medium', seed: 42 }];
const WIDE = 0.45;
const AWAYS = [9, 11, 13, 15];
const roofs = () => land.props.filter(({ kind }) => kind === 'tent' || kind === 'shelter');
const trunks = (more: readonly Prop[]) =>
  [...land.props, ...more].filter(({ kind }) => kind === 'pine' || kind === 'grinningTree');
const turns = Array.from({ length: 1440 }, (_, i) => (i / 1440) * Math.PI * 2);

afterAll(() => moveTo(landOf(EVERYONES_CAMP)));

test('ways around the camp lead around trees and over tents', () => {
  for (const seed of LANDS) {
    moveTo(seed);
    const props = new Extras(land).in('halloween');
    const ways = waysAround(AWAYS, WIDE, props);
    expect(ways.length).toBe(AWAYS.length);
    for (const way of ways) {
      for (const turn of turns) {
        const { x, z, lowest } = way(turn);
        const away = (prop: Prop) => Math.hypot(prop.x - x, prop.z - z);
        for (const tree of trunks(props)) expect(away(tree)).toBeGreaterThan(1.4 * tree.scale);
        // The ridge of a tent, or more
        for (const roof of roofs()) if (away(roof) < 1.7) expect(lowest).toBeGreaterThan(roof.y + 2.2 * roof.scale);
      }
    }
  }
});

test('they have no jumps in them, not even where they start', () => {
  moveTo(LANDS[0] as LandSeed);
  for (const way of waysAround(AWAYS, WIDE, [])) {
    turns.forEach((turn, i) => {
      const [here, next] = [way(turn), way(turns[i + 1] ?? 0)];
      expect(Math.hypot(here.x - next.x, here.z - next.z)).toBeLessThan(0.35);
      expect(Math.abs(here.lowest - next.lowest)).toBeLessThan(0.35);
    });
  }
});

test('the sky is only open where no roof and no tree is, and high enough above those', () => {
  for (const seed of LANDS) {
    moveTo(seed);
    const [isOpen, lowest] = [openSky(30, 0.5), overTrees(30, 0.5)];
    for (const { x, z } of roofs().filter((roof) => Math.hypot(roof.x, roof.z) < 30)) expect(isOpen(x, z)).toBe(false);
    for (const { x, y, z, scale } of trunks([]).filter((tree) => Math.hypot(tree.x, tree.z) < 30)) {
      expect(isOpen(x, z)).toBe(false);
      expect(lowest(x, z)).toBeGreaterThan(y + 6 * scale);
    }
  }
});
