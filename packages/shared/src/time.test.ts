import { expect, test } from 'bun:test';

import { changeTime, clockTime, DAY_LENGTH, hourAt, type CampTime } from './time';

const time: CampTime = { hour: 9, since: 1000, moves: true };

test('a day goes around, and ends up at the same time again', () => {
  expect(hourAt(time, 1000)).toBe(9);
  expect(hourAt(time, 1000 + DAY_LENGTH / 2)).toBeCloseTo(21);
  expect(hourAt(time, 1000 + DAY_LENGTH * 3)).toBeCloseTo(9);
});

test('time stops where it is, goes on from there, and can be set either way', () => {
  const later = 1000 + DAY_LENGTH / 4;
  const stopped = changeTime(time, { moves: false }, later);
  expect(hourAt(stopped, later + DAY_LENGTH / 3)).toBeCloseTo(15);
  const night = changeTime(stopped, { hour: 23 }, later);
  expect(night).toEqual({ hour: 23, since: later, moves: false });
  expect(hourAt(changeTime(night, { moves: true }, later), later + DAY_LENGTH / 12)).toBeCloseTo(1);
});

test('reads like a clock', () => {
  expect([0, 18.5, 23.999, 24, -1].map(clockTime)).toEqual(['0:00', '18:30', '23:59', '0:00', '23:00']);
});
