import { expect, test } from 'bun:test';

import { Ping } from './ping';

test('a ping is how long answers take, and goes up while one is missing', () => {
  const clock = { now: 0 };
  let asked = 0;
  const ping = new Ping(
    () => asked++,
    () => clock.now,
  );
  const answerIn = (ms: number) => {
    ping.measure();
    clock.now += ms;
    ping.answered();
  };
  expect(ping.delay).toBeNull();
  // An answer to nothing
  ping.answered();
  expect(ping.delay).toBeNull();
  answerIn(40);
  expect(ping.delay).toBe(40);
  answerIn(80);
  expect(ping.delay).toBe(60);

  ping.measure();
  ping.measure();
  expect(asked).toBe(3);
  clock.now += 30;
  expect(ping.delay).toBe(60);
  clock.now += 5000;
  expect(ping.delay).toBe(5030);
});
