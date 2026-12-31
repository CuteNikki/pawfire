import { expect, test } from 'bun:test';

import { randomLook } from './people/looks';
import { isNameOf } from './people/moderation';
import { CLOSE_FULL, CLOSE_GONE, MAX_CHAT_LENGTH, MAX_NAME_LENGTH, parseClientEvent, refuseJoin } from './protocol';
import { cleanText, shorten } from './text';

const parse = (event: unknown) => parseClientEvent(JSON.stringify(event));
const pose = { x: 1, y: 2, z: 3, yaw: 0, speed: 0, grounded: true };
const look = randomLook();

test('no number that others get is endless, or too large for their games', () => {
  const point = { x: 1, z: 2 };
  const place = { x: 1, y: 2, z: 3 };
  // The way it's sent, as 1e999 becomes an endless one only when it's read, and JSON has no NaN
  const read = (event: object, number: string) => parseClientEvent(JSON.stringify(event).replaceAll('"?"', number));
  const events = [
    ...Object.keys(pose)
      .filter((part) => part !== 'grounded')
      .map((part) => ({ type: 'move', pose: { ...pose, [part]: '?' } })),
    ...['cast', 'release'].flatMap((type) =>
      Object.keys(point).map((part) => ({ type, at: { ...point, [part]: '?' } })),
    ),
    ...Object.keys(place).flatMap((part) => [
      { type: 'throw', from: { ...place, [part]: '?' }, velocity: place },
      { type: 'throw', from: place, velocity: { ...place, [part]: '?' } },
    ]),
    { type: 'time', hour: '?' },
    { type: 'emote', emote: 'dance', seed: '?' },
    { type: 'sit-down', table: '?', seat: 0, game: 'chess' },
    { type: 'play', move: { from: null, to: '?' }, at: 0 },
    { type: 'play', move: { from: null, to: 1 }, at: '?' },
    { type: 'rule', rule: 'dayMinutes', value: '?' },
  ];
  for (const event of events) {
    expect(read(event, '2')).not.toBeNull();
    for (const number of ['1e300', '-1e300', '1e17', '1e999', '-1e999', 'NaN', 'null', '"1"'])
      expect({ event, number, read: read(event, number) }).toEqual({ event, number, read: null });
  }
  // Whoever joins like that starts at the fire
  const join = { type: 'join', name: 'Mochi', look, at: { ...pose, yaw: '?' } };
  expect(read(join, '2')).toMatchObject({ at: { yaw: 2 } });
  expect(read(join, '1e300')).toEqual({ type: 'join', name: 'Mochi', look, camp: null, browser: null });
  // Someone may well turn in one direction for hours
  expect(read({ type: 'move', pose: { ...pose, yaw: '?' } }, '-150000.123')).toMatchObject({
    pose: { yaw: -150000.123 },
  });
});

