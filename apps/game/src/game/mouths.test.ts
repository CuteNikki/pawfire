import { describe, expect, test } from 'bun:test';

import { MOUTHS } from '@campfire/shared';

import { MOUTH_SHAPES, mouthKind, mouthLayers, type MouthKind } from './mouths';

const KINDS: MouthKind[] = [...MOUTHS, 'teeth'];
const ALL = KINDS.flatMap((kind) =>
  MOUTH_SHAPES.map((shape) => ({ name: `${shape} of ${kind}`, shape, layers: mouthLayers(shape, kind) })),
);

describe('mouths', () => {
  test('teeth never go past the edge of a mouth', () => {
    for (const { name, layers } of ALL) {
      const open = layers.find(({ fill }) => fill === 'mouth')?.path;
      for (const { fill, within } of layers) {
        if (fill !== 'tooth') continue;
        expect(`${name}: ${within ? 'cut off' : 'free'}`).toBe(`${name}: cut off`);
        if (open) expect(`${name}: ${within === open}`).toBe(`${name}: true`);
      }
    }
  });

  test('lines go over what is in a mouth, and only a tongue that is out goes over them', () => {
    for (const { name, shape, layers } of ALL) {
      const free = layers.filter(({ fill, within }) => fill === 'tongue' && !within);
      expect(`${name}: ${free.length > 0 && shape !== 'blep'}`).toBe(`${name}: false`);
      const edge = layers.findLastIndex(({ fill, within, line }) => !fill && !within && (line ?? 0) > 1.5);
      const inside = layers.findLastIndex(({ within }) => within);
      expect(`${name}: ${inside < edge}`).toBe(`${name}: true`);
    }
  });

  test('each does something else with its tongue out than when nothing happens', () => {
    for (const kind of KINDS) {
      const [rest, out] = [mouthLayers('smile', kind), mouthLayers('blep', kind)];
      expect(out).not.toEqual(rest);
      expect(out.some(({ fill }) => fill === 'tongue')).toBe(true);
      // One that shows it anyway opens up for that
      if (rest.some(({ fill }) => fill === 'tongue')) expect(out[0]?.fill).toBe('mouth');
    }
  });

  test('a fang is two front teeth for those with some', () => {
    expect(mouthKind('fang', 'bunny')).toBe('teeth');
    expect(mouthKind('fang', 'cat')).toBe('fang');
    expect(mouthKind('fangs', 'mouse')).toBe('fangs');
  });
});
