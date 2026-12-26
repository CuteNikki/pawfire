import type { BunRequest } from 'bun';

import {
  BROWSER_HEADER,
  parseBrowser,
  type PartyInviteResult,
  type PartyJoinResult,
  type PublicParty,
} from '@campfire/shared';

import { countAsking, isId, readBody } from '../accounts/requests';
import type { Visitors } from '../accounts/routes';
import { guestOf } from '../friends/guests';
import { answer, onlyFrom, safely, type Handler, type Routes } from '../http';
import type { Parties } from './parties';

/** What someone can do about their party, and those they're invited to. They hear what it's like by themselves. */
export function partyRoutes(parties: Parties, visitors: Visitors): Routes {
  const isTooOften = countAsking();
  type Handle = (account: string, request: BunRequest) => Response | Promise<Response>;
  /** For those with an account, and guests while they have the game open. */
  const known = (handle: Handle) => async (request: BunRequest) => {
    const guest = guestOf(parseBrowser(request.headers.get(BROWSER_HEADER)));
    const who = (await visitors.accountOf(request)) ?? (guest && parties.isThere(guest) ? guest : null);
    return who ? handle(who, request) : answer({ error: 'not playing' }, 401);
  };
  const mine = (handle: Handle): Handler => onlyFrom(visitors.origin, known(handle));
  const about = (handle: (account: string, id: string) => Response) =>
    mine((account, request) => {
      const { id } = (request as BunRequest<'/api/party/members/:id'>).params;
      return isId(id) ? handle(account, id) : answer({ error: 'nobody meant' }, 404);
    });
  const worked = (did: boolean) => (did ? answer({}) : answer({ error: 'not possible' }, 404));

  return {
    '/api/party': {
      POST: mine((account) => worked(parties.create(account))),
      PUT: mine(async (account, request) => {
        const { comesAlong, isPublic } = await readBody(request);
        if (typeof comesAlong === 'boolean') return worked(parties.setComesAlong(account, comesAlong));
        if (typeof isPublic === 'boolean') return worked(parties.setPublic(account, isPublic));
        return answer({ error: 'nothing to change' }, 400);
      }),
      DELETE: mine((account) => {
        parties.quit(account);
        return answer({});
      }),
    },
    '/api/party/end': { POST: mine((account) => worked(parties.end(account))) },
    '/api/party/call': {
      POST: mine((account) =>
        isTooOften(account) ? answer({ error: 'too often' }, 429) : worked(parties.bring(account)),
      ),
    },
    '/api/party/members/:id': { DELETE: about((account, id) => worked(parties.remove(account, id))) },
    '/api/party/members/:id/promote': { POST: about((account, id) => worked(parties.promote(account, id))) },
    '/api/party/invites': {
      POST: mine(async (account, request) => {
        const { who } = await readBody(request);
        if (!isId(who)) return answer({ error: 'nobody meant' }, 400);
        if (isTooOften(account)) return answer({ error: 'too often' }, 429);
        return answer({ result: (await parties.invite(account, who)) satisfies PartyInviteResult });
      }),
    },
    '/api/party/invites/:id': {
      DELETE: about((account, id) => {
        parties.decline(account, id);
        return answer({});
      }),
    },
    '/api/parties': {
      GET: safely(known((account) => answer({ parties: parties.listFor(account) satisfies PublicParty[] }))),
      POST: mine(async (account, request) => {
        const { who } = await readBody(request);
        if (!isId(who)) return answer({ error: 'nobody meant' }, 400);
        return answer({ result: (await parties.joinWith(account, who)) satisfies PartyJoinResult });
      }),
    },
    '/api/parties/:id': {
      PUT: about((account, id) => answer({ result: parties.join(account, id) satisfies PartyJoinResult })),
    },
  };
}
