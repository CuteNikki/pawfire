import { expect, test } from 'bun:test';

import { Seats } from './seats';

/** Someone's tabs, and which of them were sent out. */
function open() {
  const seats = new Seats();
  const closed: string[] = [];
  const take = (id: string, was?: string) => seats.take('maple', { id, close: () => closed.push(id) }, was);
  return { seats, closed, take };
}

test('an account plays in the tab it went to last', () => {
  const { seats, closed, take } = open();
  expect(take('first')).toBe(true);
  expect(take('second')).toBe(true);
  expect(closed).toEqual(['first']);
  // The first one leaving doesn't free the seat of the second one
  seats.leave('maple', 'first');
  take('third');
  expect(closed).toEqual(['first', 'second']);
});

test('others play on', () => {
  const { seats, closed, take } = open();
  take('first');
  seats.take('hazel', { id: 'other', close: () => closed.push('other') });
  expect(closed).toEqual([]);
});

test('a tab that comes back by itself goes on, unless they play somewhere else by now', () => {
  const { closed, take } = open();
  take('first');
  expect(take('again', 'first')).toBe(true);
  expect(closed).toEqual(['first']);
  take('phone');
  expect(take('back', 'again')).toBe(false);
  expect(closed).toEqual(['first', 'again']);
});
