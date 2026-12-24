import { expect, test } from 'bun:test';

import { DEFAULT_SETTINGS, parseSettings, QUALITIES, qualityOf } from './settings';

test('saved settings are kept, and anything odd becomes the default', () => {
  expect(parseSettings(null)).toEqual(DEFAULT_SETTINGS);
  expect(parseSettings('low')).toEqual(DEFAULT_SETTINGS);
  const mixed = { shadows: 'off', plants: 'jungle', animals: 'yes', toString: 'few', showFps: true };
  expect(parseSettings(mixed)).toEqual({ ...DEFAULT_SETTINGS, shadows: 'off', showFps: true });
});

test('a quality is recognised by its settings, and a mix is none of them', () => {
  expect(qualityOf({ ...QUALITIES.low, showFps: true })).toBe('low');
  expect(qualityOf(DEFAULT_SETTINGS)).toBe('high');
  expect(qualityOf({ ...QUALITIES.low, plants: 'all', showFps: false })).toBeNull();
});
