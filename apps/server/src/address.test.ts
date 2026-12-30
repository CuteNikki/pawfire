import { expect, test } from 'bun:test';

import { addressOf } from './address';

const from = (forwarded: string | null, direct: string, proxies: number) =>
  addressOf(
    new Request('http://game.test/ws', { headers: forwarded === null ? {} : { 'X-Forwarded-For': forwarded } }),
    direct,
    proxies,
  );

test('believes only the proxies it knows of', () => {
  expect(from(null, '203.0.113.5', 0)).toBe('203.0.113.5');
  expect(from('198.51.100.1', '10.0.0.2', 0)).toBeNull();
  expect(from('198.51.100.1, 203.0.113.5', '10.0.0.2', 1)).toBe('203.0.113.5');
  expect(from('198.51.100.1, 203.0.113.5, 10.0.0.3', '10.0.0.2', 2)).toBe('203.0.113.5');
  expect(from('203.0.113.5', '10.0.0.2', 2)).toBeNull();
  expect(from(null, '10.0.0.2', 1)).toBeNull();
  expect(from('nonsense', '10.0.0.2', 1)).toBeNull();
});

test('a home is one address', () => {
  expect(from(null, '::ffff:203.0.113.5', 0)).toBe('203.0.113.5');
  expect(from(null, '2001:db8:1:12ab:aaaa::1', 0)).toBe('2001:db8:1:1200');
  expect(from(null, '2001:0DB8:1:12ff:bbbb:1:2:3', 0)).toBe('2001:db8:1:1200');
  expect(from(null, '2001:db8:1:2::1', 0)).toBe('2001:db8:1:0');
  expect(from(null, '2001:db8::1', 0)).toBe('2001:db8:0:0');
  expect(from(null, '2001:db8:1:1300::1', 0)).toBe('2001:db8:1:1300');
});
