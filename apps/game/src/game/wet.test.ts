import { describe, expect, test } from 'bun:test';

import { Wet } from './wet';

/** Lets time pass, at 60 frames a second. */
function pass(wet: Wet, seconds: number, { depth = 0, walking = false } = {}) {
  let hardest = 0;
  for (let time = 0; time < seconds; time += 1 / 60) {
    wet.update(depth, true, walking, 1 / 60);
    if (!depth) hardest = Math.max(hardest, wet.shaking);
  }
  return hardest;
}

describe('getting wet', () => {
  test.each([
    [0.1, 'feet'],
    [0.35, 'belly'],
    [0.6, 'all'],
  ] as const)('%d m deep, it shakes its %s', (depth, soaked) => {
    const wet = new Wet();
    pass(wet, 0.5, { depth });
    expect(wet.isDripping).toBe(false);
    pass(wet, 0.1);
    expect(wet.soaked).toBe(soaked);
    expect(wet.isDripping).toBe(true);
    expect(pass(wet, 3)).toBeGreaterThan(0.95);
    expect(wet.isDripping).toBe(false);
  });

  test('all of it stays wet on the way out through the shallows', () => {
    const wet = new Wet();
    for (const depth of [0.1, 0.35, 0.6, 0.35, 0.1]) pass(wet, 0.3, { depth });
    pass(wet, 0.1);
    expect(wet.soaked).toBe('all');
  });

  test('a fire dries it at once', () => {
    const wet = new Wet();
    pass(wet, 0.5, { depth: 0.1 });
    pass(wet, 0.1);
    wet.dry();
    expect(wet.isDripping).toBe(false);
    expect(pass(wet, 3)).toBe(0);
  });

  test('once dry, it starts over', () => {
    const wet = new Wet();
    pass(wet, 0.5, { depth: 0.6 });
    pass(wet, 4);
    pass(wet, 0.5, { depth: 0.1 });
    expect(wet.soaked).toBe('feet');
  });

  test('feet wait until it stands still, and dry on a long walk', () => {
    const wet = new Wet();
    pass(wet, 0.5, { depth: 0.1 });
    expect(pass(wet, 1, { walking: true })).toBe(0);
    expect(pass(wet, 3)).toBeGreaterThan(0.95);

    pass(wet, 0.5, { depth: 0.1 });
    pass(wet, 2.5, { walking: true });
    expect(pass(wet, 3)).toBe(0);
  });

  test('whoever walks off while shaking them does not start over', () => {
    const wet = new Wet();
    pass(wet, 0.5, { depth: 0.1 });
    expect(pass(wet, 0.8)).toBeGreaterThan(0.9);
    expect(pass(wet, 0.5, { walking: true })).toBe(0);
    expect(pass(wet, 3)).toBe(0);
  });

  describe('in the rain', () => {
    const rain = (wet: Wet, seconds: number, { rained = 'none' as 'none' | 'falls' | 'roof', free = true } = {}) => {
      let hardest = 0;
      for (let time = 0; time < seconds; time += 1 / 60) {
        wet.update(0, true, false, 1 / 60);
        wet.weather(rained, free, 1 / 60);
        hardest = Math.max(hardest, wet.shaking);
      }
      return hardest;
    };

    test('it shakes itself once that is over, and only once', () => {
      const wet = new Wet();
      expect(rain(wet, 15, { rained: 'falls' })).toBe(0);
      expect(rain(wet, 7)).toBeGreaterThan(0.95);
      expect(wet.soaked).toBe('all');
      expect(rain(wet, 60)).toBe(0);
    });

    test('under a roof it does so at once', () => {
      const wet = new Wet();
      rain(wet, 5, { rained: 'falls' });
      expect(rain(wet, 0.7, { rained: 'roof' })).toBeGreaterThan(0.95);
    });

    test('a few drops are nothing', () => {
      const wet = new Wet();
      rain(wet, 2, { rained: 'falls' });
      expect(rain(wet, 20)).toBe(0);
    });

    test('it waits until it has the time, but dries by itself', () => {
      const wet = new Wet();
      rain(wet, 15, { rained: 'falls' });
      expect(rain(wet, 10, { free: false })).toBe(0);
      expect(rain(wet, 3)).toBeGreaterThan(0.95);

      rain(wet, 15, { rained: 'falls' });
      rain(wet, 60, { free: false });
      expect(rain(wet, 20)).toBe(0);
    });
  });

  describe('in a puddle', () => {
    /** Its feet are in one for a while, in the rain or not. */
    const stand = (
      wet: Wet,
      seconds: number,
      { puddle = false, rained = 'none' as 'none' | 'falls' | 'roof' } = {},
    ) => {
      let hardest = 0;
      for (let time = 0; time < seconds; time += 1 / 60) {
        wet.update(0, true, false, 1 / 60);
        wet.puddle(puddle, false, 1 / 60);
        wet.weather(rained, true, 1 / 60);
        hardest = Math.max(hardest, wet.shaking);
      }
      return hardest;
    };

    test('its feet get wet, and are shaken once they are out of it, rain or not', () => {
      for (const rained of ['none', 'falls'] as const) {
        const wet = new Wet();
        expect(stand(wet, 3, { puddle: true, rained })).toBe(0);
        expect(stand(wet, 3, { rained })).toBeGreaterThan(0.95);
        expect(wet.soaked).toBe('feet');
      }
    });

    test('a quick step or two leave them dry, but not a jump, or many steps', () => {
      const wet = new Wet();
      stand(wet, 0.4, { puddle: true });
      stand(wet, 0.3);
      stand(wet, 0.4, { puddle: true });
      expect(stand(wet, 3)).toBe(0);

      for (let i = 0; i < 4; i++) {
        stand(wet, 0.4, { puddle: true });
        stand(wet, 0.1);
      }
      expect(stand(wet, 3)).toBeGreaterThan(0.95);

      stand(wet, 5);
      wet.puddle(true, true, 1 / 60);
      expect(stand(wet, 3)).toBeGreaterThan(0.95);
    });

    test('it still shakes all of it once the rain is over, even in there', () => {
      const wet = new Wet();
      stand(wet, 12, { puddle: true, rained: 'falls' });
      expect(stand(wet, 7, { puddle: true })).toBeGreaterThan(0.95);
      expect(wet.soaked).toBe('feet');
    });
  });

  test('it never shakes without getting wet', () => {
    expect(pass(new Wet(), 5)).toBe(0);
  });
});
