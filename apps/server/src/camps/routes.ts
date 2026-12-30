import type { BunRequest } from 'bun';

import {
  parseChanged,
  parseCode,
  parseDetails,
  readClientEvent,
  type CampsAnswer,
  type SkyChange,
} from '@campfire/shared';

import type { Visitors } from '../accounts/routes';
import { answer, onlyFrom, parseJson, safely, type Routes } from '../http';
import { isAllowed } from '../words/names';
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

  /** What someone wants their camp to be like. */
  const read = async (request: BunRequest) => {
    const text = await request.text();
    if (text.length > LARGEST) return null;
    const { details, changes } = (parseJson(text) ?? {}) as Record<string, unknown>;
    if (!Array.isArray(changes)) return null;
    return { details, changes: changes.slice(-MOST_CHANGES).map(readClientEvent).filter(isSkyChange) };
  };
  return {
    ...routes,
    '/api/camps': {
      ...routes['/api/camps'],
      POST: onlyFrom(visitors.origin, async (request) => {
        const account = await visitors.accountOf(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const wanted = await read(request);
        const details = parseDetails(wanted?.details);
        if (!wanted || !details) return answer({ error: 'not a camp' }, 400);
        if (!isAllowed(details.name)) return answer({ error: 'not a name' }, 422);
        const camp = await camps.create(account, details, wanted.changes);
        return camp ? answer(camp, 201) : answer({ error: 'already has one' }, 409);
      }),
    },
    // No code looks like this
    '/api/camps/mine': {
      GET: safely(async (request) => {
        const account = await visitors.accountOf(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const own = await camps.own(account);
        return own ? answer(own) : answer({ error: 'has none' }, 404);
      }),
      PUT: onlyFrom(visitors.origin, async (request) => {
        const account = await visitors.accountOf(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const wanted = await read(request);
        // Without any, only its sky changes
        const details = wanted?.details === undefined ? null : parseDetails(wanted.details);
        const changed = parseChanged(wanted?.details);
        if (!wanted || (wanted.details !== undefined && !details)) return answer({ error: 'not a camp' }, 400);
        if (details && (changed?.includes('name') ?? true) && !isAllowed(details.name))
          return answer({ error: 'not a name' }, 422);
        const own = await camps.own(account, details, wanted.changes, changed);
        return own ? answer(own) : answer({ error: 'has none' }, 404);
      }),
    },
  };
}
