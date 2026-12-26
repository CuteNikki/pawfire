import { expect, test } from 'bun:test';

import { FrameLog } from './frame-log';

/** With frames of these lengths, one right after the other. Returns when the last one was. */
function logOf(gaps: number[]) {
  const log = new FrameLog();
  let now = 0;
  log.add(now, 0, 0, 0);
  for (const gap of gaps) log.add((now += gap), gap, 2, 1);
  return { log, now };
}

test('counts the frames of the last second, and what they took', () => {
  const { log, now } = logOf(Array(300).fill(10));
  expect(log.fps(now)).toBe(100);
  expect(log.read(now)).toEqual({ fps: 100, low: 100, slowest: 10, work: 2, drawing: 1 });
});

test('finds the slow ones between many fast ones', () => {
  const gaps = Array(200).fill(10);
  gaps[50] = gaps[120] = 50;
  const { log, now } = logOf(gaps);
  expect(log.read(now)).toMatchObject({ low: 20, slowest: 50 });
});

test('a slow one takes as much room as it took time', () => {
  const { log, now } = logOf([10, 10, 40, 10, 10]);
  expect([...log.worst(now, 80, 8)]).toEqual([10, 10, 40, 40, 40, 40, 10, 10]);
});

test('being away for a while is not a slow frame', () => {
  const { log, now } = logOf([10, 10]);
  log.clear();
  log.add(now + 5000, 5000, 2, 1);
  log.add(now + 5010, 10, 2, 1);
  expect(log.read(now + 5010)).toMatchObject({ fps: 1, slowest: 10 });
});

test('what was slow until someone returned does not count, and neither does the moment after', () => {
  const { log, now } = logOf(Array(100).fill(10));
  log.settle(now);
  let time = now;
  const run = (gap: number, count: number) => {
    for (let i = 0; i < count; i++) log.add((time += gap), gap, 2, 1);
  };
  run(17, 30);
  expect(log.read(time)).toMatchObject({ low: 0, slowest: 0 });
  run(3, 300);
  expect(log.read(time)).toMatchObject({ low: 333, slowest: 3 });
});

test('there is nothing to tell without any', () => {
  expect(new FrameLog().read(0)).toEqual({ fps: 0, low: 0, slowest: 0, work: 0, drawing: 0 });
});

test('goes on for longer than it remembers', () => {
  const { log, now } = logOf(Array(9000).fill(2));
  expect(log.read(now)).toMatchObject({ fps: 500, slowest: 2 });
});
