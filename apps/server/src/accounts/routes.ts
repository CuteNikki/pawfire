import type { BunRequest } from 'bun';

import { parseSave, type AccountAnswer } from '@campfire/shared';

import { answer, goTo, onlyFrom, parseJson, safely, type Handler, type Routes } from '../http';
import { LINK } from '../program/pages';
import { JUST_SIGNED_IN, programRoutes } from '../program/routes';
import { hash, SESSION_DAYS, type Accounts, type Ids, type Visitor } from './accounts';
import { Connects, type Nobody } from './connects';
import { discordUserOf, signInUrl, type DiscordApp, type DiscordUser } from './discord';
import type { SteamApp } from './steam';
import { steamRoutes } from './steam-routes';

/** The most a save can be, in bytes. A full one has about a third of that. */
const LARGEST = 32_768;
/** How often an account can be saved in a minute. The game waits a second after each change. */
const SAVES = 90;
/** How long someone can take at Discord, in seconds. */
const SIGN_IN_TIME = 600;
const DAY = 86_400;

export interface AccountSetup {
  accounts: Accounts;
  discord: DiscordApp;
  /** Without it, nobody can sign in with Steam. */
  steam?: SteamApp | null;
  /** Where the game is open, such as https://example.com */
  origin: string;
  /** Where its website is, with the terms and the privacy policy, if there is one. */
  website?: string | null;
  /** How many reverse proxies are in front of this server. */
  proxies?: number;
  /** Hears of an account that was deleted. */
  onRemoved?: (account: string) => void;
  /** Hears of an account that somebody can now get into from both Discord and Steam. */
  onConnected?: (ids: Ids & { id: string }) => void;
  /** Hears of an account that Discord or Steam doesn't lead to anymore. */
  onDisconnected?: (account: string) => void;
  /** Hears of a session that has ended, as `Sessions` calls it. */
  onSignedOut?: (session: string) => void;
}

/** Whether there are accounts, for a server that has none. */
export const noAccounts: Routes = {
  '/api/account': { GET: () => answer({ status: 'off' } satisfies AccountAnswer) },
};

/** Whoever sends a request, as far as others need to know. */
export interface Visitors {
  origin: string;
  /** Who it is, if they are signed in. */
  visitorOf: (request: Request) => Promise<Visitor | null>;
  /** Only their account. */
  accountOf: (request: Request) => Promise<string | null>;
}
/** The same for connections, which go on after what they came with. */
export interface Sessions extends Visitors {
  /** What tells the session it comes with from all others, also after that has ended. Null without one. */
  sessionOf: (request: Request) => string | null;
  /** Which of these have ended. */
  ended: (sessions: string[]) => Promise<string[]>;
}

/** Marks the sign-ins of those who go back to LINK after it, to let the program into their account. */
const FOR_PROGRAM = 'program.';
const isForProgram = (request: Request) =>
  new URL(request.url).searchParams.get('state')?.startsWith(FOR_PROGRAM) ?? false;
/** The same for those who only connect their Discord, with the link they came with: see `Connects`. */
const CONNECTS = /^connect\.([\w-]{43})\./;
const linkOf = (request: Request) => CONNECTS.exec(new URL(request.url).searchParams.get('state') ?? '')?.[1] ?? null;

