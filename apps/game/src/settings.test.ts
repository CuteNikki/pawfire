import { expect, test } from 'bun:test';

import {
  DEFAULT_SETTINGS,
  FIELD_OF_VIEW,
  isUsual,
  pageOf,
  PAGES,
  parseSettings,
  QUALITIES,
  qualityOf,
} from './settings';

test('saved settings are kept, and anything odd becomes the default', () => {
  expect(parseSettings(null)).toEqual(DEFAULT_SETTINGS);
  expect(parseSettings('low')).toEqual(DEFAULT_SETTINGS);
  const mixed = { shadows: 'off', plants: 'jungle', animals: 'yes', toString: 'few', performance: 'all' };
  expect(parseSettings(mixed)).toEqual({ ...DEFAULT_SETTINGS, shadows: 'off', performance: 'all' });
});

test('only sounds that there are can be turned off', () => {
  expect(parseSettings({ silenced: ['bell', 'toString', 'waves', 7, 'bell'] }).silenced).toEqual(['waves', 'bell']);
  expect(parseSettings({ silenced: 'bell' }).silenced).toEqual([]);
});

test('a field of view is a whole number of degrees within its limits', () => {
  const { least, most, usual } = FIELD_OF_VIEW;
  const read = (fieldOfView: unknown) => parseSettings({ fieldOfView }).fieldOfView;
  expect([least, 63, most].map(read)).toEqual([least, 63, most]);
  expect([least - 1, most + 1, 55.5, '60', null].map(read)).toEqual(Array(5).fill(usual));
});

test('voices can be heard as far as there are steps for', () => {
  expect(parseSettings({ hearsUntil: 5, heardUntil: 40 })).toEqual({
    ...DEFAULT_SETTINGS,
    hearsUntil: 5,
    heardUntil: 40,
  });
  expect(parseSettings({ hearsUntil: 0, heardUntil: 400 })).toEqual(DEFAULT_SETTINGS);
});

test('a microphone goes by whatever the browser calls it', () => {
  expect(parseSettings({ microphoneId: 'f00' }).microphoneId).toBe('f00');
  expect(parseSettings({ microphoneId: 7 }).microphoneId).toBe('');
});

test('everything there is to set is on one page', () => {
  expect(Object.values(PAGES).flat().toSorted()).toEqual(
    (Object.keys(DEFAULT_SETTINGS) as (typeof PAGES)[keyof typeof PAGES][number][]).toSorted(),
  );
});

test('a page is as usual again once what usually is on it is back', () => {
  const settings = parseSettings({ ...DEFAULT_SETTINGS, silenced: ['bell'], keys: { jump: 'KeyJ' } });
  expect(isUsual('audio', settings, DEFAULT_SETTINGS)).toBe(false);
  expect(isUsual('controls', settings, DEFAULT_SETTINGS)).toBe(false);
  expect(isUsual('view', settings, DEFAULT_SETTINGS)).toBe(true);
  const audio = { ...settings, ...pageOf('audio', DEFAULT_SETTINGS) };
  expect(isUsual('audio', audio, DEFAULT_SETTINGS)).toBe(true);
  expect(audio.keys).toEqual(settings.keys);
});

test('a quality that goes up and down by itself is nothing the player changed', () => {
  const lower = { ...DEFAULT_SETTINGS, ...QUALITIES.low };
  expect(isUsual('graphics', lower, DEFAULT_SETTINGS)).toBe(true);
  expect(isUsual('graphics', { ...lower, autoQuality: false }, DEFAULT_SETTINGS)).toBe(false);
});

test('a quality is recognised by its settings, and a mix is none of them', () => {
  expect(qualityOf({ ...DEFAULT_SETTINGS, ...QUALITIES.low, performance: 'fps' })).toBe('low');
  expect(qualityOf(DEFAULT_SETTINGS)).toBe('high');
  expect(qualityOf({ ...DEFAULT_SETTINGS, time: 'night', frames: '30' })).toBe('high');
  expect(qualityOf({ ...DEFAULT_SETTINGS, ...QUALITIES.low, plants: 'all' })).toBeNull();
  expect(qualityOf({ ...DEFAULT_SETTINGS, shadows: 'static' })).toBeNull();
});

test('a controller starts out as fast as the mouse was when they had one sensitivity', () => {
  expect(parseSettings({ sensitivity: 150 }).padSensitivity).toBe(150);
  expect(parseSettings({ sensitivity: 150, padSensitivity: 80 }).padSensitivity).toBe(80);
  expect(parseSettings({ sensitivity: 155 }).padSensitivity).toBe(DEFAULT_SETTINGS.padSensitivity);
});

test('whoever saw the frames before still does', () => {
  expect(parseSettings({ showFps: true }).performance).toBe('fps');
  expect(parseSettings({ showFps: true, performance: 'off' }).performance).toBe('off');
  expect(parseSettings({ showFps: false }).performance).toBe('off');
});

test('the thumb that walks is the left one, unless the other side was picked', () => {
  expect(parseSettings({ walkSide: 'middle' }).walkSide).toBe('left');
  expect(parseSettings({ walkSide: 'right' }).walkSide).toBe('right');
});
