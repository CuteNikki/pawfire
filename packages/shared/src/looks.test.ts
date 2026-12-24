import { expect, test } from 'bun:test';

import { parseLook, randomLook } from './looks';

test('every random look is a valid one, with a pattern that shows', () => {
  for (let i = 0; i < 200; i++) {
    const look = randomLook();
    expect(parseLook(look)).toEqual(look);
    expect(look.mark).not.toBe(look.coat);
  }
});

test('refuses parts that are missing or made up, and drops anything extra', () => {
  const look = randomLook();
  expect(parseLook({ ...look, wings: true })).toEqual(look);
  expect(parseLook({ ...look, coat: 'plaid' })).toBeNull();
  expect(parseLook({ ...look, eyes: undefined })).toBeNull();
  expect(parseLook('cat')).toBeNull();
  expect(parseLook(null)).toBeNull();
});
