import { expect, test } from 'bun:test';

import { mirrored, POSES, REST, Takes, type Action } from './cat-poses';

const ACTIONS = Object.keys(POSES) as Action[];

test('doing something again never looks the same twice in a row, and uses either side unless it lies on one', () => {
  for (const action of ACTIONS) {
    const takes = new Takes();
    const seen = new Set<string>();
    let last = -1;
    for (let i = 0; i < 300; i++) {
      takes.next();
      const { style, side } = takes.update(action, 0.1);
      expect(style).not.toBe(last);
      expect(POSES[action][style]).toBeDefined();
      last = style;
      seen.add(`${style} ${side}`);
    }
    const sides = action === 'lieLeft' || action === 'lieRight' ? 1 : 2;
    expect(seen.size).toBe(POSES[action].length * sides);
  }
});

test('whoever keeps dancing changes their moves, but a jump stays the same until the landing', () => {
  const count = (action: Action) => {
    const takes = new Takes();
    const styles = new Set<number>();
    for (let time = 0; time < 60; time += 0.1) styles.add(takes.update(action, 0.1).style);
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