test('reads the events it knows', () => {
  expect(parse({ type: 'join', name: '  Mochi ', look })).toEqual({
    type: 'join',
    name: 'Mochi',
    look,
    camp: null,
    browser: null,
  });
  const browser = 'a'.repeat(32);
  expect(parse({ type: 'join', name: 'Mochi', look, browser })).toMatchObject({ browser });
  expect(parse({ type: 'join', name: 'Mochi', look, browser: 'mine' })).toMatchObject({ browser: null });
  expect(parse({ type: 'join', name: 'Mochi', look, camp: 'bcd-fgh' })).toMatchObject({ camp: 'BCDFGH' });
  expect(parse({ type: 'move', pose: { ...pose, extra: 1 } })).toEqual({ type: 'move', pose });
  expect(parse({ type: 'move', pose: { ...pose, flies: true } })).toEqual({
    type: 'move',
    pose: { ...pose, flies: true },
  });
  expect(parse({ type: 'move', pose: { ...pose, flies: 'yes' } })).toEqual({ type: 'move', pose });
  expect(parse({ type: 'move', pose: { ...pose, gait: 15 } })).toEqual({ type: 'move', pose: { ...pose, gait: 15 } });
  for (const gait of [0, 16, -1, 2.5, '3', null])
    expect(parse({ type: 'move', pose: { ...pose, gait } })).toEqual({ type: 'move', pose });
  for (const low of [1, 2])
    expect(parse({ type: 'move', pose: { ...pose, low } })).toEqual({ type: 'move', pose: { ...pose, low } } as never);
  expect(parse({ type: 'move', pose: { ...pose, dozes: true } })).toEqual({
    type: 'move',
    pose: { ...pose, dozes: true },
  });
  expect(parse({ type: 'move', pose: { ...pose, low: 1, dozes: true } })).toEqual({
    type: 'move',
    pose: { ...pose, low: 1 },
  });
  for (const dozes of [false, 1, 'yes', null])
    expect(parse({ type: 'move', pose: { ...pose, dozes } })).toEqual({ type: 'move', pose });
  for (const low of [0, 3, -1, 1.5, '1', true, null])
    expect(parse({ type: 'move', pose: { ...pose, low } })).toEqual({ type: 'move', pose });
  expect(parse({ type: 'awake' })).toEqual({ type: 'awake' });
  expect(parse({ type: 'emote', emote: 'wave' })).toEqual({ type: 'emote', emote: 'wave' });
  expect(parse({ type: 'emote', emote: null })).toEqual({ type: 'emote', emote: null });
  const move = { from: 52, to: 60, into: 'q' };
  expect(parse({ type: 'play', move, at: 9 })).toEqual({ type: 'play', move, at: 9 } as never);
  expect(parse({ type: 'play', move: { ...move, into: 'king' }, at: 9 })).toMatchObject({ move: { from: 52, to: 60 } });
  const sits = { type: 'sit-down', table: 3, seat: 1, game: 'chess' } as const;
  expect(parse(sits)).toEqual(sits);
  expect(parse({ type: 'next-game', game: 'checkers' })).toEqual({ type: 'next-game', game: 'checkers' });
  expect(parse({ type: 'touch', touch: 'pat', to: 'someone' })).toEqual({ type: 'touch', touch: 'pat', to: 'someone' });
  expect(parse({ type: 'time', hour: 23, moves: false })).toEqual({ type: 'time', hour: 23, moves: false });
  expect(parse({ type: 'time', zone: 'Asia/Tokyo' })).toEqual({ type: 'time', zone: 'Asia/Tokyo' });
  expect(parse({ type: 'weather', change: 'rain' })).toEqual({ type: 'weather', change: 'rain' });
  expect(parse({ type: 'weather', change: 'aurora' })).toEqual({ type: 'weather', change: 'aurora' });
  expect(parse({ type: 'weather', change: 'stop' })).toEqual({ type: 'weather', change: 'stop' });
  expect(parse({ type: 'season', change: 'fall' })).toEqual({ type: 'season', change: 'fall' });
  expect(parse({ type: 'season', change: 'go' })).toEqual({ type: 'season', change: 'go' });
  expect(parse({ type: 'rule', rule: 'dayMinutes', value: 40 })).toEqual({
    type: 'rule',
    rule: 'dayMinutes',
    value: 40,
  });
  expect(parse({ type: 'rule', rule: 'seasonDays', value: null })).toEqual({
    type: 'rule',
    rule: 'seasonDays',
    value: null,
  });
  const [from, velocity] = [
    { x: 1, y: 2, z: 3 },
    { x: 4, y: 5, z: 6 },
  ];
  expect(parse({ type: 'snowball' })).toEqual({ type: 'snowball' });
  expect(parse({ type: 'throw', from: { ...from, extra: 1 }, velocity })).toEqual({ type: 'throw', from, velocity });
  expect(parse({ type: 'splat', to: 'someone' })).toEqual({ type: 'splat', to: 'someone' });
  expect(parse({ type: 'chat', text: 'hi' })).toEqual({ type: 'chat', text: 'hi' });
  expect(parse({ type: 'party-chat', text: ' hi ' })).toEqual({ type: 'party-chat', text: 'hi' });
  expect(parse({ type: 'chat', text: 'hi', to: 'you' })).toEqual({ type: 'chat', text: 'hi', to: 'you' });
  expect(parse({ type: 'afk', on: true })).toEqual({ type: 'afk', on: true });
  expect(parse({ type: 'roll', of: 'coin', side: 1 })).toEqual({ type: 'roll', of: 'coin' });
  const action = { type: 'chat', text: 'looks at the stars', action: true } as const;
  expect(parse(action)).toEqual(action);
  expect(parse({ type: 'typing', on: true })).toEqual({ type: 'typing', on: true });
  expect(parse({ type: 'typing', on: false, to: 'you' })).toEqual({ type: 'typing', on: false, to: 'you' });
});

test('says why nobody gets in with a join like that', () => {
  const refuse = (event: unknown) => refuseJoin(JSON.stringify(event));
  expect(refuse({ type: 'join', name: '', look, camp: null })).toBe(CLOSE_FULL);
  expect(refuse({ type: 'join', name: 'Mochi', camp: null })).toBe(CLOSE_FULL);
  expect(refuse({ type: 'join', name: '', look, camp: 'nowhere' })).toBe(CLOSE_GONE);
  expect(refuse({ type: 'join', name: 'Mochi', look, camp: null })).toBeNull();
  expect(refuse({ type: 'menu', name: '', look })).toBeNull();
  expect([refuse(null), refuseJoin('nope')]).toEqual([null, null]);
});

