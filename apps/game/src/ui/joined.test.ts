import { expect, test } from 'bun:test';

import { joinsOf } from './joined';

test('short bubbles join a long one between them, which sticks out', () => {
  expect(joinsOf([100, 200, 80])).toEqual([
    { above: false, below: true },
    { above: false, below: false },
    { above: true, below: false },
  ]);
});

test('those that end at about the same place join each other', () => {
  expect(joinsOf([200, 195])).toEqual([
    { above: false, below: true },
    { above: true, below: false },
  ]);
});

test('a single one joins nothing', () => {
  expect(joinsOf([10])).toEqual([{ above: false, below: false }]);
});
