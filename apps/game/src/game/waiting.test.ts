import { expect, test } from 'bun:test';

import { randomLook, type Player } from '@campfire/shared';

import { Waiting } from './waiting';

const playerAt = (number: number, x: number): Player => ({
  id: `p${number}`,
  number,
  name: `p${number}`,
  isOwner: false,
  role: null,
  look: randomLook(),
  pose: { x, y: 0, z: 0, yaw: 0, speed: 0, grounded: true },
  emote: 'sit',
  dance: null,
  floatie: false,
  light: false,
  fishing: null,
  carries: null,
  snack: null,
  snowball: false,
});

test('whoever is closest comes first, as they are by then', () => {
  const waiting = new Waiting();
  waiting.add([playerAt(0, 9), playerAt(1, 2), playerAt(2, 5)], { x: 0, z: 0 });
  expect(waiting.take()?.id).toBe('p1');
  waiting.handle({ type: 'left', id: 'p2' });
  expect(waiting.isEmpty).toBe(false);
  waiting.handle({ type: 'light', id: 'p0', on: true });
  const pose = { x: 8, y: 0, z: 0, yaw: 0, speed: 2, grounded: true };
  waiting.handle({ type: 'moves', time: 1, moves: [[0, pose]] });
  expect(waiting.take()).toMatchObject({ id: 'p0', light: true, emote: null, pose });
  expect(waiting.take()).toBeUndefined();
  expect(waiting.isEmpty).toBe(true);
});
