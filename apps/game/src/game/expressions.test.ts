import { describe, expect, test } from 'bun:test';

import { Expressions, type Mood } from './expressions';

const STEP = 0.05;
const CLOSED = ['closed', 'cozy', 'happy', 'squeezed'];

/** Every face a cat makes in ten minutes, and how much of that its eyes are closed. */
function watch(mood: Mood) {
  const expressions = new Expressions();
  const faces: string[] = [];
  let closed = 0;
  const steps = 600 / STEP;
  for (let i = 0; i < steps; i++) {
    const { eyes, mouth } = expressions.at(mood, 5, i * STEP);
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
    for (let seed = 0; seed < 20; seed++) expect(new Expressions().at('guest', seed, 0).eyes).toBe('up');
  });

  test('a dancing cat keeps changing its face', () => {
    expect(watch('dance').kinds).toBeGreaterThan(7);
  });

  test('an emote shows its own face at once', () => {
    for (let seed = 0; seed < 20; seed++) expect(new Expressions().at('laugh', seed, 0).mouth).toBe('laugh');
  });

  test('everyone sees the same face, whenever they start to watch', () => {
    const whole = new Expressions();
    for (let time = 0; time < 200; time += 0.7) {
      const mood = time % 20 < 10 ? 'idle' : 'sit';
      expect(new Expressions().at(mood, 9, time)).toEqual(whole.at(mood, 9, time));
    }
  });
});
