import { expect, test } from 'bun:test';

import { systemOf } from './systems';

const WITH = (system: string) => `Mozilla/5.0 (${system}) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0`;

test('a browser says which system it runs on', () => {
  expect(systemOf(WITH('Windows NT 10.0; Win64; x64'))).toBe('windows');
  expect(systemOf(WITH('X11; Linux x86_64'))).toBe('linux');
  expect(systemOf(WITH('Macintosh; Intel Mac OS X 10_15_7'))).toBe('mac');
});

test('phones never get a program for computers', () => {
  // Both of them mention the system of a computer, too
  expect(systemOf(WITH('Linux; Android 10; K'))).toBe('phone');
  expect(systemOf(WITH('iPhone; CPU iPhone OS 18_7 like Mac OS X'))).toBe('phone');
});

test('anything else has no system of its own', () => {
  expect(systemOf(WITH('X11; CrOS x86_64 14541.0.0'))).toBeNull();
  expect(systemOf('')).toBeNull();
});