export function accountRoutes({
  accounts,
  discord,
  steam = null,
  origin,
  website = null,
  proxies = 0,
  onRemoved = () => {},
  onConnected = () => {},
  onDisconnected = () => {},
  onSignedOut = () => {},
}: AccountSetup): {
  routes: Routes;
  visitors: Sessions;
} {
  const secure = origin.startsWith('https:');
  // With this prefix, browsers only take it from this very address
  const prefix = secure ? '__Host-' : '';
  const SESSION = `${prefix}session`;
  const STATE = `${prefix}sign-in`;
  const cookie = { path: '/', httpOnly: true, sameSite: 'lax', secure } as const;
  const forget = (request: BunRequest, name: string) => request.cookies.set(name, '', { ...cookie, maxAge: 0 });
  const remember = (request: BunRequest, token: string) =>
    request.cookies.set(SESSION, token, { ...cookie, maxAge: SESSION_DAYS * DAY });

  const saves = new Map<string, number>();
  setInterval(() => saves.clear(), 60_000).unref();

  async function whoIs(request: BunRequest) {
    const token = request.cookies.get(SESSION);
    const account = token ? await accounts.find(token) : null;
    if (token && account?.renewed) remember(request, token);
    if (token && !account) forget(request, SESSION);
    return account;
  }

  const fromHere = (handler: Handler) => onlyFrom(origin, handler);
  const tokenOf = (request: Request) => new Bun.CookieMap(request.headers.get('Cookie') ?? '').get(SESSION);
  const sessionOf = (request: Request) => {
    const token = tokenOf(request);
    return token ? hash(token) : null;
  };
  const visitorOf = async (request: Request): Promise<Visitor | null> => {
    const token = tokenOf(request);
    const account = token ? await accounts.find(token) : null;
    return account && { id: account.id, discordId: account.discordId, steamId: account.steamId, role: account.role };
  };
  const accountOf = async (request: Request) => (await visitorOf(request))?.id ?? null;

  const connects = new Connects();
  /** Has the browser tell the program that waits for this link, or say itself that nobody does. */
  function goBack(link: string, who: DiscordUser | Nobody) {
    const handed = connects.handOver(link, who);
    return goTo(handed ? `http://127.0.0.1:${handed.port}/?grant=${handed.grant}` : `${origin}${LINK}/not-connected`);
  }
  const failed = (request: Request) => {
    const link = linkOf(request);
    return link ? goBack(link, 'failed') : goTo(`${origin}${isForProgram(request) ? LINK : '/'}?sign-in=failed`);
  };

  /** Sends someone to Discord, with something that only leads back in this browser. */
  function goToDiscord(request: BunRequest, mark = '', asks = false) {
    const state = mark + Buffer.from(crypto.getRandomValues(new Uint8Array(24))).toString('base64url');
    request.cookies.set(STATE, state, { ...cookie, maxAge: SIGN_IN_TIME });
    return goTo(signInUrl(discord, state, asks));
  }
  async function signOut(token: string) {
    await accounts.signOut(token);
    onSignedOut(hash(token));
  }
  /** Has this device signed in from now on, instead of what it was before. */
  async function signIn(request: BunRequest, token: string) {
    const before = request.cookies.get(SESSION);
    remember(request, token);
    if (before) await signOut(before);
  }

  const offers = steam ? ({ steam: true } as const) : {};

  const routes: Routes = {
    '/api/account': {
      GET: safely(async (request) => {
        const account = await whoIs(request);
        if (!account) return answer({ status: 'guest', ...offers } satisfies AccountAnswer);
        const { id, person, role, revision, save, privacy } = account;
        const connected = { discord: account.discordId !== null, steam: account.steamId !== null };
        return answer({
          status: 'signed-in',
          id,
          person,
          connected,
          role,
          revision,
          save,
          privacy,
          ...offers,
        } satisfies AccountAnswer);
      }),
      PUT: fromHere(async (request) => {
        const account = await whoIs(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const count = (saves.get(account.id) ?? 0) + 1;
        saves.set(account.id, count);
        if (count > SAVES) return answer({ error: 'too often' }, 429);

        const text = await request.text();
        if (text.length > LARGEST) return answer({ error: 'too large' }, 413);
        const { revision, save: sent, looks } = (parseJson(text) ?? {}) as Record<string, unknown>;
        const save = parseSave(sent);
        if (!save || !Number.isSafeInteger(revision)) return answer({ error: 'not a save' }, 400);
        const result = await accounts.write(account.id, revision as number, save, looks);
        if (!result) return answer({ error: 'signed out' }, 401);
        if (result.written) return answer({ revision: result.account.revision });
        return answer({ revision: result.account.revision, save: result.account.save }, 409);
      }),
      DELETE: fromHere(async (request) => {
        const account = await whoIs(request);
        if (account) {
          await accounts.remove(account.id);
          onRemoved(account.id);
        }
        forget(request, SESSION);
        return answer({});
      }),
    },
    '/api/account/data': {
      GET: safely(async (request) => {
        const account = await whoIs(request);
        const data = account && (await accounts.dataOf(account.id));
        if (!data) return answer({ error: 'signed out' }, 401);
        return new Response(JSON.stringify(data, null, 2), {
          headers: {
            'Content-Type': 'application/json',
            'Content-Disposition': 'attachment; filename="pawfire-data.json"',
            'Cache-Control': 'no-store',
          },
        });
      }),
    },
    '/api/sign-out': {
      POST: fromHere(async (request) => {
        const token = request.cookies.get(SESSION);
        if (token) await signOut(token);
        forget(request, SESSION);
        return answer({});
      }),
    },
    '/api/auth/discord': {
      GET: safely((request) => goToDiscord(request)),
    },
    '/api/auth/discord/program': {
      GET: safely((request) => goToDiscord(request, FOR_PROGRAM, new URL(request.url).searchParams.has('other'))),
    },
    '/api/auth/discord/callback': {
      GET: safely(async (request) => {
        const { searchParams } = new URL(request.url);
        const state = request.cookies.get(STATE);
        forget(request, STATE);
        // Someone else's link would sign people in to the account of whoever made it
        if (!state || searchParams.get('state') !== state) return failed(request);
        const link = linkOf(request);
        if (searchParams.get('error') === 'access_denied')
          return link
            ? goBack(link, 'canceled')
            : goTo(`${origin}${isForProgram(request) ? `${LINK}?sign-in=canceled` : '/'}`);
        const code = searchParams.get('code');
        if (!code) return failed(request);
        if (link) return goBack(link, await discordUserOf(discord, code));
        await signIn(request, await accounts.signIn(await discordUserOf(discord, code)));
        return goTo(`${origin}${isForProgram(request) ? `${LINK}?${JUST_SIGNED_IN}` : '/'}`);
      }, failed),
    },
    ...(steam &&
      steamRoutes({
        origin,
        accounts,
        steam,
        connects,
        proxies,
        whoIs,
        signIn,
        connectAtDiscord: (request, link) => goToDiscord(request, `connect.${link}.`, true),
        onConnected,
        disconnect: async (account, place) => {
          const result = await accounts.disconnect(account, place);
          if (result === 'done') onDisconnected(account);
          return result;
        },
      })),
    ...programRoutes({ origin, accounts, website, proxies, cookie, prefix, whoIs, signIn }),
  };

  return {
    routes,
    visitors: { origin, visitorOf, accountOf, sessionOf, ended: (sessions) => accounts.ended(sessions) },
  };
}
