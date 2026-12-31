import { expect, test } from 'bun:test';

import { createRandom } from '../math/random';
import { nameOf } from './collection';
import { CATCH_INFO, CATCHES, pickCatch, STYLES } from './fish';

test('everything bites sooner or later, common ones more often, and in a size that fits', () => {
  const random = createRandom(3);
  const counts = new Map(CATCHES.map((kind) => [kind, 0]));
  const shoes = new Set<string>();
  for (let i = 0; i < 5000; i++) {
    const caught = pickCatch(random);
    const { kind, size, style } = caught;
    if (kind === 'boot') shoes.add(nameOf(caught));
    expect(style).toBeLessThan(STYLES);
    counts.set(kind, (counts.get(kind) ?? 0) + 1);
    const [min, max] = CATCH_INFO[kind].size;
    expect(size).toBeGreaterThanOrEqual(min);
    expect(size).toBeLessThanOrEqual(max);
  }
  expect([...shoes].toSorted()).toEqual(['Old boot', 'Rain boot', 'Sneaker']);
  // About 50 of each one with a chance of 1
  for (const [kind, count] of counts) expect(count).toBeGreaterThan(CATCH_INFO[kind].chance * 20);
  expect(counts.get('minnow')).toBeGreaterThan((counts.get('tuna') ?? 0) * 3);
});
