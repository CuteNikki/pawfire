import { afterEach, beforeEach, expect, jest, test } from 'bun:test';

import { Typing } from './typing';

beforeEach(() => void jest.useFakeTimers());
afterEach(() => void jest.useRealTimers());

function setup() {
  const told: [boolean, string | undefined][] = [];
  return { told, typing: new Typing((on, to) => told.push([on, to])) };
}

test('it is only told when something changes', () => {
  const { told, typing } = setup();
  typing.write(null);
  typing.write('everyone');
  typing.write('everyone');
  typing.write({ id: 'ben' });
  typing.write({ id: 'ben' });
  typing.write(null);
  expect(told).toEqual([
    [true, undefined],
    [true, 'ben'],
    [false, undefined],
  ]);
});

test('whoever pauses for long is not writing anymore', () => {
  const { told, typing } = setup();
  typing.write('everyone');
  jest.advanceTimersByTime(4000);
  typing.write('everyone');
  jest.advanceTimersByTime(4000);
  expect(told.length).toBe(1);
  jest.advanceTimersByTime(2000);
  expect(told.at(-1)).toEqual([false, undefined]);
  typing.write('everyone');
  expect(told.at(-1)).toEqual([true, undefined]);
});
