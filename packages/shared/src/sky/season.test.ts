import { expect, test } from 'bun:test';

import { natureOf, seasonAfter, seasonOn } from './season';

test('seasons follow the calendar, with holidays in between', () => {
  const on = (month: number, day: number) => seasonOn(new Date(2026, month - 1, day, 12));
  expect([on(1, 2), on(1, 6), on(1, 7), on(2, 28)]).toEqual(['christmas', 'christmas', 'winter', 'winter']);
  expect([on(3, 1), on(5, 31), on(7, 1), on(8, 31)]).toEqual(['spring', 'spring', 'summer', 'summer']);
  expect([on(9, 1), on(11, 30), on(12, 1), on(12, 30)]).toEqual(['fall', 'fall', 'christmas', 'christmas']);
  expect([on(12, 31), on(1, 1)]).toEqual(['newyear', 'newyear']);
  expect([on(2, 12), on(2, 13), on(2, 15), on(2, 16)]).toEqual(['winter', 'valentines', 'valentines', 'winter']);
  expect([on(5, 31), on(6, 1), on(6, 30), on(7, 1)]).toEqual(['spring', 'pride', 'pride', 'summer']);
  expect([on(9, 30), on(10, 1), on(10, 31), on(11, 1)]).toEqual(['fall', 'halloween', 'halloween', 'fall']);
  expect(natureOf('christmas')).toBe('winter');
  expect(natureOf('fall')).toBe('fall');
  expect((['spring', 'fall', 'christmas'] as const).map(seasonAfter)).toEqual(['summer', 'winter', 'spring']);
});

test('Easter is on another day every year', () => {
  const on = (year: number, month: number, day: number) => seasonOn(new Date(year, month - 1, day, 12));
  for (const [year, month, sunday] of [
    [2024, 3, 31],
    [2025, 4, 20],
    [2026, 4, 5],
    [2027, 3, 28],
    [2038, 4, 25],
  ] as const) {
    // From Palm Sunday to Easter Monday
    expect([-8, -7, 0, 1, 2].map((days) => on(year, month, sunday + days))).toEqual([
      'spring',
      'easter',
      'easter',
      'easter',
      'spring',
    ]);
  }
});
