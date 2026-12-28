import type { BunRequest } from 'bun';

import { parsePrivacyChanges, type AskResult, type BlockResult, type MuteResult } from '@campfire/shared';

import { countAsking, isId, readBody, signedIn } from '../accounts/requests';
import type { Visitors } from '../accounts/routes';
import { answer, onlyFrom, safely, type Routes } from '../http';
import type { Friends } from './friends';

/** Someone's friends and those they've blocked, for those with an account. */
export function friendRoutes(friends: Friends, visitors: Visitors): Routes {
  const { origin } = visitors;
  const isTooOften = countAsking();
  /** For one of their friends, or someone who wants to be one. */
  const about = (handle: (account: string, id: string) => Promise<Response>) =>
    onlyFrom(
      origin,
      signedIn(visitors, async (account, request) => {
        const { id } = (request as BunRequest<'/api/friends/:id'>).params;
        return isId(id) ? handle(account, id) : answer({ error: 'no such friend' }, 404);
      }),
    );

  /** For someone at the same camp. */
  const withPlayer = (handle: (account: string, player: string) => Promise<Response>) =>
    onlyFrom(
      origin,
      signedIn(visitors, async (account, request) => {
        const { player } = await readBody(request);
        if (typeof player !== 'string') return answer({ error: 'nobody meant' }, 400);
        return isTooOften(account) ? answer({ error: 'too often' }, 429) : handle(account, player);
      }),
    );

  return {
    '/api/friends': {
      GET: safely(signedIn(visitors, async (account) => answer(await friends.of(account)))),
      POST: withPlayer(async (account, player) =>
        answer({ result: (await friends.ask(account, player)) satisfies AskResult }),
      ),
    },
    '/api/friends/:id': {
      PUT: about(async (account, id) =>
        (await friends.accept(account, id)) ? answer({}) : answer({ error: 'no such friend' }, 404),
      ),
      DELETE: about(async (account, id) => {
        await friends.drop(account, id);
        return answer({});
      }),
    },
    '/api/friends/:id/invite': {
      POST: about(async (account, id) => {
        if (isTooOften(account)) return answer({ error: 'too often' }, 429);
        return (await friends.invite(account, id)) ? answer({}) : answer({ error: 'not there' }, 404);
      }),
    },
    '/api/friends/:id/block': {
      POST: about(async (account, id) => {
        const result = await friends.blockTie(account, id);
        return result === 'gone' ? answer({ error: 'no such friend' }, 404) : answer({ result });
      }),
    },
    '/api/privacy': {
      PUT: onlyFrom(
        origin,
        signedIn(visitors, async (account, request) => {
          const changes = parsePrivacyChanges(await readBody(request));
          if (!Object.keys(changes).length) return answer({ error: 'nothing to change' }, 400);
          return answer({ privacy: await friends.changePrivacy(account, changes) });
        }),
      ),
    },
    '/api/mutes': {
      PUT: onlyFrom(
        origin,
        signedIn(visitors, async (account, request) => {
          const { who, muted } = await readBody(request);
          if (typeof who !== 'string' || typeof muted !== 'boolean') return answer({ error: 'nobody meant' }, 400);
          if (isTooOften(account)) return answer({ error: 'too often' }, 429);
          return answer({ result: (await friends.setMuted(account, who, muted)) satisfies MuteResult });
        }),
      ),
    },
    '/api/blocks': {
      POST: withPlayer(async (account, player) =>
        answer({ result: (await friends.block(account, player)) satisfies BlockResult }),
      ),
    },
    '/api/blocks/:id': {
      DELETE: about(async (account, id) => {
        await friends.unblock(account, id);
        return answer({});
      }),
    },
  };
}
