import type { BunRequest } from 'bun';

import { parseCode, parseDetails, readClientEvent, type CampsAnswer, type SkyChange } from '@campfire/shared';

import type { Visitors } from '../accounts/routes';
import { answer, onlyFrom, parseJson, safely, type Routes } from '../http';
import type { Camps } from './camps';

/** The most a new camp can be, in bytes, and how many changes to its sky are looked at. */
const LARGEST = 16_384;
const MOST_CHANGES = 100;

const isSkyChange = (event: ReturnType<typeof readClientEvent>): event is SkyChange =>
  event !== null && ['time', 'weather', 'season', 'rule'].includes(event.type);

/** What there is to join, and making one's own for those with an account. */
export function campRoutes(camps: Camps, visitors: Visitors | null): Routes {
  const routes: Routes = {
    '/api/camps': {
      GET: safely(async (request) => {
        const account = await visitors?.accountOf(request);
        const mine = account ? await camps.ownedBy(account) : null;
        return answer({ camps: camps.list(), mine } satisfies CampsAnswer);
      }),
    },
    '/api/camps/:code': {
      GET: safely(async (request) => {
        const code = parseCode((request as BunRequest<'/api/camps/:code'>).params.code);
        const camp = code && (await camps.look(code));
        return camp ? answer(camp) : answer({ error: 'no such camp' }, 404);
      }),
    },
  };
  if (!visitors) return routes;
  return {
    ...routes,
    '/api/camps': {
      ...routes['/api/camps'],
      POST: onlyFrom(visitors.origin, async (request) => {
        const account = await visitors.accountOf(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const text = await request.text();
        if (text.length > LARGEST) return answer({ error: 'too large' }, 413);
        const { details: wanted, changes } = (parseJson(text) ?? {}) as Record<string, unknown>;
        const details = parseDetails(wanted);
        if (!details || !Array.isArray(changes)) return answer({ error: 'not a camp' }, 400);
        const camp = await camps.create(
          account,
          details,
          changes.slice(-MOST_CHANGES).map(readClientEvent).filter(isSkyChange),
        );
        return camp ? answer(camp, 201) : answer({ error: 'already has one' }, 409);
      }),
    },
  };
}
