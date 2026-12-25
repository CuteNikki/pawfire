import type { BunRequest } from 'bun';

import { parseSave, type AccountAnswer } from '@campfire/shared';

import { SESSION_DAYS, type Accounts } from './accounts';
import { discordUserOf, signInUrl, type DiscordApp } from './discord';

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
  /** Where the game is open, such as https://example.com */
  origin: string;
}

const answer = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } });
const goTo = (address: string) =>
  new Response(null, { status: 302, headers: { Location: address, 'Cache-Control': 'no-store' } });

type Handler = (request: BunRequest) => Response | Promise<Response>;
export type Routes = Record<string, Partial<Record<'GET' | 'POST' | 'PUT' | 'DELETE', Handler>>>;

/** Whether there are accounts, for a server that has none. */
export const noAccounts: Routes = {
  '/api/account': { GET: () => answer({ status: 'off' } satisfies AccountAnswer) },
};

export function accountRoutes({ accounts, discord, origin }: AccountSetup): Routes {
  const secure = origin.startsWith('https:');
  // With this prefix, browsers only take it from this very address
  const SESSION = secure ? '__Host-session' : 'session';
  const STATE = secure ? '__Host-sign-in' : 'sign-in';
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

  /** The game goes on without accounts when something is wrong with them. */
  const safely =
    (handler: Handler, otherwise: () => Response = () => answer({ error: 'unavailable' }, 503)): Handler =>
    async (request) => {
      try {
        return await handler(request);
      } catch (error) {
        console.error(`${request.method} ${new URL(request.url).pathname}:`, error);
        return otherwise();
      }
    };
  /** Only for the game itself, not for other websites that someone has open. */
  const fromHere = (handler: Handler) =>
    safely(async (request) =>
      request.headers.get('Origin') === origin ? handler(request) : answer({ error: 'not from here' }, 403),
    );

  const failed = () => goTo(`${origin}/?sign-in=failed`);

  return {
    '/api/account': {
      GET: safely(async (request) => {
        const account = await whoIs(request);
        if (!account) return answer({ status: 'guest' } satisfies AccountAnswer);
        const { id, person, revision, save } = account;
        return answer({ status: 'signed-in', id, person, revision, save } satisfies AccountAnswer);
      }),
      PUT: fromHere(async (request) => {
        const account = await whoIs(request);
        if (!account) return answer({ error: 'signed out' }, 401);
        const count = (saves.get(account.id) ?? 0) + 1;
        saves.set(account.id, count);
        if (count > SAVES) return answer({ error: 'too often' }, 429);

        const text = await request.text();
        if (text.length > LARGEST) return answer({ error: 'too large' }, 413);
        const { revision, save: sent } = (parseJson(text) ?? {}) as Record<string, unknown>;
        const save = parseSave(sent);
        if (!save || !Number.isSafeInteger(revision)) return answer({ error: 'not a save' }, 400);
        const result = await accounts.write(account.id, revision as number, save);
        if (!result) return answer({ error: 'signed out' }, 401);
        if (result.written) return answer({ revision: result.account.revision });
        return answer({ revision: result.account.revision, save: result.account.save }, 409);
      }),
      DELETE: fromHere(async (request) => {
        const account = await whoIs(request);
        if (account) await accounts.remove(account.id);
        forget(request, SESSION);
        return answer({});
      }),
    },
    '/api/sign-out': {
      POST: fromHere(async (request) => {
        const token = request.cookies.get(SESSION);
        if (token) await accounts.signOut(token);
        forget(request, SESSION);
        return answer({});
      }),
    },
    '/api/auth/discord': {
      GET: safely(async (request) => {
        const state = Buffer.from(crypto.getRandomValues(new Uint8Array(24))).toString('base64url');
        request.cookies.set(STATE, state, { ...cookie, maxAge: SIGN_IN_TIME });
        return goTo(signInUrl(discord, state));
      }),
    },
    '/api/auth/discord/callback': {
      GET: safely(async (request) => {
        const { searchParams } = new URL(request.url);
        const state = request.cookies.get(STATE);
        forget(request, STATE);
        // Someone else's link would sign people in to the account of whoever made it
        if (!state || searchParams.get('state') !== state) return failed();
        if (searchParams.get('error') === 'access_denied') return goTo(`${origin}/`);
        const code = searchParams.get('code');
        if (!code) return failed();
        const before = request.cookies.get(SESSION);
        remember(request, await accounts.signIn(await discordUserOf(discord, code)));
        if (before) await accounts.signOut(before);
        return goTo(`${origin}/`);
      }, failed),
    },
  };
}

function parseJson(text: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}
