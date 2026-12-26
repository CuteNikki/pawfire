import { expect, test } from 'bun:test';

import { SEASONS } from '@campfire/shared';

import { FESTIVITIES } from './festive';
import { extras } from './here';

test('everything that stands at the camp for part of the year looks like something', () => {
  for (const season of SEASONS) {
    const kinds = new Set<string>(extras.in(season).map(({ kind }) => kind));
    // Balloons move, so they aren't made with the rest
    kinds.delete('balloons');
    const made: string[] = Object.keys(FESTIVITIES[season]?.make ?? {});
    expect([season, [...kinds].toSorted()]).toEqual([season, made.toSorted()]);
  }
});
