import { expect, test } from 'bun:test';
import { readdir } from 'node:fs/promises';
import { basename } from 'node:path';

import { createRandom } from '@campfire/shared';

import { RATE } from './dsp';
import { kindsOf, SOUND_KINDS } from './kinds';
import { cook, filesOf, recipeOf, SOUND_NAMES, type SoundName } from './recipes';

/** The longest any of them may be, in seconds, as all of them stay in memory. */
const LONGEST = 16;

test('every recording is there, and every one that is there is heard and says where it is from', async () => {
  const folder = `${import.meta.dir}/recordings`;
  const used = SOUND_NAMES.flatMap((name) => filesOf(name) ?? []).map((file) => basename(file));
  const there = (await readdir(folder)).filter((file) => file.endsWith('.ogg'));
  expect(there.toSorted()).toEqual(used.toSorted());
  const sources = await Bun.file(`${folder}/README.md`).text();
  for (const file of there) expect(sources).toContain(`| ${file.replace(/-\d+(?=\.ogg)/, '-*')} `);
});

test.each(SOUND_NAMES.filter((name) => !filesOf(name)))(
  '%s is loud enough, has no gaps, and does not click',
  (name) => {
    const { loops = false, variants = 1 } = recipeOf(name);
    for (let variant = 0; variant < variants; variant++) {
      const ears = cook(name, variant, createRandom(variant));
      expect(new Set(ears.map(({ length }) => length)).size).toBe(1);
      for (const samples of ears) {
        const peak = samples.reduce((most, sample) => Math.max(most, Math.abs(sample)), 0);
        expect(peak).toBeCloseTo(1, 3);
        expect(samples.length / RATE).toBeLessThan(LONGEST);
        const jump = Math.abs((samples.at(-1) ?? 0) - (samples[0] ?? 0));
        if (loops) {
          const steps = samples.slice(1).map((sample, i) => Math.abs(sample - (samples[i] ?? 0)));
          // From the end to the beginning is a step as any other
          expect(jump).toBeLessThanOrEqual(steps.reduce((most, step) => Math.max(most, step), 0));
        } else {
          expect(Math.abs(samples[0] ?? 0)).toBeLessThan(0.05);
          expect(Math.abs(samples.at(-1) ?? 0)).toBeLessThan(0.001);
        }
      }
    }
  },
);

test('every sound of the world and of nature can be turned off', () => {
  const inGroups = SOUND_NAMES.filter((name) => ['world', 'nature'].includes(recipeOf(name).group));
  const canBe = new Set<SoundName>(Object.values(SOUND_KINDS).flat());
  expect([...canBe].toSorted()).toEqual(inGroups.toSorted());
});

test('rain in the fire is off without the rain, and without the fire', () => {
  expect(kindsOf('sizzle')).toEqual(['rain', 'fire']);
});
