import type { BunRequest } from 'bun';

import { addressOf } from '../address';
import { answer, goTo, onlyFrom, parseJson, safely, type Asked, type Handler, type Routes } from '../http';
import { LINK } from '../program/pages';
import { isPort } from '../program/sign-ins';
import { perMinute } from '../rate-limit';
import type { Accounts, Disconnected, Ids } from './accounts';
import { CONNECT_TIME, type Connects } from './connects';
import { isTicket, steamIdOf, SteamProblem, type SteamApp } from './steam';

/** How often those in one home can ask in a minute, as each time Steam or Discord is asked as well. */
const TRIES = 20;
/** The most a request can be, in bytes. Tickets take most of it. */
const LARGEST = 8192;
/** What the browser brings to the program, see `Connects`. */
const GRANT = /^[\w-]{43}$/;

/** Where someone goes on from here to Discord, to connect that. */
const CONNECT = '/api/auth/discord/connect';

export interface SteamSetup {
  origin: string;
  accounts: Accounts;
  steam: SteamApp;
  connects: Connects;
  /** How many reverse proxies are in front of this server. */
  proxies: number;
  /** Who has sent a request, if they are signed in. */
  whoIs: (request: BunRequest) => Promise<{ id: string } | null>;
  /** Signs in whoever sent it. */
  signIn: (request: BunRequest, token: string) => Promise<void>;
  /** Sends a browser to Discord, and back to what `connects` knows by this link. */
  connectAtDiscord: (request: BunRequest, link: string) => Response;
  onConnected: (ids: Ids & { id: string }) => void;
  /** Nobody gets into an account from Discord or from Steam anymore. */
  disconnect: (request: BunRequest, account: string, place: 'discord' | 'steam') => Promise<Disconnected | null>;
}

/**
 * Signing in with Steam, which only its version of the program can: Steam gives it a ticket, and tells this server whose that is. Whoever
 * has an account connects the other one of Discord and Steam to it here, too, or disconnects one of both.
 */
export function steamRoutes(setup: SteamSetup): Routes {
  const { origin, accounts, steam, connects, proxies, whoIs, signIn, connectAtDiscord, onConnected, disconnect } =
    setup;
  const tries = perMinute(TRIES);

  type Sent = Record<string, unknown>;
  const fromProgram = (handle: (sent: Sent, request: BunRequest) => Promise<Response>): Handler =>
    onlyFrom(origin, async (request, server: Asked) => {
      const address = addressOf(request, server.requestIP(request)?.address, proxies);
      if (tries.isOver(address)) return answer({ error: 'too often' }, 429);
      tries.add(address);
      const text = await request.text();
      const sent = text.length <= LARGEST ? parseJson(text) : null;
      return handle((typeof sent === 'object' && sent !== null ? sent : {}) as Sent, request);
    });
  /** Only with a good ticket. */
  const withSteam = (handle: (steamId: string, request: BunRequest) => Promise<Response>) =>
    fromProgram(async ({ ticket }, request) => {
      let steamId: string | null = null;
      try {
        if (isTicket(ticket)) steamId = await steamIdOf(steam, ticket);
      } catch (error) {
        if (!(error instanceof SteamProblem)) throw error;
        console.error(`${request.method} ${new URL(request.url).pathname}: ${error.message}`);
        return answer({ error: 'unavailable' }, 503);
      }
      return steamId === null ? answer({ error: 'not a ticket' }, 400) : handle(steamId, request);
    });
  const connected = (id: string, { result, ids }: Awaited<ReturnType<Accounts['connectSteam']>>) => {
    if (ids) onConnected({ id, ...ids });
    return answer({ result });
  };
  const disconnects = (place: 'discord' | 'steam') =>
    onlyFrom(origin, async (request) => {
      const account = await whoIs(request);
      const result = account && (await disconnect(request, account.id, place));
      return result ? answer({ result }) : answer({ error: 'signed out' }, 401);
    });

  return {
    '/api/steam-sign-in': {
      POST: withSteam(async (steamId, request) => {
        await signIn(request, await accounts.signInFromSteam(steamId));
        return answer({ status: 'accepted' });
      }),
    },
    '/api/account/steam': {
      PUT: withSteam(async (steamId, request) => {
        const account = await whoIs(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        return connected(account.id, await accounts.connectSteam(account.id, steamId));
      }),
      DELETE: disconnects('steam'),
    },
    '/api/account/discord': {
      POST: fromProgram(async ({ port }, request) => {
        const account = await whoIs(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        if (!isPort(port)) return answer({ error: 'not a port' }, 400);
        return answer({ page: `${CONNECT}?link=${connects.start(account.id, port)}`, seconds: CONNECT_TIME });
      }),
      PUT: fromProgram(async ({ grant }, request) => {
        const account = await whoIs(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const who = typeof grant === 'string' && GRANT.test(grant) ? connects.take(account.id, grant) : null;
        if (!who) return answer({ error: 'nobody' }, 400);
        if (typeof who === 'string') return answer({ result: who });
        return connected(account.id, await accounts.connectDiscord(account.id, who));
      }),
      DELETE: disconnects('discord'),
    },
    [CONNECT]: {
      GET: safely((request) => {
        const link = new URL(request.url).searchParams.get('link') ?? '';
        return connects.isWaiting(link) ? connectAtDiscord(request, link) : goTo(`${origin}${LINK}/not-connected`);
      }),
    },
  };
}
