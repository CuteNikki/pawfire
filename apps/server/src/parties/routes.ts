import type { BunRequest } from 'bun';

import type { PartyInviteResult, PartyJoinResult } from '@campfire/shared';

import { countAsking, isId, readBody, signedIn } from '../accounts/requests';
import type { Visitors } from '../accounts/routes';
import { answer, onlyFrom, type Handler, type Routes } from '../http';
import type { Parties } from './parties';

/** What someone can do about their party, and those they're invited to. They hear what it's like by themselves. */
export function partyRoutes(parties: Parties, visitors: Visitors): Routes {
  const isTooOften = countAsking();
  const mine = (handle: (account: string, request: BunRequest) => Response | Promise<Response>): Handler =>
    onlyFrom(visitors.origin, signedIn(visitors, handle));
  const about = (handle: (account: string, id: string) => Response) =>
    mine((account, request) => {
      const { id } = (request as BunRequest<'/api/party/members/:id'>).params;
      return isId(id) ? handle(account, id) : answer({ error: 'nobody meant' }, 404);
    });
  const worked = (did: boolean) => (did ? answer({}) : answer({ error: 'not possible' }, 404));

  return {
    '/api/party': {
      PUT: mine(async (account, request) => {
        const { comesAlong } = await readBody(request);
        if (typeof comesAlong !== 'boolean') return answer({ error: 'nothing to change' }, 400);
        return worked(parties.setComesAlong(account, comesAlong));
      }),
      DELETE: mine((account) => {
        parties.quit(account);
        return answer({});
      }),
    },
    '/api/party/call': {
      POST: mine((account) =>
        isTooOften(account) ? answer({ error: 'too often' }, 429) : worked(parties.bring(account)),
      ),
    },
    '/api/party/members/:id': { DELETE: about((account, id) => worked(parties.remove(account, id))) },
    '/api/party/members/:id/promote': { POST: about((account, id) => worked(parties.promote(account, id))) },
    '/api/party/invites': {
      POST: mine(async (account, request) => {
        const { friend } = await readBody(request);
        if (!isId(friend)) return answer({ error: 'nobody meant' }, 400);
        if (isTooOften(account)) return answer({ error: 'too often' }, 429);
        return answer({ result: (await parties.invite(account, friend)) satisfies PartyInviteResult });
      }),
    },
    '/api/party/invites/:id': {
      PUT: about((account, id) => answer({ result: parties.join(account, id) satisfies PartyJoinResult })),
      DELETE: about((account, id) => {
        parties.decline(account, id);
        return answer({});
      }),
    },
  };
}
