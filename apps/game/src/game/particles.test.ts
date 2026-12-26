import { expect, test } from 'bun:test';
import { Vector3, Vector4 } from 'three';

import type { Pose } from '@campfire/shared';

import { Particles } from './particles';
import { Plants, type Loose } from './plants';

const plants = new Plants({
  time: { value: 0 },
  pushes: { value: [new Vector4()] },
  sight: { value: new Vector3() },
});
const all = [...(plants as unknown as { loose: Map<number, Loose[]> }).loose.values()].flat();

/** How loud it is when someone walks up to a plant, or nothing if there's nothing to hear. */
function walkInto({ x, y, z }: Loose) {
  let heard = 0;
  const nothing = () => {};
  const brush = (_: Pose, amount: number) => (heard = Math.max(heard, amount));
  const particles = new Particles(plants, { step: nothing, jump: nothing, land: nothing, brush });
  const cat = { steps: 0, feetTogether: false };
  for (const away of [0.5, 0]) {
    const pose = { x: x + away, y: y - 0.3, z, yaw: 0, speed: 3, grounded: true } as Pose;
    particles.update(1 / 60, new Map([['me', { pose, cat }]]), new Vector3(x, y, z));
  }
  particles.dispose();
  return heard;
}

test('bushes, flowers and reeds rustle, bushes the most', () => {
  // Some of them stand next to a bush, which is all there is to hear of those
  const quietest = (kind: Loose['kind']) => Math.min(...all.filter((plant) => plant.kind === kind).map(walkInto));
  const [bush, reed, flower] = [quietest('leaf'), quietest('reed'), quietest('petal')];
  expect(reed).toBeGreaterThan(0);
  expect(flower).toBeGreaterThan(0);
  expect(bush).toBeGreaterThan(reed);
  expect(bush).toBeGreaterThan(flower);
});
