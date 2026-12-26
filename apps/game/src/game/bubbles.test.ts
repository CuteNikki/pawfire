import { expect, test } from 'bun:test';

import { MAX_CHAT_LENGTH } from '@campfire/shared';

import { readingTime } from './bubbles';

test('there is more time to read long messages', () => {
  expect(readingTime('Hi')).toBe(readingTime('Hello'));
  expect(readingTime('a'.repeat(MAX_CHAT_LENGTH))).toBeGreaterThan(readingTime('Hi'));
});
