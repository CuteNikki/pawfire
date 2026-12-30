import { expect, test } from 'bun:test';
import { createContext, runInContext } from 'node:vm';

/** What the page runs before anything else, with a browser that has this instead of its place to keep things. */
async function begin(browsers: PropertyDescriptor) {
  const page = await Bun.file(`${import.meta.dir}/shell.html`).text();
  const [, first = ''] = /<script>(.*?)<\/script>/s.exec(page) ?? [];
  const window = {};
  const context = createContext(window);
  runInContext('globalThis.window = globalThis', context);
  Object.defineProperty(window, 'localStorage', { configurable: true, ...browsers });
  runInContext(first, context);
  return runInContext('localStorage', context) as Storage;
}

test.each([
  [
    'refuses',
    {
      get() {
        throw new DOMException('Access is denied for this document.', 'SecurityError');
      },
    },
  ],
  ['has none', { value: null }],
])('a browser that %s to keep anything still has it while the page is open', async (_, browsers) => {
  const kept = await begin(browsers);
  expect(kept.getItem('campfire:look')).toBeNull();
  kept.setItem('campfire:look', '{"name":"Hazel"}');
  expect(kept.getItem('campfire:look')).toBe('{"name":"Hazel"}');
  kept.removeItem('campfire:look');
  expect(kept.getItem('campfire:look')).toBeNull();
});

test('all others keep it themselves', async () => {
  const value = { getItem: () => 'theirs' };
  expect(await begin({ value })).toBe(value as unknown as Storage);
});
