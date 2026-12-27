import { expect, test } from 'bun:test';

import { Route } from './route';

const at = (x: number, stays: number) => ({ x, y: 0, z: 0, stays });
const make = (begins = 0) => new Route([at(0, 1), at(4, 2), at(10, 0.5), at(10, 3)], 2, begins);
const where = (route: Route) => route.from.x + (route.stop.x - route.from.x) * route.done;

test('it goes there and back the same way, over and over', () => {
  const route = make();
  const seen: number[] = [];
  let before = NaN;
  for (let time = 0; time < 100; time += 0.05) {
    route.follow(time);
    if (route.stop.x !== seen.at(-1)) seen.push(route.stop.x);
    // Never faster than it can
    if (time) expect(Math.abs(where(route) - before)).toBeLessThan(0.1001);
    before = where(route);
  }
  expect(seen.slice(0, 7)).toEqual([0, 4, 10, 4, 0, 4, 10]);
});

test('whoever comes later sees the same', () => {
  const [first, later] = [make(0.3), make(0.3)];
  for (let time = 0; time < 1000; time += 0.13) first.follow(time);
  first.follow(1000);
  later.follow(1000);
  expect([later.count, later.since, where(later)]).toEqual([first.count, first.since, where(first)]);
});

test('one that stays where it is keeps looking the same way', () => {
  const route = make();
  // 2 seconds and 1 there, 2 and 2, and then 3 and a half
  route.follow(3 + 4 + 3.5 + 0.1);
  expect([route.from.x, route.stop.x, route.heading]).toEqual([10, 10, Math.PI / 2]);
  const alone = new Route([at(3, 5)], 1);
  alone.follow(7);
  expect([alone.stop.x, alone.done, alone.count]).toEqual([3, 1, 1]);
});
