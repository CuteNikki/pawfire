import { expect, test } from 'bun:test';

import { groupLines } from './chat-groups';
import type { ChatLine } from './store';

let key = 0;
const line = (name: string | null, title: string | null = null): ChatLine => ({
  key: key++,
  from: name === null ? null : { name, player: name, portrait: null, look: null },
  title,
  parts: [],
});
const sizes = (lines: ChatLine[]) => groupLines(lines).map((group) => group.lines.length);

test('what someone writes in one go stays together', () => {
  expect(sizes([line('Mochi'), line('Mochi'), line('Biscuit'), line('Mochi')])).toEqual([2, 1, 1]);
});

test('a whisper is apart from what everyone can read', () => {
  expect(sizes([line('Mochi'), line('Mochi', 'whispers to you'), line('Mochi')])).toEqual([1, 1, 1]);
});

test('everything the game says is for itself', () => {
  expect(sizes([line(null), line(null), line('Mochi')])).toEqual([1, 1, 1]);
});
