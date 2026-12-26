import type { Season } from '@campfire/shared';

import { CHRISTMAS } from './christmas';
import { EASTER } from './easter';
import { HALLOWEEN } from './halloween';
import { NEW_YEAR } from './new-year';
import type { Festivity } from './parts';
import { PRIDE } from './pride';
import { VALENTINES } from './valentines';
import { WINTER } from './winter';

/** What only stands at the camp for part of the year. */
export const FESTIVITIES: Record<Season, Festivity | null> = {
  spring: null,
  summer: null,
  fall: null,
  winter: WINTER,
  valentines: VALENTINES,
  easter: EASTER,
  pride: PRIDE,
  halloween: HALLOWEEN,
  christmas: CHRISTMAS,
  newyear: NEW_YEAR,
};
