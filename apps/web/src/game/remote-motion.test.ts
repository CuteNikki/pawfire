import { expect, test } from 'bun:test';

import type { Pose } from '@campfire/shared';

import { PLAYBACK_DELAY, RemoteMotion, ServerClock, turn } from './remote-motion';

const pose = (x: number, yaw = 0): Pose => ({ x, y: 0, z: 0, yaw, speed: 0, grounded: true });

test('fills in the way between two positions', () => {
  const motion = new RemoteMotion(pose(0));
  motion.add(1000, pose(1));
  motion.add(1066, pose(2));
  expect(motion.at(1033).x).toBeCloseTo(1.5);
  expect(motion.at(5000).x).toBe(2);
});

test('someone who stood still sets off right before their first move, not slowly all along', () => {
  const motion = new RemoteMotion(pose(0));
  motion.add(1000, pose(0));
  motion.add(9000, pose(1));
  expect(motion.at(5000).x).toBe(0);
  expect(motion.at(9000).x).toBe(1);
});

test('someone who just appeared stays put until their first move is due', () => {
  const motion = new RemoteMotion(pose(3));
  motion.add(1000, pose(4));
  expect(motion.at(850).x).toBe(3);
  expect(motion.at(-50).x).toBe(3);
});

test('messages out of order are left out', () => {
  const motion = new RemoteMotion(pose(0));
  motion.add(1000, pose(1));
  motion.add(900, pose(9));
  expect(motion.at(2000).x).toBe(1);
});

test('turns the short way around', () => {
  expect(turn(3, -3)).toBeCloseTo(Math.PI * 2 - 6);
  expect(turn(-3, 3)).toBeCloseTo(6 - Math.PI * 2);
  expect(turn(0.2, 0.5)).toBeCloseTo(0.3);
  expect(turn(20, 20)).toBeCloseTo(0);
});

test('the clock follows the fastest message', () => {
  const clock = new ServerClock();
  clock.sync(10_000, 100);
  clock.sync(10_050, 250);
  expect(clock.playbackTime(300)).toBeCloseTo(10_200 - PLAYBACK_DELAY, 0);
});
