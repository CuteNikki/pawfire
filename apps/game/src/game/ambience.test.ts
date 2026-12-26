import { expect, mock, test } from 'bun:test';

import type { SoundName } from '@/sound/recipes';

import type { Creatures } from './creatures';
import { land } from './here';

const volumes: Partial<Record<SoundName, number>> = {};
// The real ones only work on a page
void mock.module('@/sound/sounds', () => ({
  sounds: {
    loop: (name: SoundName) => ({ set: (volume: number) => (volumes[name] = volume), stop: () => {} }),
    play: () => {},
  },
}));
const { Ambience } = await import('./ambience');

const creatures = { areOut: true, closestBee: () => null, birdsAwake: [], gullsAwake: [] } as unknown as Creatures;
const HEAD = 1;

/** What there is to hear on a clear summer night, once it's as loud as it gets. */
function heardAt(x: number, z: number, up: number) {
  const ambience = new Ambience();
  const ears = { x, y: Math.max(0, land.terrainHeight(x, z)) + up, z, yaw: 0 };
  const weather = { rain: 0, snow: 0, wind: 0.2 } as Parameters<InstanceType<typeof Ambience>['update']>[1]['weather'];
  for (let i = 0; i < 100; i++)
    ambience.update(0.1, { ears, dark: 1, weather, nature: 'summer', lightning: null, creatures });
  const { crickets = 0, leaves = 0, waves = 0 } = volumes;
  return { crickets, leaves, waves };
}

const { x, z } = land.spawn;
/** From the spawn straight out to sea. */
const out = (far: number) => {
  let at = x;
  while (land.outAtSea(at, z) < far) at++;
  return at;
};

test('everything on the island is heard in full on the ground', () => {
  expect(heardAt(x, z, HEAD).crickets).toBe(1);
  expect(heardAt(x, z, HEAD).leaves).toBeGreaterThan(0.1);
  expect(heardAt(out(1), z, HEAD).waves).toBeGreaterThan(0.5);
});

test('it gets quieter on the way up, until nothing is left of it', () => {
  for (const at of [x, out(1), out(30)]) {
    const heights = [HEAD, 10, 20, 50].map((up) => heardAt(at, z, up));
    for (const name of ['crickets', 'leaves', 'waves'] as const) {
      const heard = heights.map((one) => one[name]);
      expect(heard).toEqual(heard.toSorted((a, b) => b - a));
      expect(heard.at(-1)).toBe(0);
    }
  }
});

test('crickets and leaves stay on the island', () => {
  expect(heardAt(out(50), z, HEAD)).toMatchObject({ crickets: 0, leaves: 0 });
  expect(heardAt(out(50), z, HEAD).waves).toBeGreaterThan(0);
});
