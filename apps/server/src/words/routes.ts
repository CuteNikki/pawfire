import { cleanText, MAX_CAMP_NAME_LENGTH } from '@campfire/shared';

import { addressOf } from '../address';
import { answer, parseJson, safely, type Routes } from '../http';
import { perMinute } from '../rate-limit';
import { isAllowed } from './names';

/** How many names can be asked about in a minute, from one address. The game asks once someone has stopped typing. */
const ASKED = 120;
/** The most that's read, in bytes. */
const LARGEST = 1024;

/** Tells the game whether a player or a camp can be called something, for it to say so where that's typed. */
export function nameRoutes(proxies: number): Routes {
  const asked = perMinute(ASKED);
  return {
    '/api/name': {
      POST: safely(async (request, server) => {
        const address = addressOf(request, server.requestIP(request)?.address, proxies);
        if (asked.isOver(address)) return answer({ error: 'too often' }, 429);
        asked.add(address);
        const text = await request.text();
        const { name } = (text.length > LARGEST ? {} : (parseJson(text) ?? {})) as Record<string, unknown>;
        if (typeof name !== 'string') return answer({ error: 'not a name' }, 400);
        // The longest that anything can be called
        return answer({ isAllowed: isAllowed(cleanText(name, MAX_CAMP_NAME_LENGTH)) });
      }),
    },
  };
}
