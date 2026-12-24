import { expect, test } from 'bun:test';

import { changeTime, clockTime, DAY_LENGTH, hasAurora, hourAt, type CampTime } from './time';

const time: CampTime = { hour: 9, since: 1000, moves: true, length: DAY_LENGTH, seed: 5 };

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
  expect(night).toEqual({ ...time, hour: 23, since: later, moves: false });
  expect(hourAt(changeTime(night, { moves: true }, later), later + DAY_LENGTH / 12)).toBeCloseTo(1);
});

test('days can get longer or shorter, from the time it is', () => {
  const noon = 1000 + DAY_LENGTH / 8;
  const quick = changeTime(time, { length: DAY_LENGTH / 4 }, noon);
  expect(hourAt(quick, noon)).toBeCloseTo(12);
  expect(hourAt(quick, noon + DAY_LENGTH / 8)).toBeCloseTo(0);
});

test('some nights have an aurora, all night long, and setting the time brings up no other night', () => {
  const nights = Array.from({ length: 600 }, (_, night) => {
    const evening = changeTime({ ...time, hour: 21 + night * 24 }, { moves: false }, 1000);
    const aurora = hasAurora(evening, 1000);
    for (const hour of [18, 23.9, 0, 4, 11, 22]) {
      const changed = changeTime(evening, { hour }, 1000);
      expect(hourAt(changed, 1000)).toBeCloseTo(hour);
      expect(hasAurora(changed, 1000)).toBe(aurora);
    }
    return aurora;
  });
  const share = nights.filter(Boolean).length / nights.length;
  expect(share).toBeGreaterThan(0.1);
  expect(share).toBeLessThan(0.25);
});

test('an aurora can be asked for, which comes tonight or in the next night that has one', () => {
  for (let night = 0; night < 50; night++) {
    const day = { ...time, hour: 15 + night * 24 };
    const found = changeTime(day, { hour: 23, aurora: true }, 1000);
    expect(hourAt(found, 1000)).toBeCloseTo(23);
    expect(hasAurora(found, 1000)).toBe(true);
    if (hasAurora(day, 1000)) expect(found.hour).toBeCloseTo(23 + night * 24);
    // Asking again stays there
    expect(changeTime(found, { hour: 23, aurora: true }, 1000)).toEqual(found);
  }
});

test('reads like a clock', () => {
  expect([0, 18.5, 23.999, 24, -1].map(clockTime)).toEqual(['0:00', '18:30', '23:59', '0:00', '23:00']);
});
