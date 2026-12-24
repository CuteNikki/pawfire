import { describe, expect, test } from 'bun:test';

import { Expressions, type Mood } from './expressions';

const STEP = 0.05;
const CLOSED = ['closed', 'cozy', 'happy', 'squeezed'];

/** Every face a cat makes in ten minutes, and how much of that its eyes are closed. */
function watch(mood: Mood) {
  const expressions = new Expressions();
  expressions.start(mood);
  const faces: string[] = [];
  let closed = 0;
  const steps = 600 / STEP;
  for (let i = 0; i < steps; i++) {
    const { eyes, mouth } = expressions.update(mood, STEP);
    if (CLOSED.includes(eyes)) closed++;
    if (faces.at(-1) !== `${eyes} ${mouth}`) faces.push(`${eyes} ${mouth}`);
  }
  return { kinds: new Set(faces).size, changes: faces.length, closed: closed / steps };
}

describe('expressions', () => {
  test('a sitting cat makes many faces, with its eyes open most of the time', () => {
    const { kinds, changes, closed } = watch('sit');
    expect(kinds).toBeGreaterThan(10);
    expect(changes).toBeGreaterThan(150);
    expect(closed).toBeLessThan(0.35);
  });

  test('a cat with a butterfly on its head looks up at once', () => {
    for (let i = 0; i < 20; i++) {
      const expressions = new Expressions();
      expressions.start('idle');
      expect(expressions.update('guest', STEP).eyes).toBe('up');
    }
  });

  test('a dancing cat keeps changing its face', () => {
    expect(watch('dance').kinds).toBeGreaterThan(7);
  });

  test('an emote shows its own face at once, and ends with it', () => {
    const expressions = new Expressions(() => 0);
    expressions.start('laugh');
    expect(expressions.update('laugh', STEP).mouth).toBe('laugh');
    expect(expressions.update('idle', STEP)).toMatchObject({ eyes: 'open', mouth: 'smile' });
  });
});
