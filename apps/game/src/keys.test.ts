import { expect, test } from 'bun:test';

import { ACTIONS, codeOf, isFree, nameOfKey, parseKeys, pickKey, USUAL_KEYS } from './keys';

test('every usual key can be picked, and is there for one thing only', () => {
  expect(Object.values(USUAL_KEYS).filter((code) => !isFree(code))).toEqual([]);
  expect(new Set(Object.values(USUAL_KEYS)).size).toBe(ACTIONS.length);
});

test('a key that is taken changes places', () => {
  const keys = pickKey(USUAL_KEYS, 'jump', 'KeyE');
  expect(keys).toEqual({ ...USUAL_KEYS, jump: 'KeyE', interact: 'Space' });
  expect(pickKey(keys, 'jump', 'KeyE')).toEqual(keys);
  expect(pickKey(USUAL_KEYS, 'jump', 'KeyJ')).toEqual({ ...USUAL_KEYS, jump: 'KeyJ' });
});

test('saved keys are kept, whatever changed places with whatever', () => {
  let keys = pickKey(USUAL_KEYS, 'forward', 'KeyE');
  keys = pickKey(keys, 'run', 'KeyW');
  keys = pickKey(keys, 'hide', 'KeyE');
  expect(parseKeys(JSON.parse(JSON.stringify(keys)))).toEqual(keys);
});

test('odd ones become the usual ones, and nothing ends up without a key or with the same', () => {
  expect(parseKeys(null)).toEqual(USUAL_KEYS);
  expect(parseKeys('KeyW')).toEqual(USUAL_KEYS);
  expect(parseKeys({ jump: 'Escape', run: 'ControlLeft', map: 7, light: 'Digit1' })).toEqual(USUAL_KEYS);
  // As if walking had a new key since then, which the player uses for something else
  const twice = parseKeys({ jump: 'KeyW', map: 'KeyW' });
  expect(twice.map).toBe('KeyW');
  expect(new Set(Object.values(twice)).size).toBe(ACTIONS.length);
});

test('keys have the names that are written on them', () => {
  expect(['KeyW', 'ShiftLeft', 'Space', 'Numpad4', 'Comma'].map((code) => nameOfKey(code))).toEqual([
    'W',
    'Shift',
    'Space',
    'Num 4',
    ',',
  ]);
  // As on a German keyboard
  expect(nameOfKey('KeyZ', { KeyZ: 'Y' })).toBe('Y');
  expect(codeOf({ code: 'ShiftRight' })).toBe('ShiftLeft');
});
