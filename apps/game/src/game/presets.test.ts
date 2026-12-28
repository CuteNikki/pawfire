import { describe, expect, test } from 'bun:test';

import { fitting, olderLook, parseLook, sameLook, SPECIES } from '@campfire/shared';

import { PRESETS } from './presets';

const EACH = 28;

describe('the characters to start with', () => {
  for (const species of SPECIES) {
    const all = PRESETS[species];

    test(`there are as many for a ${species} as for the others, each only once`, () => {
      expect(all).toHaveLength(EACH);
      expect(new Set(all.map(({ name }) => name)).size).toBe(EACH);
      for (const [i, one] of all.entries()) {
        expect([one.name, all.slice(i + 1).find((other) => sameLook(one.look, other.look))]).toEqual([
          one.name,
          undefined,
        ]);
      }
    });

    test(`those for a ${species} are whole looks that go together`, () => {
      for (const { look } of all) {
        expect(look.species).toBe(species);
        expect(parseLook(look)).toEqual(look);
        expect(fitting(look)).toEqual(look);
      }
    });

    test(`servers from before can take those for a ${species}, too`, () => {
      for (const { look } of all) {
        const older = olderLook(look);
        expect(parseLook(older)).toEqual(older);
        expect(olderLook(older)).toEqual(older);
        expect([older.species, older.pattern, older.neck]).toEqual([look.species, look.pattern, look.neck]);
      }
    });
  }
});
