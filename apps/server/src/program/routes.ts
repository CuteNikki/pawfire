import type { BunRequest } from 'bun';

import type { Account, Accounts } from '../accounts/accounts';
import { readBody } from '../accounts/requests';
import { addressOf, areApart, networkOf } from '../address';
import { answer, goTo, onlyFrom, safely, type Asked, type Handler, type Routes } from '../http';
import { perMinute } from '../rate-limit';
import { COMPARED, LINK, lookRoutes, pages } from './pages';
import { DEVICES, LASTS, readCode, SignIns, type Device } from './sign-ins';

/** How often the program should ask whether its player has said yes, in seconds. */
const ASK_EVERY = 3;
/** What those in one home can do in a minute: begin to sign in, ask whether that worked, and type in wrong codes. */
const STARTS = 20;
const QUESTIONS = 600;
const WRONG_CODES = 10;
/** Secrets the program makes up are 32 bytes in base64url. */
const SECRET = /^[\w-]{43}$/;

export interface ProgramSetup {
  origin: string;
  accounts: Accounts;
  signIns?: SignIns;
  /** How many reverse proxies are in front of this server. */
  proxies: number;
  /** Where the terms and the privacy policy are, if there's a website. */
  website: string | null;
  /** What all cookies here have in common, and the prefix that keeps other addresses from setting them. */
  cookie: { path: '/'; httpOnly: true; sameSite: 'lax'; secure: boolean };
  prefix: string;
  /** Who is signed in in this browser. */
  whoIs: (request: BunRequest) => Promise<(Account & { person: { name: string; picture: string } | null }) | null>;
  /** Signs in whoever sent this request. */
  signIn: (request: BunRequest, token: string) => Promise<void>;
}

/** In the address after signing in, where nobody has to say yes once more. */
export const JUST_SIGNED_IN = 'signed-in';
/** Behind the code in the cookie, when it was the program itself that has opened the page. */
const HERE = '.here';

/**
 * Signing in with the program, which never sees the cookies of a browser. It asks for a code, opens LINK with it, and asks
 * until its player has said yes there. Whoever only knows the code can let the program into their own account, but never get
 * into someone else's: that takes the program's secret. A program that listens on its own computer gets its player's yes from
 * the browser there, see SignIns.handOver. Only others need the code to be compared.
 */