test('refuses anything else', () => {
  expect(parseClientEvent('nope')).toBeNull();
  for (const event of [
    null,
    [],
    { type: 'admin' },
    { type: 'join', name: ' \u200b ', look },
    { type: 'join', name: 'Mochi', look: { ...look, coat: undefined } },
    { type: 'join', name: 'Mochi', look, camp: 'nowhere' },
    { type: 'details', details: { name: 'Camp', isPublic: true, size: 5, tags: [] } },
    { type: 'throw', from: { x: 1, y: 2, z: 3 } },
    { type: 'throw', from: { x: 1, y: 2, z: 3 }, velocity: { x: 1, y: '2', z: 3 } },
    { type: 'splat' },
    { type: 'look' },
    { type: 'look', look: { ...look, eyes: ['ink'] } },
    { type: 'move', pose: { ...pose, x: 'far' } },
    { type: 'move', pose: { ...pose, y: null } },
    { type: 'emote', emote: 'fly' },
    { type: 'emote', emote: 'dance', seed: 1.5 },
    { type: 'emote', emote: 'dance', seed: -1 },
    { type: 'emote', emote: 'dance', seed: 2 ** 32 },
    // These take two
    { type: 'emote', emote: 'hug' },
    { type: 'emote', emote: 'openArms', to: 7 },
    { type: 'sit-down', table: 0, seat: 2, game: 'chess' },
    { type: 'sit-down', table: -1, seat: 0, game: 'chess' },
    { type: 'sit-down', table: 0, seat: 0 },
    { type: 'sit-down', table: 0, seat: 0, game: 'poker' },
    { type: 'next-game', game: 'toString' },
    { type: 'play', move: { from: null, to: 1.5 }, at: 0 },
    { type: 'play', move: { from: 'e2', to: 3 }, at: 0 },
    { type: 'play', move: { to: 3 }, at: 0 },
    { type: 'play', move: { from: 1, to: 3 } },
    { type: 'touch', touch: 'wave', to: 'someone' },
    { type: 'touch', touch: 'pat' },
    { type: 'cook', food: 'boot' },
    { type: 'cook' },
    { type: 'offer' },
    { type: 'accept' },
    { type: 'accept', from: 3 },
    { type: 'time' },
    { type: 'time', hour: 'late' },
    { type: 'time', moves: 1 },
    { type: 'time', zone: 'Atlantis' },
    { type: 'weather' },
    { type: 'weather', change: 'fish' },
    { type: 'season', change: 'rain' },
    { type: 'rule', rule: 'gravity', value: 1 },
    { type: 'rule', rule: 'auroras', value: 'often' },
    { type: 'rule', rule: 'timeCycle', value: 1 },
    { type: 'rule', rule: 'dayMinutes', value: 0 },
    { type: 'rule', rule: 'dayMinutes', value: null },
    { type: 'rule', rule: 'weatherMinutes', value: '5' },
    { type: 'time', aurora: true },
    { type: 'chat', text: '   ' },
    { type: 'chat', text: 5 },
    { type: 'party-chat', text: ' ' },
    { type: 'menu', name: ' ', look: randomLook() },
    { type: 'menu', name: 'Mochi' },
    { type: 'chat', text: 'hi', to: null },
    { type: 'chat', text: 'waits', action: 'yes' },
    { type: 'chat', text: 'waits', action: true, to: 'you' },
    { type: 'roll' },
    { type: 'roll', of: 'toString' },
    { type: 'typing' },
    { type: 'typing', on: true, to: null },
  ]) {
    expect(parse(event)).toBeNull();
  }
});

test('lets those in who wear something that only a newer game knows', () => {
  expect(parse({ type: 'join', name: 'Mochi', look: { ...look, hat: 'sombrero' } })).toMatchObject({
    look: { ...look, hat: 'none' },
  });
});

test('cleans text without breaking emoji', () => {
  expect(cleanText('a\n\n b\u202e\tc', 20)).toBe('a b c');
  expect(cleanText('👩‍🍳 soup', 20)).toBe('👩‍🍳 soup');
  expect([...cleanText('🔥'.repeat(500), MAX_CHAT_LENGTH)].length).toBe(MAX_CHAT_LENGTH);
  // What someone types can be as long as their name
  const name = cleanText('🔥'.repeat(30), MAX_NAME_LENGTH);
  expect(isNameOf(name, shorten(name + 'a', MAX_NAME_LENGTH))).toBe(true);
});
