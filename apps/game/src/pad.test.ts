import { expect, test } from 'bun:test';

import { familyOf, readStick } from './pad';

test('a stick at rest does nothing, and one at the edge everything', () => {
  expect(readStick(0.1, -0.12, 0.18)).toEqual({ x: 0, y: 0 });
  expect(readStick(1, 0, 0.18).x).toBe(1);
  expect(Math.hypot(...Object.values(readStick(0.71, 0.71, 0.18)))).toBeCloseTo(1);
});

test('a stick starts gently, in the direction it is pushed', () => {
  const { x, y } = readStick(0.2, 0.1, 0.18);
  expect(Math.hypot(x, y)).toBeLessThan(0.1);
  expect(x / y).toBeCloseTo(2);
});

test('tells controllers apart', () => {
  expect(familyOf('DualSense Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)')).toBe('playstation');
  expect(familyOf('Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)')).toBe('nintendo');
  expect(familyOf('Xbox 360 Controller (XInput STANDARD GAMEPAD)')).toBe('xbox');
});

test('a stick that never rests is still once the dead zone is large enough, and still gets all the way', () => {
  expect(readStick(0.25, 0, 0.18).x).toBeGreaterThan(0);
  expect(readStick(0.25, 0, 0.3)).toEqual({ x: 0, y: 0 });
  expect(readStick(1, 0, 0.5).x).toBe(1);
});