export function programRoutes(setup: ProgramSetup): Routes {
  const { origin, accounts, proxies, cookie, prefix, whoIs, signIn, signIns = new SignIns() } = setup;
  const page = pages(setup);
  /** The code that this browser is about, so that it doesn't have to be in any address. */
  const CODE = `${prefix}program-code`;
  /** What this browser is about, and whether that's a program on the same computer that it can hand a sign-in to. */
  const about = (request: BunRequest) => {
    const cookie = request.cookies.get(CODE) ?? '';
    const code = readCode(cookie.replace(HERE, ''));
    const found = code && signIns.find(code);
    return { code, found, isHere: Boolean(found && found.port !== null && cookie.endsWith(HERE)) };
  };
  const forget = (request: BunRequest) => request.cookies.set(CODE, '', { ...cookie, maxAge: 0 });

  const starts = perMinute(STARTS);
  const questions = perMinute(QUESTIONS);
  const wrongCodes = perMinute(WRONG_CODES);
  const whereIs = (request: Request, server: Asked) => addressOf(request, server.requestIP(request)?.address, proxies);
  const networkIs = (request: Request, server: Asked) =>
    networkOf(request, server.requestIP(request)?.address, proxies);

  const fromProgram = (
    handle: (secret: string, request: BunRequest, grant: string | undefined) => Response | Promise<Response>,
  ): Handler =>
    onlyFrom(origin, async (request, server) => {
      const address = whereIs(request, server);
      if (questions.isOver(address)) return answer({ error: 'too often' }, 429);
      questions.add(address);
      const { secret, grant } = await readBody(request);
      if (typeof secret !== 'string' || !SECRET.test(secret)) return answer({ error: 'no secret' }, 400);
      return handle(secret, request, typeof grant === 'string' && SECRET.test(grant) ? grant : undefined);
    });

  /** Sends the browser to the program with what lets it into the account. It leads on to a page of ours from there. */
  const handOver = (request: BunRequest, code: string, account: string) => {
    const handed = signIns.handOver(code, account);
    forget(request);
    return handed ? goTo(`http://127.0.0.1:${handed.port}/?grant=${handed.grant}`) : page.typeCode('unknown');
  };

  const show = (handler: Handler) => safely(handler, () => page.broken());
  /** What was sent with a form of this page. Nothing of another website gets here. */
  const withForm = (handle: (form: FormData, request: BunRequest, server: Asked) => Response | Promise<Response>) => {
    const handler: Handler = async (request, server) => {
      if (request.headers.get('Origin') !== origin) return answer({ error: 'not from here' }, 403);
      return handle(await request.formData().catch(() => new FormData()), request, server);
    };
    return show(handler);
  };

  return {
    '/api/program-sign-in': {
      POST: onlyFrom(origin, async (request, server) => {
        const address = whereIs(request, server);
        if (starts.isOver(address)) return answer({ error: 'too often' }, 429);
        starts.add(address);
        const { secretHash, device, port } = await readBody(request);
        const known = typeof device === 'string' && Object.hasOwn(DEVICES, device) ? (device as Device) : 'other';
        const started = signIns.start(secretHash, known, address, port, networkIs(request, server));
        if (!started) return answer({ error: 'not now' }, 429);
        return answer({
          code: started.code,
          seconds: LASTS,
          askEvery: ASK_EVERY,
          handsOver: started.port !== null,
        });
      }),
    },
    '/api/program-sign-in/session': {
      POST: fromProgram(async (secret, request, grant) => {
        const taken = signIns.take(secret, grant);
        if (taken.status !== 'accepted') return answer(taken);
        const token = await accounts.signInTo(taken.account);
        if (!token) return answer({ status: 'over' });
        // Only in the cookie, as for browsers
        await signIn(request, token);
        return answer({ status: 'accepted' });
      }),
    },
    '/api/program-sign-in/cancel': {
      POST: fromProgram((secret) => {
        signIns.cancel(secret);
        return answer({});
      }),
    },

    [LINK]: {
      GET: show(async (request, server) => {
        const { searchParams } = new URL(request.url);
        if (searchParams.has('code')) {
          // Opened by the program, or typed in. From another website, or where that can't be told, it has to be typed: it
          // may have started this for its own program, and only waits for someone to say yes.
          const isOpened = request.headers.get('Sec-Fetch-Site') === 'none';
          const code = isOpened ? readCode(searchParams.get('code')) : null;
          if (code) request.cookies.set(CODE, code + HERE, { ...cookie, maxAge: LASTS });
          else forget(request);
          return goTo(`${origin}${LINK}`);
        }
        const { code, found, isHere } = about(request);
        if (!code) return page.typeCode();
        const address = whereIs(request, server);
        if (wrongCodes.isOver(address)) return page.typeCode('often');
        if (!found) {
          wrongCodes.add(address);
          forget(request);
          return page.typeCode('unknown');
        }
        const account = await whoIs(request);
        const wentWrong = searchParams.get('sign-in');
        // Straight on to Discord, which asks them itself, unless they were just there
        if (!account && isHere && !wentWrong) return goTo(`${origin}/api/auth/discord/program`);
        if (!account) return page.signInFirst(found, wentWrong === 'failed', isHere);
        if (isHere && searchParams.has(JUST_SIGNED_IN)) return handOver(request, code, account.id);
        if (isHere) return page.continueHere(found, account);
        return page.ask(found, account, areApart(found.network, networkIs(request, server)));
      }),
    },
    [`${LINK}/code`]: {
      POST: withForm((form, request) => {
        const code = readCode(form.get('code'));
        if (!code) return page.typeCode('unknown');
        request.cookies.set(CODE, code, { ...cookie, maxAge: LASTS });
        return goTo(`${origin}${LINK}`);
      }),
    },
    [`${LINK}/answer`]: {
      POST: withForm(async (form, request, server) => {
        const code = readCode(form.get('code'));
        const account = await whoIs(request);
        // Signed out meanwhile, or signed in as someone else than the page has said
        if (!code || !account || form.get('account') !== account.id) return goTo(`${origin}${LINK}`);
        const address = whereIs(request, server);
        if (wrongCodes.isOver(address)) return page.typeCode('often');
        const isAllowed = form.get('answer') === 'yes';
        // Whoever hasn't seen the code can only let in the program on their own computer, however often they press: another one could
        // belong to anybody
        if (isAllowed && !form.has(COMPARED)) {
          const here = about(request);
          const before = signIns.stateFor(code, account.id);
          if (before === 'handed' || (here.isHere && here.code === code)) return handOver(request, code, account.id);
          if (before === 'in') return goTo(`${origin}${LINK}/done`);
          // To the page with the code
          request.cookies.set(CODE, code, { ...cookie, maxAge: LASTS });
          return goTo(`${origin}${LINK}`);
        }
        if (isAllowed && !signIns.accept(code, account.id)) {
          wrongCodes.add(address);
          forget(request);
          return page.typeCode('unknown');
        }
        if (!isAllowed) signIns.decline(code);
        forget(request);
        return goTo(`${origin}${LINK}/${isAllowed ? 'done' : 'declined'}`);
      }),
    },
    [`${LINK}/done`]: { GET: show(() => page.done()) },
    [`${LINK}/declined`]: { GET: show(() => page.declined()) },
    [`${LINK}/connected`]: { GET: show(() => page.connected()) },
    [`${LINK}/not-connected`]: { GET: show(() => page.notConnected()) },
    ...lookRoutes,
  };
}
