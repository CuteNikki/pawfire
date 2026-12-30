import { cleanText, MAX_NAME_LENGTH } from '@campfire/shared';

import { NAMES } from './hateful-words';
import { findHateful } from './word-filter';

/** What someone is called for the others, if they have no name yet, or one that isn't allowed. Nobody is kept from playing for that. */
const SOMEONE = 'Someone';
/** The same for a camp from before names were looked at. */
const CAMP = 'Camp';

/** What someone is called for the others, whose account may also be gone. */
export function nameIn(name: string | null | undefined) {
  const cleaned = cleanText(name ?? '', MAX_NAME_LENGTH);
  return cleaned && isAllowed(cleaned) ? cleaned : SOMEONE;
}

export const campNameIn = (name: string) => (isAllowed(name) ? name : CAMP);

/** Whether a player or a camp can be called like that. With a number, such as "Kike 7", it's still a name. */
export const isAllowed = (name: string) =>
  NAMES.includes(
    name
      .toLowerCase()
      .replace(/'s camp$/, '')
      .replace(/ ?\d+$/, ''),
  ) || findHateful(name) === null;
