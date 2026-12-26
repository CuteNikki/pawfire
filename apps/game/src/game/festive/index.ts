import type { Season } from '@campfire/shared';

import { CHRISTMAS } from './christmas';
import type { Festivity } from './parts';
import { WINTER } from './winter';

/** What only stands at the camp for part of the year. */
export const FESTIVITIES: Partial<Record<Season, Festivity>> = { winter: WINTER, christmas: CHRISTMAS };
