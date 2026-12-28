import { expect, test } from 'bun:test';

import { HATS, MOUTHS, olderLook, parseLook, parseSavedLook, randomLook, readLooks, type Look } from './looks';

test('every random look is a valid one, with a pattern that shows', () => {
  for (let i = 0; i < 200; i++) {
    const look = randomLook();
    expect(parseLook(look)).toEqual(look);
    expect(look.mark).not.toBe(look.coat);
  }
});

test('refuses what is no look, and drops anything extra', () => {
  const look = randomLook();
  expect(parseLook({ ...look, wings: true })).toEqual(look);
  expect(parseLook({ ...look, eyes: undefined })).toBeNull();
  expect(parseLook({ ...look, eyes: 5 })).toBeNull();
  expect(parseLook('cat')).toBeNull();
  expect(parseLook(null)).toBeNull();
});

test('a game from before there were glasses can still join', () => {
  const { glasses, glassesColor, ...look } = randomLook();
  expect([glasses, glassesColor]).not.toContain(undefined);
  expect(parseLook(look)).toEqual({ ...look, glasses: 'none', glassesColor: 'coal' });
  expect(parseSavedLook(look)).toEqual({ ...look, glasses: 'none', glassesColor: 'coal' });
});

test('what a newer game made up only leaves out what is not known yet', () => {
  const look = randomLook();
  const newer = {
    ...look,
    species: 'yak',
    hat: 'sombrero',
    glasses: 'monocle',
    clothes: 'kilt',
    neck: 'tie',
    hatPattern: 'plaid',
  };
  const known = {
    ...look,
    species: 'cat',
    hat: 'none',
    glasses: 'none',
    clothes: 'none',
    neck: 'none',
    hatPattern: 'plain',
  };
  expect(parseLook(newer)).toEqual(known as Look);
  // Or the account would be saved over as if it had nothing in it
  expect(parseSavedLook(newer)).toEqual(known as Look);
});

test('every look in what a server says is one that can be drawn', () => {
  const { glasses, glassesColor, ...before } = { ...randomLook(), hat: 'beanie' };
  expect([glasses, glassesColor]).not.toContain(undefined);
  const said = {
    players: [{ look: before }, { look: { ...before, hat: 'sombrero' } }],
    news: { look: null },
    party: { members: [{ name: 'look', look: {} }] },
  };
  const heard = JSON.parse(JSON.stringify(said), readLooks) as typeof said;
  const whole = { ...before, glasses: 'none', glassesColor: 'coal' };
  expect(heard.players).toEqual([{ look: whole }, { look: { ...whole, hat: 'none' } }]);
  expect(heard.news).toEqual({ look: null });
  expect(parseLook(heard.party.members[0]?.look)).not.toBeNull();
});

test('older servers hear of nothing that they do not know', () => {
  const look: Look = { ...randomLook(), hat: 'santa', mouth: 'tongue' };
  expect(olderLook(look)).toBe(look);
  expect(olderLook({ ...look, hat: 'witch' })).toEqual({ ...look, hat: 'none' });
  expect(olderLook({ ...look, hat: 'tiara', mouth: 'fangs' })).toEqual({ ...look, hat: 'none', mouth: 'fang' });
  // What those from before the first new hat know
  const known = {
    hat: ['none', 'beanie', 'straw', 'frog', 'mushroom', 'flowers', 'santa'],
    mouth: ['cat', 'smile', 'fang', 'smirk', 'tiny', 'tongue'],
  };
  for (const hat of HATS) expect(known.hat).toContain(olderLook({ ...look, hat }).hat);
  for (const mouth of MOUTHS) expect(known.mouth).toContain(olderLook({ ...look, mouth }).mouth);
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
