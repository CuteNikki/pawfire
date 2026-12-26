import { afterAll, beforeAll, expect, test } from 'bun:test';
import * as THREE from 'three';

import { EVERYONES_CAMP, landOf, SEASONS } from '@campfire/shared';

import { CHOSEN, isAmongLeftOut, isLeftOut } from './chosen';
import { FESTIVITIES } from './festive';
import type { Moment } from './festive/parts';
import { extras, moveTo } from './here';
import { Splashes } from './splash';

moveTo(landOf(EVERYONES_CAMP));
const before: unknown = Reflect.get(globalThis, 'document');
beforeAll(() => {
  // Pictures stay empty, as there's no page to draw them on
  Reflect.set(globalThis, 'document', { createElement: () => ({ getContext: () => null }) });
});
afterAll(() => {
  Reflect.set(globalThis, 'document', before);
  CHOSEN.particles.value = 1;
});
const NIGHT: Moment = { seconds: 0.1, now: 60_000, dark: 1, height: 600, visitors: [] };

test('only the chosen share is there', () => {
  for (const share of [0.3, 0.65, 1]) {
    CHOSEN.particles.value = share;
    const many = Array.from({ length: 4000 }, (_, i) => i);
    expect(many.filter((i) => !isAmongLeftOut(i)).length / many.length).toBeCloseTo(share, 1);
    expect(many.filter(() => !isLeftOut()).length / many.length).toBeCloseTo(share, 1);
  }
});

test('fewer particles of the seasons, too', () => {
  const particles = SEASONS.flatMap((season) => [...(FESTIVITIES[season]?.moving?.(extras.in(season)) ?? [])]).filter(
    ({ is }) => is === 'particles',
  );
  expect(particles.length).toBeGreaterThan(1);
  for (const one of particles) {
    const count = (share: number) => {
      CHOSEN.particles.value = share;
      one.update(NIGHT);
      const { root } = one;
      if (root instanceof THREE.InstancedMesh) return root.count;
      return root instanceof THREE.Points ? root.geometry.drawRange.count : 0;
    };
    const [all, few] = [count(1), count(0.3)];
    expect(all).toBeGreaterThan(0);
    expect(few / all).toBeLessThan(0.5);
  }
});

test('and fewer drops', () => {
  const inTheAir = (share: number) => {
    CHOSEN.particles.value = share;
    const splashes = new Splashes();
    splashes.spray(0, 1, 0, 200, 2);
    return (splashes as unknown as { flying: { size: number }[] }).flying.filter(({ size }) => size > 0).length;
  };
  expect(inTheAir(1)).toBe(200);
  expect(inTheAir(0.3)).toBeLessThan(100);
});
