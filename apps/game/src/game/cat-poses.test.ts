import { expect, test } from 'bun:test';

import { DANCE_MOVES, LYING } from '@campfire/shared';

import { Change, Choreography, mirrored, POSES, REST, Takes, type Action, type Joints } from './cat-poses';

const ACTIONS = Object.keys(POSES) as Action[];

test('a dance looks the same to everyone, whenever they start watching', () => {
  const dance = { seed: 1234, since: 0 };
  const whole = new Choreography(dance);
  const moves = new Set<string>();
  for (let time = 0; time < 300; time += 0.7) {
    const { style, side } = whole.at(time);
    moves.add(`${style} ${side}`);
    const late = new Choreography(dance).at(time);
    expect([late.style, late.side]).toEqual([style, side]);
  }
  expect(moves.size).toBe(POSES.dance.length * 2);
});

test('there is a dance of nothing but one move, for each of them', () => {
  expect(POSES.dance).toHaveLength(DANCE_MOVES.length);
  for (const seed of DANCE_MOVES.keys()) {
    const dance = new Choreography({ seed, since: 0 });
    for (let time = 0; time < 60; time += 1.3) expect(dance.at(time).style).toBe(seed);
  }
});

test('doing something again never looks the same twice in a row, and uses either side where it can', () => {
  for (const action of ACTIONS) {
    const takes = new Takes();
    const seen = new Set<string>();
    let last = -1;
    let before = '';
    for (let i = 0; i < 6000; i++) {
      const { style, side } = takes.update(action, 1, i / 2, Math.floor(i / 8));
      if (`${style} ${side}` === before) continue;
      before = `${style} ${side}`;
      expect(style).not.toBe(last);
      expect(POSES[action][style]).toBeDefined();
      last = style;
      seen.add(`${style} ${side}`);
    }
    const sides = ['lieLeft', 'lieRight', 'sleep', 'hug'].includes(action) ? 1 : 2;
    expect(seen.size).toBe(POSES[action].length * sides);
  }
});

test('whoever keeps dancing changes their moves, but a jump stays the same until the landing', () => {
  const count = (action: Action) => {
    const takes = new Takes();
    const styles = new Set<number>();
    for (let time = 0; time < 60; time += 0.1) styles.add(takes.update(action, 1, time, 0).style);
    return styles.size;
  };
  expect(count('dance')).toBeGreaterThan(3);
  expect(count('jump')).toBe(1);
});

test('a mirrored pose mirrored again is the same pose', () => {
  for (const action of ACTIONS) {
    for (const take of POSES[action]) {
      const pose = { ...REST };
      take(pose, 0.37, 0.8);
      expect(mirrored(mirrored(pose))).toEqual(pose);
    }
  }
});

const poseOf = (action: Action) => {
  const pose = { ...REST };
  POSES[action][0]?.(pose, 0.4, 0);
  return action === 'lieRight' ? mirrored(pose) : pose;
};

test('every change starts in one pose and ends in the next', () => {
  for (const before of ACTIONS) {
    for (const after of ACTIONS) {
      const [from, to] = [poseOf(before), poseOf(after)];
      const near = (pose: Joints, other: Joints) => {
        for (const key of Object.keys(REST) as (keyof Joints)[]) {
          if (key === 'roll') expect(Math.cos(pose.roll - other.roll)).toBeCloseTo(1);
          else expect(pose[key]).toBeCloseTo(other[key]);
        }
      };
      const change = new Change(from, before, after);
      near(change.update(to, 0), from);
      near(change.update(to, 2), to);
      expect(change.progress).toBe(1);
    }
  }
});

test('rolling over always goes the same way around', () => {
  LYING.forEach((onto, i) => {
    const before = LYING.at(i - 1) as Action;
    const from = poseOf(before);
    expect(from.roll - new Change(from, before, onto).update(poseOf(onto), 2).roll).toBeCloseTo(Math.PI / 2);
  });
});
