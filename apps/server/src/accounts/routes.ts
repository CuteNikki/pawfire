import type { BunRequest } from 'bun';

import { parseSave, type AccountAnswer } from '@campfire/shared';

import { answer, goTo, onlyFrom, parseJson, safely, type Handler, type Routes } from '../http';
import { SESSION_DAYS, type Accounts, type Visitor } from './accounts';
import { discordUserOf, signInUrl, type DiscordApp } from './discord';

/** The most a save can be, in bytes. A full one has about a third of that. */
const LARGEST = 32_768;
/** How often an account can be saved in a minute. The game waits a second after each change. */
const SAVES = 90;
/** How long someone can take at Discord, in seconds. */
const SIGN_IN_TIME = 600;
const DAY = 86_400;

/** Someone agrees to being recorded, or doesn't anymore. */
export type Agreed = (account: string, agrees: boolean) => void;

export interface AccountSetup {
  accounts: Accounts;
  discord: DiscordApp;
  /** Where the game is open, such as https://example.com */
  origin: string;
  /** Null if nobody is recorded, so that there's nothing to agree to. */
  onAgreed: Agreed | null;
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
  /** Whether an account agrees to what it takes to talk in the voice chat. */
  mayTalk: (account: string) => Promise<boolean>;
}

export function accountRoutes({ accounts, discord, origin, onAgreed }: AccountSetup): {
  routes: Routes;
  visitors: Visitors;
} {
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

  const fromHere = (handler: Handler) => onlyFrom(origin, handler);
  const visitorOf = async (request: Request): Promise<Visitor | null> => {
    const token = new Bun.CookieMap(request.headers.get('Cookie') ?? '').get(SESSION);
    const account = token ? await accounts.find(token) : null;
    return account && { id: account.id, discordId: account.discordId, role: account.role };
  };
  const accountOf = async (request: Request) => (await visitorOf(request))?.id ?? null;

  const failed = () => goTo(`${origin}/?sign-in=failed`);

  const routes: Routes = {
    '/api/account': {
      GET: safely(async (request) => {
        const account = await whoIs(request);
        if (!account) return answer({ status: 'guest' } satisfies AccountAnswer);
        const { id, person, role, revision, save, privacy, recording } = account;
        return answer({
          status: 'signed-in',
          id,
          person,
          role,
          revision,
          save,
          privacy,
          ...(onAgreed && { recording }),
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
    ...(onAgreed && {
      '/api/account/recording': {
        PUT: fromHere(async (request) => {
          const account = await accountOf(request);
          if (!account) return answer({ error: 'signed out' }, 401);
          const text = await request.text();
          const { agrees } = ((text.length <= LARGEST && parseJson(text)) || {}) as Record<string, unknown>;
          if (typeof agrees !== 'boolean') return answer({ error: 'neither yes nor no' }, 400);
          await accounts.setAgrees(account, agrees);
          onAgreed(account, agrees);
          return answer({ recording: agrees });
        }),
      },
    }),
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

  const mayTalk = async (account: string) => onAgreed === null || accounts.agrees(account);
  return { routes, visitors: { origin, visitorOf, accountOf, mayTalk } };
}
