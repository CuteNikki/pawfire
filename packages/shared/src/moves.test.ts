import { expect, test } from 'bun:test';

import { packMoves, readMoves, turnsAt } from './moves';
import type { Pose } from './protocol';

test('moves arrive as they were sent, but for a few millimetres', () => {
  const poses: [number, Pose][] = [
    [0, { x: 0, y: 0, z: 0, yaw: 0, speed: 0, grounded: true }],
    [107, { x: -141.237, y: 7.31, z: 150.019, yaw: 2.9, speed: 4.6, grounded: false }],
    [255, { x: 3.3, y: -0.62, z: -88.8, yaw: -12.2, speed: 0.13, grounded: true }],
  ];
  const packed = packMoves({ time: 1234.5, moves: poses });
  const { time, moves } = readMoves(packed.buffer);
  expect(time).toBe(1234.5);
  expect(moves.map(([number]) => number)).toEqual([0, 107, 255]);
  poses.forEach(([, pose], i) => {
    const read = moves[i]?.[1];
    if (!read) throw new Error('One is missing');
    for (const key of ['x', 'y', 'z'] as const) expect(Math.abs(read[key] - pose[key])).toBeLessThan(0.004);
    expect(Math.cos(read.yaw - pose.yaw)).toBeGreaterThan(0.999_999);
    expect(Math.abs(read.speed - pose.speed)).toBeLessThan(0.026);
    expect(read.grounded).toBe(pose.grounded);
  });
});

test('whoever is further away can wait', () => {
  expect(turnsAt(3)).toBe(1);
  expect(turnsAt(50)).toBeGreaterThan(1);
  expect(turnsAt(200)).toBeGreaterThan(turnsAt(50));
});
