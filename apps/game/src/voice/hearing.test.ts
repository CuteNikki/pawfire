import { expect, test } from 'bun:test';

import { around, closest, fillFor, GETS, SENDS, whoIsNear } from './hearing';

const at = (x: number, z: number) => ({ x, y: 0, z });

test('voices come from where someone is on the screen', () => {
  // The camera is south of the player and looks north
  const north = around({ ...at(1, 1), yaw: 0 }, at(1, -4));
  expect([north.x, north.z]).toEqual([0, -5]);
  const east = around({ ...at(1, 1), yaw: 0 }, at(4, 1));
  expect([east.x, east.z]).toEqual([3, 0]);
  // Turned around, east is on the left
  const turned = around({ ...at(1, 1), yaw: Math.PI }, at(4, 1));
  expect(turned.x).toBeCloseTo(-3);
  // Looking east, which is where they are
  const ahead = around({ ...at(1, 1), yaw: -Math.PI / 2 }, at(4, 1));
  expect([ahead.x, ahead.z].map((one) => Math.round(one * 1000) / 1000 + 0)).toEqual([0, -3]);
});

test('a meter is empty in silence and full with a loud voice', () => {
  expect([0, 0.001, 0.3, 1].map(fillFor)).toEqual([0, 0, 1, 1]);
  expect(fillFor(0.03)).toBeGreaterThan(0.3);
  expect(fillFor(0.03)).toBeLessThan(0.7);
});

test('voices are sent before they can be heard, and a bit longer', () => {
  const near = (distance: number, before: string[] = []) =>
    whoIsNear(at(0, 0), [['ben', at(distance, 0)]], new Set(before), 20, GETS).has('ben');
  expect(near(21)).toBe(true);
  expect(near(25)).toBe(false);
  expect(near(25, ['ben'])).toBe(true);
  expect(near(27, ['ben'])).toBe(false);
});

test('nobody gets a voice from further away than its owner wants', () => {
  const sent = (distance: number, until: number, before: string[] = []) =>
    whoIsNear(at(0, 0), [['ben', at(distance, 0)]], new Set(before), until, SENDS).has('ben');
  expect([4.9, 5, 5.5].map((distance) => sent(distance, 5))).toEqual([true, false, false]);
  expect([39, 41].map((distance) => sent(distance, 40))).toEqual([true, false]);
  // Without going on and off for someone right at the edge
  expect([5.5, 6.1].map((distance) => sent(distance, 5, ['ben']))).toEqual([true, false]);
});

test('only so many of the closest ones are picked', () => {
  const others = [
    ['far', at(9, 0)],
    ['near', at(1, 0)],
    ['between', at(0, 4)],
  ] as const;
  expect([...closest(at(0, 0), others, 2)]).toEqual(['near', 'between']);
  expect(closest(at(0, 0), [], 2).size).toBe(0);
});
