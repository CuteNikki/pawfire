import { expect, test } from 'bun:test';

import { CATCH_INFO, CATCHES, pickCatch } from './fish';
import { createRandom } from './random';

test('everything bites sooner or later, common ones more often, and in a size that fits', () => {
  const random = createRandom(3);
  const counts = new Map(CATCHES.map((kind) => [kind, 0]));
  for (let i = 0; i < 5000; i++) {
    const { kind, size } = pickCatch(random);
    counts.set(kind, (counts.get(kind) ?? 0) + 1);
    const [min, max] = CATCH_INFO[kind].size;
    expect(size).toBeGreaterThanOrEqual(min);
    expect(size).toBeLessThanOrEqual(max);
  }
  for (const count of counts.values()) expect(count).toBeGreaterThan(20);
  expect(counts.get('minnow')).toBeGreaterThan((counts.get('tuna') ?? 0) * 3);
});
