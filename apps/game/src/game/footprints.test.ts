import { expect, test } from 'bun:test';

import { beside, PROP_KINDS, topOf } from '@campfire/shared';

import { Footprints } from './footprints';
import { land, moveTo } from './here';

moveTo({ size: 'medium', seed: 5 });

test('feet leave prints on the ground, but not on the ground below what someone stands on', () => {
  const prints = new Footprints();
  for (const prop of land.props) {
    if (!PROP_KINDS[prop.kind].floor) continue;
    for (let i = 0; i < 24; i++) {
      const { x, z } = beside(prop, 0, i * 0.1);
      const top = topOf(prop, x, z);
      // What is this low lies in the snow
      if (top === null || top < land.terrainHeight(x, z) + 0.15) continue;
      prints.leave({ x, y: top, z, yaw: 0 }, 'snow', 0);
    }
  }
  expect(prints.mesh.count).toBe(0);
  const [x, z] = [0, 4];
  prints.leave({ x, y: land.terrainHeight(x, z), z, yaw: 0 }, 'snow', 0);
  expect(prints.mesh.count).toBe(2);
  prints.dispose();
});
