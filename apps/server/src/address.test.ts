import { expect, test } from 'bun:test';

import { addressOf, networkOf, publicOnly } from './address';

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

test('only a network of its own tells who plays together', () => {
  const placeOf = (forwarded: string | null) =>
    publicOnly(
      networkOf(
        new Request('http://game.test/ws', { headers: forwarded === null ? {} : { 'X-Forwarded-For': forwarded } }),
        '172.18.0.2',
        1,
      ),
    );
  expect(placeOf('203.0.113.5')).toBe('203.0.113.5');
  expect(placeOf('172.32.0.1')).toBe('172.32.0.1');
  expect(placeOf('2001:db8:1:12ab:aaaa::1')).toBe('2001:db8:1:12ab');
  expect(placeOf('2001:db8:1:12ac:aaaa::1')).toBe('2001:db8:1:12ac');
  // Behind another proxy, everyone may come from there
  for (const address of ['127.0.0.1', '10.0.0.2', '172.18.0.1', '192.168.1.5', '::1', 'fd00::1', 'fe80::1', null])
    expect(placeOf(address)).toBeNull();
});
