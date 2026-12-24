import { expect, test } from 'bun:test';

import { readWhisper } from './whisper';

const [mo, mochi, long] = [
  { id: '1', name: 'Mo' },
  { id: '2', name: 'Mochi' },
  { id: '3', name: 'Mochi the Cat' },
];
const read = (text: string) => readWhisper(text, [mo, mochi, long]);

test('finds who a whisper is for, also with spaces in the name', () => {
  expect(read('/w Mochi hello there')).toEqual({ to: mochi, text: 'hello there' });
  expect(read('/w mo hi')).toEqual({ to: mo, text: 'hi' });
  expect(read('/W Mochi the cat  hi')).toEqual({ to: long, text: 'hi' });
  expect(read('/w Mochi')).toEqual({ to: mochi, text: '' });
});

test('says so when nobody has that name, rather than telling everyone', () => {
  expect(read('/w Clover secret')?.to).toBeNull();
  expect(read('/w')?.to).toBeNull();
});

test('leaves everything else alone', () => {
  for (const text of ['hello', '/wave', 'what is /w for?', '']) expect(read(text)).toBeNull();
});
