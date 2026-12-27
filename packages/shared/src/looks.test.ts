import { expect, test } from 'bun:test';

import { parseLook, parseSavedLook, randomLook } from './looks';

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

test('a game from before there were glasses can still join', () => {
  const { glasses, glassesColor, ...look } = randomLook();
  expect([glasses, glassesColor]).not.toContain(undefined);
  expect(parseLook(look)).toEqual({ ...look, glasses: 'none', glassesColor: 'coal' });
  expect(parseSavedLook(look)).toEqual({ ...look, glasses: 'none', glassesColor: 'coal' });
  expect(parseLook({ ...look, glasses: 'monocle' })).toBeNull();
});

test('a look saved before there were hats and clothes stays the same cat', () => {
  const old = {
    coat: 'honey',
    pattern: 'tabby',
    mark: 'cocoa',
    eyes: 'leaf',
    nose: 'pink',
    cheeks: 'blush',
    neck: 'scarf',
    neckColor: 'plum',
    neckPattern: 'dots',
  };
  expect(parseLook(old)).toBeNull();
  expect(parseSavedLook(old)).toMatchObject({
    ...old,
    species: 'cat',
    hat: 'none',
    clothes: 'none',
    floatie: 'plum',
    beans: 'pink',
  });
  expect(parseSavedLook({ ...old, cheeks: 'whiskers' })).toMatchObject({
    cheeks: 'blush',
    whiskers: 'short',
    mouth: 'cat',
  });
  expect(parseSavedLook(old)).toMatchObject({ otherEye: 'leaf', eyeShape: 'round', whiskers: 'none' });
  const now = randomLook();
  expect(parseSavedLook(now)).toEqual(now);
  expect(parseSavedLook(null)).toBeNull();
  expect(parseSavedLook('cat')).toBeNull();
});
