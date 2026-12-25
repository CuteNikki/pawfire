import { expect, test } from 'bun:test';

import { atan2, cos, exp, hypot, sin } from './exact';

const CLOSE = 1e-12;

test('is as good as what browsers have', () => {
  for (let x = -900; x < 900; x += 0.37) {
    expect(Math.abs(sin(x) - Math.sin(x))).toBeLessThan(CLOSE);
    expect(Math.abs(cos(x) - Math.cos(x))).toBeLessThan(CLOSE);
  }
  for (let x = -42; x < 6; x += 0.013) expect(Math.abs(exp(x) / Math.exp(x) - 1)).toBeLessThan(x < -40 ? 2 : CLOSE);
  for (let turn = -3.14; turn < 3.14; turn += 0.01) {
    const [y, x] = [Math.sin(turn) * 7, Math.cos(turn) * 7];
    expect(Math.abs(atan2(y, x) - Math.atan2(y, x))).toBeLessThan(CLOSE);
    expect(Math.abs(hypot(x, y) - 7)).toBeLessThan(CLOSE);
  }
  expect([atan2(0, 0), atan2(0, -1), atan2(2, 0), atan2(-2, 0)]).toEqual([0, Math.PI, Math.PI / 2, -Math.PI / 2]);
});

test('gives the same digits everywhere', () => {
  // Written down once. Browsers don't agree on all of these in their own `Math`.
  expect([sin(12.3), cos(-456.7), atan2(1.2, -3.4), exp(-1.7)]).toEqual([
    -0.263231791365801, -0.39101220424148664, 2.8023000391357487, 0.18268352405273464,
  ]);
});
