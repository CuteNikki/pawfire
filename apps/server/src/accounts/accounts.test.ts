import { SQL } from 'bun';
import { afterAll, beforeAll, describe, expect, test } from 'bun:test';

import { FIRST_LOOKS, lookAt, LOOKS_VERSION, randomLook, type Save } from '@campfire/shared';

import { setUpAccounts } from '.';
import { openDatabase } from '../database';

/** These need a database of their own, which they empty: see the README. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';

describe.skipIf(!url)('accounts', () => {
  let profile: Record<string, unknown> = {};
  /** Acts like Discord: the code is the ID of whoever signs in. */
  const discord = Bun.serve({
    port: 0,
    routes: {
      '/api/oauth2/token': {
        POST: async (request) => {
          const form = await request.formData();
          const basic = `Basic ${btoa('app:secret')}`;
          if (request.headers.get('Authorization') !== basic || form.get('code') === 'bad')
            return Response.json({ error: 'invalid_grant' }, { status: 400 });
          expect(form.get('redirect_uri')).toBe(`${ORIGIN}/api/auth/discord/callback`);
          return Response.json({ access_token: form.get('code'), token_type: 'Bearer' });
        },
      },
      '/api/users/@me': (request) =>
        Response.json({
          id: request.headers.get('Authorization')?.replace('Bearer ', ''),
          username: 'someone',
          ...profile,
        }),
    },
  });
  const game = Bun.serve({
    port: 0,
    routes: setUpAccounts(
      {
        DISCORD_CLIENT_ID: 'app',
        DISCORD_CLIENT_SECRET: 'secret',
        PUBLIC_URL: ORIGIN,
        DISCORD_URL: discord.url.origin,
      },
      openDatabase(url ?? ''),
    ).routes,
  });
  const sql = new SQL(url ?? '');

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, accounts, migrations`;
  });
  afterAll(async () => {
    await Promise.all([game.stop(true), discord.stop(true), sql.close()]);
  });

  /** A browser with cookies. */
  function browser() {
    const cookies = new Map<string, string>();
    const go = async (path: string, options: RequestInit = {}) => {
      const response = await fetch(new URL(path, game.url), {
        redirect: 'manual',
        ...options,
        headers: { Origin: ORIGIN, Cookie: [...cookies].map(([k, v]) => `${k}=${v}`).join('; '), ...options.headers },
      });
      for (const line of response.headers.getSetCookie()) {
        const { name, value, maxAge } = Bun.Cookie.parse(line);
        if (maxAge === 0 || !value) cookies.delete(name);
        else cookies.set(name, value);
      }
      return response;
    };
    const start = async () => {
      const response = await go('/api/auth/discord');
      return new URL(response.headers.get('Location') ?? '');
    };
    const signIn = async (code: string) => {
      const state = (await start()).searchParams.get('state');
      const response = await go(`/api/auth/discord/callback?code=${code}&state=${state}`);
      return response.headers.get('Location');
    };
    const account = async () => (await go('/api/account')).json();
    const put = (revision: number, save: unknown, headers = {}, looks?: number) =>
      go('/api/account', { method: 'PUT', body: JSON.stringify({ revision, save, looks }), headers });
    return { cookies, go, start, signIn, account, put };
  }
  const save = (name: string): Save => ({ name, look: randomLook(), kept: [randomLook()], catches: {} });

  test('sends people to Discord, asking only who they are', async () => {
    const { start, account } = browser();
    expect(await account()).toEqual({ status: 'guest' });
    const { origin, pathname, searchParams } = await start();
    expect([origin, pathname]).toEqual([discord.url.origin, '/oauth2/authorize']);
    expect(searchParams.get('scope')).toBe('identify');
    expect(searchParams.get('state')?.length).toBeGreaterThan(20);
  });

  test('keeps a save, and brings it to another device', async () => {
    const [one, other] = [browser(), browser()];
    expect(await one.signIn('111')).toBe(`${ORIGIN}/`);
    expect(await one.account()).toMatchObject({ status: 'signed-in', revision: 0, save: null });
    const mine = save('Mochi');
    expect(await (await one.put(0, mine)).json()).toEqual({ revision: 1 });
    await other.signIn('111');
    expect(await other.account()).toMatchObject({ revision: 1, save: mine });
  });

  test('tells who someone is at Discord, as of when they last signed in', async () => {
    const one = browser();
    const person = async () => ((await one.account()) as { person: unknown }).person;
    await one.signIn('777');
    expect(await person()).toEqual({ name: 'someone', picture: 'https://cdn.discordapp.com/embed/avatars/0.png' });
    profile = { global_name: 'Some One', avatar: 'a_12ab' };
    await one.signIn('777');
    expect(await person()).toEqual({
      name: 'Some One',
      picture: 'https://cdn.discordapp.com/avatars/777/a_12ab.png?size=128',
    });
    // Nothing that leads anywhere else
    profile = { avatar: '../elsewhere' };
    await one.signIn('777');
    expect(await person()).toMatchObject({ picture: 'https://cdn.discordapp.com/embed/avatars/0.png' });
    profile = {};
  });

  test('gives back what is newer instead of writing over it', async () => {
    const one = browser();
    await one.signIn('222');
    const [first, second] = [save('First'), save('Second')];
    await one.put(0, first);
    const late = await one.put(0, second);
    expect(late.status).toBe(409);
    expect(await late.json()).toEqual({ revision: 1, save: first });
  });

  test('keeps looks that an older game does not know', async () => {
    const one = browser();
    await one.signIn('223');
    const first = save('Crowned');
    first.look.hat = 'tiara';
    await one.put(0, first, {}, LOOKS_VERSION);
    const bare = { ...first, name: 'Renamed', look: { ...first.look, hat: 'none' } };
    const { hat } = lookAt(FIRST_LOOKS, first.look);
    expect((await one.put(1, { ...bare, look: { ...first.look, hat } })).status).toBe(200);
    expect(await one.account()).toMatchObject({ revision: 2, save: { name: 'Renamed', look: { hat: 'tiara' } } });
    // One that knows them can take it off
    await one.put(2, bare, {}, LOOKS_VERSION);
    expect(await one.account()).toMatchObject({ revision: 3, save: { look: { hat: 'none' } } });
  });

  test('takes no code without the browser that asked for it', async () => {
    const [one, other] = [browser(), browser()];
    const state = (await one.start()).searchParams.get('state');
    for (const query of [`code=333&state=${state}`, 'code=333', 'code=333&state='])
      expect((await other.go(`/api/auth/discord/callback?${query}`)).headers.get('Location')).toBe(
        `${ORIGIN}/?sign-in=failed`,
      );
    expect(await other.account()).toEqual({ status: 'guest' });
    expect(await one.signIn('bad')).toBe(`${ORIGIN}/?sign-in=failed`);
  });

  test('says nothing to someone who changed their mind', async () => {
    const one = browser();
    const state = (await one.start()).searchParams.get('state');
    const back = await one.go(`/api/auth/discord/callback?error=access_denied&state=${state}`);
    expect(back.headers.get('Location')).toBe(`${ORIGIN}/`);
  });

  test('listens only to the game, and only to saves', async () => {
    const one = browser();
    await one.signIn('444');
    expect((await one.put(0, save('A'), { Origin: 'http://elsewhere.test' })).status).toBe(403);
    expect((await one.put(0, { name: 'A' })).status).toBe(400);
    expect((await one.put(0, { ...save('A'), more: 'x'.repeat(40_000) })).status).toBe(413);
    expect((await browser().put(0, save('A'))).status).toBe(401);
    expect(await one.account()).toMatchObject({ revision: 0, save: null });
  });

  test('signs out on one device, and deletes on all', async () => {
    const [one, other] = [browser(), browser()];
    await one.signIn('555');
    await other.signIn('555');
    await one.put(0, save('Gone'));
    await one.go('/api/sign-out', { method: 'POST' });
    expect(await one.account()).toEqual({ status: 'guest' });
    expect(await other.account()).toMatchObject({ status: 'signed-in' });
    await other.go('/api/account', { method: 'DELETE' });
    expect(await other.account()).toEqual({ status: 'guest' });
    await one.signIn('555');
    expect(await one.account()).toMatchObject({ revision: 0, save: null });
  });

  test('hands out everything about someone, but nothing about who reported them', async () => {
    const [one, other] = [browser(), browser()];
    const data = async () => (await one.go('/api/account/data')).json();
    expect((await one.go('/api/account/data')).status).toBe(401);
    await one.signIn('888');
    await other.signIn('999');
    const mine = save('Mochi');
    await one.put(0, mine);
    await other.put(0, save('Maple'));
    const [{ id }, { id: friend }] = (await Promise.all([one.account(), other.account()])) as { id: string }[] as [
      { id: string },
      { id: string },
    ];
    await sql`INSERT INTO friends (asked_by, asked, state) VALUES (${id}, ${friend}, 'declined')`;
    await sql`INSERT INTO blocks (account, blocked) VALUES (${friend}, ${id})`;
    await sql`INSERT INTO mutes (account, muted) VALUES (${id}, ${friend})`;
    await sql`
      INSERT INTO camps (code, owner_id, name, is_public, size, tags, sky)
      VALUES ('BCDFGH', ${id}, 'Hollow', true, 20, '[]', '{}')`;
    await sql`
      INSERT INTO measures (discord_id, name, reason, note, measure, taken_by)
      VALUES ('888', 'Mochi', 'spam', 'Too much', 'warning', 'Mod Hazel')`;
    await sql`
      INSERT INTO reports (discord_id, name, reason, note, reported_by, camp, lines)
      VALUES ('888', 'Mochi', 'spam', 'He wrote to me', 'Clover', 'Hollow', '[]')`;
    const found = (await data()) as Record<string, unknown>;
    expect(found).toMatchObject({
      account: { id, timesSaved: 1 },
      discord: { id: '888', name: 'someone' },
      player: mine,
      camp: { name: 'Hollow', code: 'BCDFGH' },
      // Not that it was declined
      friends: [{ name: 'Maple', state: 'asked by you' }],
      blocked: [],
      muted: [{ name: 'Maple' }],
      warningsAndBans: [{ measure: 'warning', note: 'Too much' }],
      reports: { count: 1 },
    });
    expect((found['signedIn'] as unknown[]).length).toBe(1);
    const text = JSON.stringify(found);
    for (const hidden of ['Clover', 'He wrote to me', 'Mod Hazel', 'token']) expect(text).not.toContain(hidden);
  });

  test('keeps nothing that could be used to sign in, and ends old sessions', async () => {
    const one = browser();
    await one.signIn('666');
    const token = one.cookies.get('session') ?? '';
    const rows: { token_hash: string }[] = await sql`SELECT token_hash FROM sessions`;
    expect(rows.some((row) => row.token_hash === token)).toBe(false);
    await sql`UPDATE sessions SET expires_at = now() - interval '1 minute'`;
    expect(await one.account()).toEqual({ status: 'guest' });
  });
});

test('plays without accounts when something is missing', async () => {
  const { routes } = setUpAccounts({}, openDatabase('postgres://nobody'));
  const server = Bun.serve({ port: 0, routes });
  expect(await (await fetch(new URL('/api/account', server.url))).json()).toEqual({ status: 'off' });
  await server.stop(true);
});

test('stays up when the database is not there', async () => {
  const { routes } = setUpAccounts(
    {
      DISCORD_CLIENT_ID: 'app',
      DISCORD_CLIENT_SECRET: 'secret',
      PUBLIC_URL: ORIGIN,
    },
    openDatabase('postgres://nobody:none@127.0.0.1:1/none'),
  );
  const server = Bun.serve({ port: 0, routes });
  const ask = () => fetch(new URL('/api/account', server.url), { headers: { Cookie: 'session=x' } });
  expect((await ask()).status).toBe(503);
  expect((await ask()).status).toBe(503);
  await server.stop(true);
});
