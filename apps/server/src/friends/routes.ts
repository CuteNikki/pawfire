import type { BunRequest } from 'bun';

import type { AskResult, BlockResult } from '@campfire/shared';

import type { Visitors } from '../accounts/routes';
import { answer, onlyFrom, parseJson, safely, type Routes } from '../http';
import type { Friends } from './friends';

/** The most a request can be, in bytes, and how often someone can ask, invite or block others in a minute. */
const LARGEST = 1024;
const MOST_ASKED = 20;
/** Ids that aren't any would be an error in the database. */
const ID = /^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i;

/** Someone's friends and those they've blocked, for those with an account. */
export function friendRoutes(friends: Friends, { origin, accountOf }: Visitors): Routes {
  const asked = new Map<string, number>();
  setInterval(() => asked.clear(), 60_000).unref();
  const isTooOften = (account: string) => {
    const count = (asked.get(account) ?? 0) + 1;
    asked.set(account, count);
    return count > MOST_ASKED;
  };

  const signedIn =
    (handle: (account: string, request: BunRequest) => Promise<Response>) => async (request: BunRequest) => {
      const account = await accountOf(request);
      return account ? handle(account, request) : answer({ error: 'signed out' }, 401);
    };
  /** The same for one of their friends, or someone who wants to be one. */
  const about = (handle: (account: string, id: string) => Promise<Response>) =>
    onlyFrom(
      origin,
      signedIn(async (account, request) => {
        const { id } = (request as BunRequest<'/api/friends/:id'>).params;
        return ID.test(id) ? handle(account, id) : answer({ error: 'no such friend' }, 404);
      }),
    );

  /** For someone at the same camp. */
  const withPlayer = (handle: (account: string, player: string) => Promise<Response>) =>
    onlyFrom(
      origin,
      signedIn(async (account, request) => {
        const text = await request.text();
        const { player } = ((text.length <= LARGEST && parseJson(text)) || {}) as Record<string, unknown>;
        if (typeof player !== 'string') return answer({ error: 'nobody meant' }, 400);
        return isTooOften(account) ? answer({ error: 'too often' }, 429) : handle(account, player);
      }),
    );

  return {
    '/api/friends': {
      GET: safely(signedIn(async (account) => answer(await friends.of(account)))),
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
      POST: about(async (account, id) =>
        (await friends.blockTie(account, id)) ? answer({}) : answer({ error: 'no such friend' }, 404),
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
