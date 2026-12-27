import { expect, test } from 'bun:test';

import { sharedTime } from './shared-time';

test('it follows the server without ever going back', () => {
  sharedTime.follow(5_000_000, 0.016);
  expect(sharedTime.exact).toBe(5000);
  // The way there gets quicker, or slower, by a few hundredths of a second
  let last = sharedTime.exact;
  for (let i = 1; i < 600; i++) {
    sharedTime.follow(5_000_000 + i * 16 + (i > 100 ? 60 : 0) - (i > 300 ? 90 : 0), 0.016);
    expect(sharedTime.exact).toBeGreaterThan(last);
    last = sharedTime.exact;
  }
  expect(last).toBeCloseTo((5_000_000 + 599 * 16 - 30) / 1000, 2);
});

test('it is there at once when someone arrives, or comes back', () => {
  sharedTime.follow(1000, 0.016);
  sharedTime.follow(90_000_000, 0.016);
  expect(sharedTime.exact).toBe(90_000);
  expect(sharedTime.short).toBe(90_000 % 7200);
  expect(sharedTime.slow).toBe(90_000 % 86_400);
});
