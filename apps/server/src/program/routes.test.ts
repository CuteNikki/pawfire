import { SQL } from 'bun';
import { afterAll, beforeAll, describe, expect, test } from 'bun:test';

import { setUpAccounts } from '../accounts';
import { openDatabase } from '../database';

/** These need a database of their own, which they empty: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const hash = (secret: string) => new Bun.CryptoHasher('sha256').update(secret).digest('hex');

describe.skipIf(!url)('signing in with the program', () => {
  let name = 'someone';
  /** Acts like Discord: the code is the ID of whoever signs in. */
  const discord = Bun.serve({
    port: 0,
    routes: {
      '/api/oauth2/token': async (request) =>
        Response.json({ access_token: (await request.formData()).get('code'), token_type: 'Bearer' }),
      '/api/users/@me': (request) =>
        Response.json({ id: request.headers.get('Authorization')?.replace('Bearer ', ''), username: name }),
    },
  });
  /** One proxy, for the tests to say where someone is. */
  const game = Bun.serve({
    port: 0,
    routes: setUpAccounts(
      {
        DISCORD_CLIENT_ID: 'app',
        DISCORD_CLIENT_SECRET: 'secret',
        PUBLIC_URL: ORIGIN,
        DISCORD_URL: discord.url.origin,
        PROXIES: '1',
        SITE_URL: 'https://website.test',
      },
      openDatabase(url ?? ''),
    ).routes,
  });
  const sql = new SQL(url ?? '');

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
  });
  afterAll(async () => {
    await Promise.all([game.stop(true), discord.stop(true), sql.close()]);
  });

  let homes = 0;
  /** Something with cookies in a home of its own: a browser or the program. */
  function device(home = `198.51.100.${++homes}`) {
    const cookies = new Map<string, string>();
    const go = async (path: string, options: RequestInit = {}) => {
      const response = await fetch(new URL(path, game.url), {
        redirect: 'manual',
        ...options,
        headers: {
          Origin: ORIGIN,
          'X-Forwarded-For': home,
          Cookie: [...cookies].map(([k, v]) => `${k}=${v}`).join('; '),
          ...options.headers,
        },
      });
      for (const line of response.headers.getSetCookie()) {
        const { name, value, maxAge } = Bun.Cookie.parse(line);
        if (maxAge === 0 || !value) cookies.delete(name);
        else cookies.set(name, value);
      }
      return response;
    };
    const post = async (path: string, body: unknown, headers = {}) => {
      const response = await go(path, { method: 'POST', body: JSON.stringify(body), headers });
      return { status: response.status, body: (await response.json()) as Record<string, unknown> };
    };
    const account = async () => (await go('/api/account')).json() as Promise<{ status: string; id?: string }>;
    return { cookies, go, post, account };
  }

  function program(home?: string) {
    const one = device(home);
    const secret = Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString('base64url');
    const start = async (port?: unknown) => {
      const { body } = await one.post('/api/program-sign-in', { secretHash: hash(secret), device: 'linux', port });
      return String(body['code']);
    };
    const fetchSession = (grant?: unknown) => one.post('/api/program-sign-in/session', { secret, grant });
    return { ...one, secret, start, fetchSession };
  }

  function browser(home?: string) {
    const one = device(home);
    const signIn = async (id: string, path = '/api/auth/discord/program') => {
      const state = new URL((await one.go(path)).headers.get('Location') ?? '').searchParams.get('state');
      return (await one.go(`/api/auth/discord/callback?code=${id}&state=${state}`)).headers.get('Location');
    };
    const open = (code: string, site = 'none') => one.go(`/link?code=${code}`, { headers: { 'Sec-Fetch-Site': site } });
    /** What's in the form of the page that they see. */
    let compared: Record<string, string> | null = null;
    const page = async () => {
      const text = await (await one.go('/link')).text();
      compared = text.includes('name="compared"') ? { compared: 'yes' } : {};
      return text;
    };
    const send = (path: string, form: Record<string, string>, headers = {}) =>
      one.go(path, { method: 'POST', body: new URLSearchParams(form), headers });
    const say = async (yes: boolean, code: string, headers = {}) => {
      if (!compared) {
        await send('/link/code', { code });
        await page();
      }
      const account = (await one.account()).id ?? '';
      return send('/link/answer', { code, account, answer: yes ? 'yes' : 'no', ...compared }, headers);
    };
    return { ...one, signIn, open, page, send, say };
  }

  test('lets the program into the account that said yes, once', async () => {
    const [game, mine] = [program(), browser()];
    const code = await game.start();
    expect((await game.fetchSession()).body).toEqual({ status: 'waiting' });
    // The code doesn't stay in the address
    expect((await mine.open(code)).headers.get('Location')).toBe(`${ORIGIN}/link`);
    expect(await mine.page()).toContain('Continue with Discord');
    expect(await mine.signIn('111')).toBe(`${ORIGIN}/link?signed-in`);
    const asked = await mine.page();
    for (const text of [code, 'a Linux computer', 'someone', 'Is this your game?']) expect(asked).toContain(text);
    expect((await game.fetchSession()).body).toEqual({ status: 'waiting' });
    expect((await mine.say(true, code)).headers.get('Location')).toBe(`${ORIGIN}/link/done`);

    expect(await game.fetchSession()).toEqual({ status: 200, body: { status: 'accepted' } });
    expect(await game.account()).toMatchObject({ status: 'signed-in', id: (await mine.account()).id });
    // Two sessions, so signing out of one leaves the other
    expect(game.cookies.get('session')).not.toBe(mine.cookies.get('session'));
    await game.post('/api/sign-out', {});
    expect(await game.account()).toEqual({ status: 'guest' });
    expect(await mine.account()).toMatchObject({ status: 'signed-in' });
    expect((await game.fetchSession()).body).toEqual({ status: 'over' });
  });

  /** Where a browser is sent, as [address without the grant, grant]. */
  const handed = (response: Response) => {
    const to = new URL(response.headers.get('Location') ?? '');
    const grant = to.searchParams.get('grant') ?? '';
    return [to.href.replace(grant, '(grant)'), grant] as const;
  };

  test('hands it to the program on the same computer, without a code to compare', async () => {
    const [game, mine] = [program(), browser()];
    await mine.signIn('131', '/api/auth/discord');
    const code = await game.start(51_234);
    await mine.open(code);
    const asked = await mine.page();
    for (const text of ['Continue', 'someone', 'this computer']) expect(asked).toContain(text);
    expect(asked).not.toContain('class="code"');
    const [address, grant] = handed(await mine.say(true, code));
    expect(address).toBe('http://127.0.0.1:51234/?grant=(grant)');
    // Only the program that gets it can do something with that, and only with its secret
    expect((await game.fetchSession()).body).toEqual({ status: 'waiting' });
    for (const wrong of [code, 5, 'x'.repeat(43)]) {
      expect((await game.fetchSession(wrong)).body).toEqual({ status: 'waiting' });
    }
    const thief = program();
    await thief.start(51_234);
    expect((await thief.fetchSession(grant)).body).toEqual({ status: 'waiting' });
    expect((await game.fetchSession(grant)).body).toEqual({ status: 'accepted' });
    expect(await game.account()).toMatchObject({ status: 'signed-in', id: (await mine.account()).id });
    expect((await game.fetchSession(grant)).body).toEqual({ status: 'over' });
  });

  test('takes a second press for no answer about a code that nobody has seen', async () => {
    const [attacker, mine] = [program(), browser()];
    const { id } = (await mine.signIn('135', '/api/auth/discord'), await mine.account());
    // Something on their computer takes connections there and never answers, so the page stays, and they press again
    const code = await attacker.start(51_237);
    await mine.open(code);
    expect(await mine.page()).not.toContain('class="code"');
    const grants = [handed(await mine.say(true, code)), handed(await mine.say(true, code))].map(([to, grant]) => {
      expect(to).toBe('http://127.0.0.1:51237/?grant=(grant)');
      return grant;
    });
    expect((await attacker.fetchSession()).body).toEqual({ status: 'waiting' });
    // Going back, they get to compare it, as with a code from anywhere
    const back = await mine.send('/link/code', { code });
    expect(back.headers.get('Location')).toBe(`${ORIGIN}/link`);
    expect(await mine.page()).toContain('Is this your game?');
    expect((await attacker.fetchSession()).body).toEqual({ status: 'waiting' });
    // It was their own after all: the last one counts, and pressing once more says how it went
    expect((await attacker.fetchSession(grants[0])).body).toEqual({ status: 'waiting' });
    expect((await attacker.fetchSession(grants[1])).body).toEqual({ status: 'accepted' });
    const again = await mine.send('/link/answer', { code, account: id ?? '', answer: 'yes' });
    expect(again.headers.get('Location')).toBe(`${ORIGIN}/link/done`);
  });

  test('shows the code to whoever says yes on a page that another one has taken the place of', async () => {
    const [attacker, mine] = [program(), browser()];
    const { id } = (await mine.signIn('136', '/api/auth/discord'), await mine.account());
    const [first, second] = [await attacker.start(51_238), await program().start(51_239)];
    await mine.open(first);
    await mine.page();
    await mine.open(second);
    const said = await mine.send('/link/answer', { code: first, account: id ?? '', answer: 'yes' });
    expect(said.headers.get('Location')).toBe(`${ORIGIN}/link`);
    expect((await attacker.fetchSession()).body).toEqual({ status: 'waiting' });
    expect(await mine.page()).toContain('Does it show this code?');
  });

  test('leads those who are not signed in to Discord and from there to the program', async () => {
    const [game, mine] = [program(), browser()];
    await mine.open(await game.start(51_235));
    expect((await mine.go('/link')).headers.get('Location')).toBe(`${ORIGIN}/api/auth/discord/program`);
    // Someone who doesn't want to there isn't sent back again and again
    expect(await (await mine.go('/link?sign-in=canceled')).text()).toContain('Continue with Discord');
    expect(await mine.signIn('132')).toBe(`${ORIGIN}/link?signed-in`);
    const [address, grant] = handed(await mine.go('/link?signed-in'));
    expect(address).toBe('http://127.0.0.1:51235/?grant=(grant)');
    expect((await game.fetchSession(grant)).body).toEqual({ status: 'accepted' });
  });

  test('still has codes compared when the program may be somewhere else', async () => {
    const [game, phone, mine] = [program(), browser(), browser()];
    const code = await game.start(51_236);
    await phone.signIn('133');
    await phone.send('/link/code', { code });
    expect(await phone.page()).toContain('Does it show this code?');
    // Nor from a link on another website
    await mine.signIn('134');
    await mine.open(code, 'cross-site');
    expect(await mine.page()).toContain('Type the code');
    expect((await phone.say(true, code)).headers.get('Location')).toBe(`${ORIGIN}/link/done`);
    expect((await game.fetchSession()).body).toEqual({ status: 'accepted' });
  });

  test('takes no place to listen that makes no sense', async () => {
    for (const port of [80, 70_000, 1.5, '51234', '@elsewhere.test', null]) {
      const [game, mine] = [program(), browser()];
      await mine.signIn('135');
      await mine.open(await game.start(port));
      expect(await mine.page()).toContain('Is this your game?');
    }
  });

  test('works with a code that is typed in on another device', async () => {
    const [game, phone] = [program(), browser()];
    const code = await game.start();
    expect(await phone.page()).toContain('Type the code');
    await phone.send('/link/code', { code: code.toLowerCase().replace('-', '') });
    await phone.signIn('112');
    const asked = await phone.page();
    expect(asked).toContain(code);
    // It's somewhere else, which can be fine, but whoever is asked has to know
    expect(asked).toContain('another network');
    await phone.say(true, code);
    expect((await game.fetchSession()).body).toEqual({ status: 'accepted' });
  });

  test('says nothing about networks that are the same or that cannot be compared', async () => {
    for (const [there, here] of [
      ['203.0.113.7', '203.0.113.7'],
      ['203.0.113.7', '2001:db8:1:2::3'],
      ['2001:db8:1:2::3', '2001:db8:1:2::4'],
    ]) {
      const [game, mine] = [program(there), browser(here)];
      await mine.open(await game.start());
      await mine.signIn('113');
      expect(await mine.page()).not.toContain('another network');
    }
  });

  test('warns about the network next door, which can be of a stranger', async () => {
    const [game, mine] = [program('2001:db8:1:2::3'), browser('2001:db8:1:3::3')];
    await mine.open(await game.start());
    await mine.signIn('113');
    expect(await mine.page()).toContain('another network');
  });

  test('takes no code from links on other websites', async () => {
    const [game, mine] = [program(), browser()];
    await mine.signIn('114');
    const code = await game.start();
    for (const site of ['cross-site', 'same-site', '']) {
      await mine.open(code, site);
      expect(await mine.page()).toContain('Type the code');
    }
  });

  test('takes no answer from other websites, or for another account than the one that was shown', async () => {
    const [game, mine] = [program(), browser()];
    const code = await game.start();
    await mine.signIn('115');
    for (const from of ['http://elsewhere.test', 'null']) {
      expect((await mine.say(true, code, { Origin: from })).status).toBe(403);
      expect((await mine.send('/link/code', { code }, { Origin: from })).status).toBe(403);
    }
    const other = { code, account: crypto.randomUUID(), answer: 'yes' };
    expect((await mine.send('/link/answer', other)).headers.get('Location')).toBe(`${ORIGIN}/link`);
    // Nor from someone who isn't signed in
    expect((await browser().send('/link/answer', other)).headers.get('Location')).toBe(`${ORIGIN}/link`);
    expect((await game.fetchSession()).body).toEqual({ status: 'waiting' });
  });

  test('gives nothing to someone who only knows the code', async () => {
    const [game, thief, mine] = [program(), program(), browser()];
    const code = await game.start();
    await mine.signIn('116');
    await mine.say(true, code);
    for (const secret of [code, hash(game.secret), thief.secret, '', undefined, 5]) {
      const { body } = await thief.post('/api/program-sign-in/session', { secret });
      expect(body['status']).not.toBe('accepted');
    }
    expect(thief.cookies.size).toBe(0);
    // Not even with the secret, from another website that someone has open
    const elsewhere = { Origin: 'http://elsewhere.test' };
    expect((await thief.post('/api/program-sign-in/session', { secret: game.secret }, elsewhere)).status).toBe(403);
    expect((await game.fetchSession()).body).toEqual({ status: 'accepted' });
  });

  test('ends with a no, and when the player gives up', async () => {
    const [declined, cancelled, mine] = [program(), program(), browser()];
    const codes = [await declined.start(), await cancelled.start()] as const;
    await mine.signIn('117');
    expect((await mine.say(false, codes[0])).headers.get('Location')).toBe(`${ORIGIN}/link/declined`);
    await cancelled.post('/api/program-sign-in/cancel', { secret: cancelled.secret });
    for (const [i, one] of [declined, cancelled].entries()) {
      expect((await one.fetchSession()).body).toEqual({ status: 'over' });
      expect(await (await mine.say(true, codes[i] ?? '')).text()).toContain('No game waits with that code');
    }
  });

  test('stops those who guess codes, and those who start too many', async () => {
    const [guesser, other, spammer] = [browser(), browser(), program()];
    await guesser.signIn('118');
    const code = await program().start();
    for (let i = 0; i < 10; i++) {
      await guesser.send('/link/code', { code: 'BBBB-BBBB' });
      expect(await guesser.page()).toContain('No game waits with that code');
    }
    // From here on not even the right one, or they would know that it is
    await guesser.send('/link/code', { code });
    expect(await guesser.page()).toContain('too many wrong codes');
    expect(await (await guesser.say(true, code)).text()).toContain('too many wrong codes');
    await other.send('/link/code', { code });
    expect(await other.page()).toContain(code);

    const answers = [];
    for (let i = 0; i < 25; i++) answers.push(await spammer.post('/api/program-sign-in', { secretHash: hash(`${i}`) }));
    expect(answers.filter(({ status }) => status === 200).length).toBe(20);
    expect(answers.at(-1)?.status).toBe(429);
  });

  test('signs in to nothing once the account is gone', async () => {
    const [game, mine] = [program(), browser()];
    const code = await game.start();
    await mine.signIn('119');
    await mine.say(true, code);
    await mine.go('/api/account', { method: 'DELETE' });
    expect((await game.fetchSession()).body).toEqual({ status: 'over' });
    expect(game.cookies.size).toBe(0);
  });

  test('keeps names from being anything but words, and other websites from having the page inside', async () => {
    const [game, mine] = [program(), browser()];
    name = '<script>alert(1)</script>"';
    await mine.open(await game.start());
    await mine.signIn('120');
    name = 'someone';
    const response = await mine.go('/link');
    expect(await response.text()).not.toContain('<script');
    expect(response.headers.get('Content-Security-Policy')).toContain("frame-ancestors 'none'");
    expect(response.headers.get('Cache-Control')).toBe('no-store');
  });

  test('leads back to where someone came from', async () => {
    const mine = browser();
    expect(await mine.signIn('121', '/api/auth/discord')).toBe(`${ORIGIN}/`);
    const { searchParams } = new URL((await mine.go('/api/auth/discord/program')).headers.get('Location') ?? '');
    expect(searchParams.get('prompt')).toBe('none');
    expect(searchParams.get('redirect_uri')).toBe(`${ORIGIN}/api/auth/discord/callback`);
    // Someone else's link, and someone who changed their mind there
    const back = async (query: string) =>
      (await mine.go(`/api/auth/discord/callback?${query}`)).headers.get('Location');
    expect(await back('code=1&state=program.made-up')).toBe(`${ORIGIN}/link?sign-in=failed`);
    await mine.go('/api/auth/discord/program?other');
    const state = mine.cookies.get('sign-in') ?? '';
    expect(await back(`error=access_denied&state=${state}`)).toBe(`${ORIGIN}/link?sign-in=canceled`);
  });

  test('looks like the game', async () => {
    for (const [path, type] of [
      ['/link/style.css', 'text/css'],
      ['/link/logo.svg', 'image/svg+xml'],
      ['/link/fredoka.woff2', 'font/woff2'],
      ['/link/nunito.woff2', 'font/woff2'],
    ] as const) {
      const response = await browser().go(path);
      expect([response.status, response.headers.get('Content-Type')]).toEqual([200, type]);
    }
  });
});
