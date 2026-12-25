import { expect, test } from 'bun:test';

import { seasonOf } from './seasons';

test('seasons begin in March, June, September and December', () => {
  const inMonth = (month: number) => seasonOf(new Date(2026, month - 1, 15));
  expect([12, 1, 2].map(inMonth)).toEqual(['winter', 'winter', 'winter']);
  expect([3, 5].map(inMonth)).toEqual(['spring', 'spring']);
  expect([6, 8].map(inMonth)).toEqual(['summer', 'summer']);
  expect([9, 11].map(inMonth)).toEqual(['fall', 'fall']);
});
