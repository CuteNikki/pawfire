import { describe, expect, test } from 'bun:test';

import { LASTS, readCode, SignIns } from './sign-ins';

const hash = (secret: string) => new Bun.CryptoHasher('sha256').update(secret).digest('hex');

function setUp() {
  let now = 0;
  const signIns = new SignIns(() => now);
  const start = (secret: string, address: string | null = null) => signIns.start(hash(secret), 'linux', address);
  return { signIns, start, wait: (seconds: number) => (now += seconds * 1000) };
}

describe('signing in with the program', () => {
  test('gives the account to whoever has the secret, once', () => {
    const { signIns, start } = setUp();
    const code = start('mine')?.code ?? '';
    expect(signIns.take('mine')).toEqual({ status: 'waiting' });
    expect(signIns.accept(code, 'mochi')).toBe(true);
    for (const other of ['other', code, hash('mine')]) expect(signIns.take(other)).toEqual({ status: 'over' });
    expect(signIns.take('mine')).toEqual({ status: 'accepted', account: 'mochi' });
    expect(signIns.take('mine')).toEqual({ status: 'over' });
  });

  test('hands an account over only with what the browser has brought', () => {
    const { signIns } = setUp();
    const code = signIns.start(hash('mine'), 'linux', null, 50_000)?.code ?? '';
    const first = signIns.handOver(code, 'mochi');
    // Whoever presses twice, or picks another account
    const second = signIns.handOver(code, 'biscuit');
    expect(second?.port).toBe(50_000);
    for (const grant of [undefined, '', first?.grant]) {
      expect(signIns.take('mine', grant)).toEqual({ status: 'waiting' });
    }
    expect(signIns.take('other', second?.grant)).toEqual({ status: 'over' });
    expect(signIns.take('mine', second?.grant)).toEqual({ status: 'accepted', account: 'biscuit' });
    expect(signIns.accept(code, 'mochi')).toBe(false);
    expect(signIns.handOver(code, 'mochi')).toBeNull();
  });

  test('takes one yes, which nobody else can change', () => {
    const { signIns, start } = setUp();
    const code = start('mine')?.code ?? '';
    signIns.accept(code, 'mochi');
    expect(signIns.find(code)).toBeNull();
    expect(signIns.accept(code, 'someone')).toBe(false);
    signIns.decline(code);
    // Whoever presses twice doesn't read that it went wrong
    expect(signIns.accept(code, 'mochi')).toBe(true);
    expect(signIns.take('mine')).toEqual({ status: 'accepted', account: 'mochi' });
    expect(signIns.accept(code, 'mochi')).toBe(true);
    expect(signIns.take('mine')).toEqual({ status: 'over' });
  });

  test('is over after a while, also when someone said yes', () => {
    const { signIns, start, wait } = setUp();
    const [late, early] = [start('late')?.code ?? '', start('early')?.code ?? ''];
    signIns.accept(early, 'mochi');
    wait(LASTS - 1);
    expect(signIns.find(late)).not.toBeNull();
    wait(1);
    expect(signIns.find(late)).toBeNull();
    expect(signIns.accept(late, 'mochi')).toBe(false);
    expect(signIns.accept(early, 'mochi')).toBe(false);
    expect(signIns.take('early')).toEqual({ status: 'over' });
  });

  test('ends when the player says no, or gives up in the game', () => {
    const { signIns, start } = setUp();
    const [declined, cancelled] = [start('one')?.code ?? '', start('two')?.code ?? ''];
    signIns.decline(declined);
    signIns.cancel('two');
    for (const code of [declined, cancelled]) expect(signIns.accept(code, 'mochi')).toBe(false);
    for (const secret of ['one', 'two']) expect(signIns.take(secret)).toEqual({ status: 'over' });
  });

  test('takes nothing but new hashes, and not too many from one home', () => {
    const { signIns, start, wait } = setUp();
    for (const bad of [undefined, 5, 'x', hash('a').toUpperCase(), `${hash('a')}0`])
      expect(signIns.start(bad, 'linux', null)).toBeNull();
    expect(start('same')).not.toBeNull();
    expect(start('same')).toBeNull();
    const started = Array.from({ length: 30 }, (_, i) => start(`home ${i}`, '203.0.113.5')).filter(Boolean);
    expect(started.length).toBe(20);
    expect(start('elsewhere', '203.0.113.6')).not.toBeNull();
    wait(LASTS);
    expect(start('later', '203.0.113.5')).not.toBeNull();
  });

  test('has codes that are easy to type', () => {
    const { start } = setUp();
    const codes = Array.from({ length: 200 }, (_, i) => start(String(i))?.code ?? '');
    expect(new Set(codes).size).toBe(200);
    for (const code of codes) {
      expect(code).toMatch(/^[BCDFGHJKLMNPQRSTVWXZ]{4}-[BCDFGHJKLMNPQRSTVWXZ]{4}$/);
      expect(readCode(` ${code.toLowerCase().replace('-', ' ')} `)).toBe(code);
    }
    for (const bad of [null, '', 'BCDF', 'BCDF-GHJA', 'BCDF-GHJKL', '<b>BCDFG']) expect(readCode(bad)).toBeNull();
  });
});
