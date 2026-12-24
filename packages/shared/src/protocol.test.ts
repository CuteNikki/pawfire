import { expect, test } from 'bun:test';

import { cleanText, MAX_CHAT_LENGTH, parseClientEvent } from './protocol';

const parse = (event: unknown) => parseClientEvent(JSON.stringify(event));
const pose = { x: 1, y: 2, z: 3, yaw: 0, speed: 0, grounded: true };

test('reads the events it knows', () => {
  expect(parse({ type: 'join', name: '  Mochi ', fur: 'cream' })).toEqual({
    type: 'join',
    name: 'Mochi',
    fur: 'cream',
  });
  expect(parse({ type: 'move', pose: { ...pose, extra: 1 } })).toEqual({ type: 'move', pose });
  expect(parse({ type: 'emote', emote: 'wave' })).toEqual({ type: 'emote', emote: 'wave' });
  expect(parse({ type: 'chat', text: 'hi' })).toEqual({ type: 'chat', text: 'hi' });
});

test('refuses anything else', () => {
  expect(parseClientEvent('nope')).toBeNull();
  for (const event of [
    null,
    [],
    { type: 'admin' },
    { type: 'join', name: ' \u200b ', fur: 'cream' },
    { type: 'join', name: 'Mochi', fur: 'plaid' },
    { type: 'move', pose: { ...pose, x: 'far' } },
    { type: 'move', pose: { ...pose, y: null } },
    { type: 'emote', emote: 'fly' },
    { type: 'chat', text: '   ' },
    { type: 'chat', text: 5 },
  ]) {
    expect(parse(event)).toBeNull();
  }
});

test('cleans text without breaking emoji', () => {
  expect(cleanText('a\n\n b\u202e\tc', 20)).toBe('a b c');
  expect(cleanText('👩‍🍳 soup', 20)).toBe('👩‍🍳 soup');
  expect([...cleanText('🔥'.repeat(500), MAX_CHAT_LENGTH)].length).toBe(MAX_CHAT_LENGTH);
});
