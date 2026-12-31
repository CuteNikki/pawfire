import { expect, test } from 'bun:test';

import { newCode, parseChanged, parseCode, parseDetails } from './camps';

test('codes are read however they are written', () => {
  const code = newCode();
  expect(parseCode(code)).toBe(code);
  expect(parseCode(` ${code.slice(0, 3)}-${code.slice(3).toLowerCase()} `)).toBe(code);
  for (const wrong of ['', 'BCDFG', 'BCDFGHJ', 'BCDFG0', 'BCDF G!', null, 7, ' '.repeat(500)]) {
    expect(parseCode(wrong)).toBeNull();
  }
  expect(new Set(Array.from({ length: 200 }, newCode)).size).toBe(200);
});

test('a camp has a name, a size and a few tags', () => {
  const details = {
    name: 'Camp',
    isPublic: true,
    accountsOnly: true,
    size: 8,
    tags: ['quiet', 'chill'],
    island: 'large',
    seed: 12,
  };
  expect(parseDetails({ ...details, name: '  My\u200b   camp ', more: 1 })).toEqual({
    name: 'My camp',
    isPublic: true,
    accountsOnly: true,
    // As pages from before this could be turned off don't say it
    voice: true,
    size: 8,
    tags: ['chill', 'quiet'],
    island: 'large',
    seed: 12,
  });
  expect(parseDetails({ ...details, voice: false })?.voice).toBe(false);
  expect(parseDetails({ ...details, tags: ['chill', 'chill', 'loud'] })?.tags).toEqual(['chill']);
  for (const wrong of [
    { name: ' ' },
    { size: 5 },
    { size: '8' },
    { isPublic: 'yes' },
    { accountsOnly: 1 },
    { voice: 'on' },
    { tags: 'chill' },
    { island: 'gigantic' },
    { island: undefined },
    { seed: undefined },
    { seed: 1.5 },
    { seed: 2 ** 32 },
    { tags: ['chill', 'quiet', 'fishing', 'roleplay'] },
  ]) {
    expect(parseDetails({ ...details, ...wrong })).toBeNull();
  }
});

test('games say which of the details someone changed, and older ones say nothing', () => {
  expect(parseChanged({ changed: ['voice', 'code', 7, 'voice'] })).toEqual(['voice']);
  expect(parseChanged({ changed: [] })).toEqual([]);
  for (const older of [{}, { changed: 'voice' }, null, undefined]) expect(parseChanged(older)).toBeNull();
});
