import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, spyOn, test } from 'bun:test';

import { CLOSE_BANNED, randomLook, type AccountAnswer, type Save, type ServerEvent } from '@campfire/shared';

import { setUpAccounts } from '.';
import { Camp } from '../camps/camp';
import { openDatabase } from '../database';
import { Moderation, type Person } from '../moderation/moderation';
import { ModerationStore } from '../moderation/moderation-store';
import { Accounts, type Ids } from './accounts';
import { Connects } from './connects';
import { isTicket, steamIdOf } from './steam';

/** These need a database of their own, which they empty: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const KEY = 'only-for-publishers';
const ADA = '76561190000000001';
const BEE = '76561190000000002';

/** Acts like Valve: a ticket says whose it is, and which app and identity it's for. */
let isDown = false;
let isDiscordDown = false;
/** What Valve says instead of an answer. */
let nonsense: (() => Response) | null = null;
const asked: { key: string | null; address: URL }[] = [];
const steam = Bun.serve({
  port: 0,
  routes: {
    '/ISteamUserAuth/AuthenticateUserTicket/v1/': (request) => {
      const address = new URL(request.url);
      asked.push({ key: request.headers.get('x-webapi-key'), address });
      if (isDown) return new Response('no', { status: 503 });
      if (nonsense) return nonsense();
      if (request.headers.get('x-webapi-key') !== KEY) return new Response('Forbidden', { status: 403 });
      const said = Buffer.from(address.searchParams.get('ticket') ?? '', 'hex').toString();
      const [word, steamid, app, identity] = said.split(' ');
      const { appid, identity: asks } = Object.fromEntries(address.searchParams);
      if (word !== 'ticket-of' || app !== appid || identity !== asks)
        return Response.json({ response: { error: { errorcode: 101, errordesc: 'Invalid ticket' } } });
      const params = { result: 'OK', steamid, ownersteamid: BEE, vacbanned: false, publisherbanned: false };
      return Response.json({ response: { params } });
    },
  },
});
const ticketOf = (id: string, app = '480', identity = 'pawfire') =>
  Buffer.from(`ticket-of ${id} ${app} ${identity}`).toString('hex');
const app = { id: '480', key: KEY, url: steam.url.origin };
afterAll(async () => {
  await steam.stop(true);
});

describe('tickets', () => {
  test('say who someone is, and only for this game', async () => {
    expect(await steamIdOf(app, ticketOf(ADA))).toBe(ADA);
    expect(await steamIdOf(app, ticketOf(ADA, '570'))).toBeNull();
    expect(await steamIdOf(app, ticketOf(ADA, '480', 'another'))).toBeNull();
    expect(await steamIdOf(app, ticketOf('not-an-id'))).toBeNull();
    expect(asked.at(-1)?.address.href).not.toContain(KEY);
  });

  test('are only bytes as hex', () => {
    expect(isTicket(ticketOf(ADA))).toBe(true);
    for (const other of [
      undefined,
      7,
      '',
      'ab',
      'xy'.repeat(40),
      'a'.repeat(41),
      'ab'.repeat(3000),
      `${ticketOf(ADA)}&key=1`,
    ])
      expect(isTicket(other)).toBe(false);
  });

  test("that can't be checked say so without the key or the ticket", async () => {
    const problems: unknown[] = [];
    for (const broken of [
      { ...app, key: 'wrong' },
      { ...app, url: 'http://127.0.0.1:1' },
    ])
      await steamIdOf(broken, ticketOf(ADA)).catch((error: unknown) => problems.push(error));
    // Someone who hangs up in the middle of answering
    const start = 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 200\r\n\r\n{"response":';
    const half = Bun.listen({ hostname: '127.0.0.1', port: 0, socket: { data: (socket) => void socket.end(start) } });
    await steamIdOf({ ...app, url: `http://127.0.0.1:${half.port}` }, ticketOf(ADA)).catch((error: unknown) =>
      problems.push(error),
    );
    half.stop(true);
    expect(problems.length).toBe(3);
    for (const word of [KEY, 'wrong', ticketOf(ADA)]) expect(Bun.inspect(problems)).not.toContain(word);
  });
});

test('a connect is for one account, once, and for ten minutes', () => {
  let now = 0;
  const connects = new Connects(() => now);
  const user = { id: '1', name: 'Ada', avatar: null };
  const link = connects.start('ada', 5000);
  expect(connects.take('ada', '')).toBeNull();
  const handed = connects.handOver(link, user)!;
  expect(handed.port).toBe(5000);
  expect(connects.take('bee', handed.grant)).toBeNull();
  expect(connects.take('ada', handed.grant)).toEqual(user);
  expect(connects.take('ada', handed.grant)).toBeNull();
  const [first, second] = [connects.start('ada', 5000), connects.start('ada', 5001)];
  expect([connects.isWaiting(first), connects.isWaiting(second)]).toEqual([false, true]);
  const late = connects.handOver(second, user)!;
  now = 600_001;
  expect([connects.isWaiting(second), connects.handOver(second, user)]).toEqual([false, null]);
  expect(connects.take('ada', late.grant)).toBeNull();
});

describe.skipIf(!url)('Steam', () => {
  const discord = Bun.serve({
    port: 0,
    routes: {
      '/api/oauth2/token': {
        POST: async (request) =>
          isDiscordDown
            ? new Response('no', { status: 503 })
            : Response.json({ access_token: (await request.formData()).get('code') }),
      },
      '/api/users/@me': (request) => {
        const id = request.headers.get('Authorization')?.replace('Bearer ', '');
        return Response.json({ id, username: `discord-${id}` });
      },
    },
  });
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  const env = {
    DISCORD_CLIENT_ID: 'app',
    DISCORD_CLIENT_SECRET: 'secret',
    PUBLIC_URL: ORIGIN,
    DISCORD_URL: discord.url.origin,
    // One of them is also somebody's ID at Steam
    DEVELOPERS: `900 ${BEE}`,
    PROXIES: '1',
  };
  let moderation = new Moderation(new ModerationStore(database), new Set());
  const connected: (Ids & { id: string })[] = [];
  const disconnected: string[] = [];
  const { routes, visitors } = setUpAccounts(
    { ...env, STEAM_APP_ID: '480', STEAM_KEY: KEY, STEAM_URL: steam.url.origin },
    database,
    undefined,
    (ids) => {
      connected.push(ids);
      moderation.connect(ids);
    },
    (account) => void disconnected.push(account),
  );
  const game = Bun.serve({ port: 0, routes });

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
  });
  beforeEach(async () => {
    await sql`DELETE FROM accounts`;
    await sql`DELETE FROM measures`;
    await sql`DELETE FROM reports`;
    connected.length = disconnected.length = 0;
    // As after a restart, with the bans there are
    moderation = new Moderation(new ModerationStore(database), new Set());
  });
  afterAll(async () => {
    await Promise.all([game.stop(true), discord.stop(true), database.close(), sql.close()]);
  });

  /** Each comes from an address of its own, as far as the limits go. */
  let homes = 0;
  function browser() {
    const home = `10.0.0.${++homes}`;
    const cookies = new Map<string, string>();
    const go = async (path: string, method = 'GET', body?: unknown, headers = {}) => {
      const response = await fetch(new URL(path, game.url), {
        method,
        redirect: 'manual',
        body: body === undefined ? undefined : JSON.stringify(body),
        headers: {
          Origin: ORIGIN,
          Cookie: [...cookies].map(([k, v]) => `${k}=${v}`).join('; '),
          'X-Forwarded-For': home,
          ...headers,
        },
      });
      for (const line of response.headers.getSetCookie()) {
        const { name, value, maxAge } = Bun.Cookie.parse(line);
        if (maxAge === 0 || !value) cookies.delete(name);
        else cookies.set(name, value);
      }
      return response;
    };
    const leadsTo = async (path: string) => (await go(path)).headers.get('Location') ?? '';
    const account = async () =>
      (await (await go('/api/account')).json()) as Extract<AccountAnswer, { status: 'signed-in' }>;
    return { cookies, go, leadsTo, account };
  }
  /** Where a browser ends up with the link that a program has got. */
  async function comeBack(page: string, id: string, { leadsTo } = browser()) {
    const state = new URL(await leadsTo(page)).searchParams.get('state');
    return leadsTo(`/api/auth/discord/callback?code=${id}&state=${state}`);
  }
  function program() {
    const { cookies, go, leadsTo, account } = browser();
    const signIn = (id: string) => go('/api/steam-sign-in', 'POST', { ticket: ticketOf(id) });
    const signInAtDiscord = async (id: string) => {
      const state = new URL(await leadsTo('/api/auth/discord')).searchParams.get('state');
      return leadsTo(`/api/auth/discord/callback?code=${id}&state=${state}`);
    };
    const connectSteam = async (id: string) =>
      (await go('/api/account/steam', 'PUT', { ticket: ticketOf(id) })).json() as Promise<unknown>;
    const linkFor = async (port = 5000) =>
      ((await (await go('/api/account/discord', 'POST', { port })).json()) as { page: string }).page;
    const connectDiscord = async (id: string) => {
      const back = new URL(await comeBack(await linkFor(), id));
      expect(back.origin).toBe('http://127.0.0.1:5000');
      return (await go('/api/account/discord', 'PUT', { grant: back.searchParams.get('grant') })).json();
    };
    /** The answer, or that they aren't signed in. */
    const disconnect = async (place: 'discord' | 'steam') =>
      ((await (await go(`/api/account/${place}`, 'DELETE')).json()) as { result?: string }).result ?? 'signed out';
    return {
      cookies,
      go,
      leadsTo,
      signIn,
      signInAtDiscord,
      connectSteam,
      linkFor,
      connectDiscord,
      disconnect,
      account,
    };
  }
  const save = (name: string): Save => ({ name, look: randomLook(), kept: [], catches: {} });

  test('signs someone in, to the same account each time', async () => {
    const [one, other] = [program(), program()];
    expect(await one.account()).toEqual({ status: 'guest', steam: true } as never);
    expect((await one.signIn(ADA)).status).toBe(200);
    expect(await one.account()).toMatchObject({
      status: 'signed-in',
      person: null,
      connected: { discord: false, steam: true },
      role: null,
      steam: true,
    });
    const mine = save('Mochi');
    await one.go('/api/account', 'PUT', { revision: 0, save: mine });
    await other.signIn(ADA);
    expect(await other.account()).toMatchObject({ revision: 1, save: mine });
    await other.signIn(BEE);
    expect((await other.account()).save).toBeNull();
    // Whoever is a developer is one by their Discord
    expect((await other.account()).role).toBeNull();
  });

  test('lets nobody in without a good ticket', async () => {
    const one = program();
    for (const ticket of [undefined, 'nonsense', ticketOf(ADA, '570')])
      expect((await one.go('/api/steam-sign-in', 'POST', { ticket })).status).toBe(400);
    const elsewhere = { Origin: 'http://elsewhere.test' };
    expect((await one.go('/api/steam-sign-in', 'POST', { ticket: ticketOf(ADA) }, elsewhere)).status).toBe(403);
    isDown = true;
    expect((await one.signIn(ADA)).status).toBe(503);
    isDown = false;
    expect(one.cookies.size).toBe(0);
    expect(await sql`SELECT 1 FROM accounts`).toHaveLength(0);
  });

  test("says that Steam can't be asked when its answer breaks off, in one line without secrets", async () => {
    const one = program();
    const said = spyOn(console, 'error').mockImplementation(() => {});
    try {
      for (nonsense of [() => new Response('{"response":'), () => new Response('<html>busy</html>')]) {
        said.mockClear();
        expect((await one.signIn(ADA)).status).toBe(503);
        // All of it, so neither the key nor the ticket
        expect(said.mock.calls).toEqual([
          ["POST /api/steam-sign-in: Steam's answer to a ticket broke off, or wasn't one"],
        ]);
      }
      nonsense = () => Response.json(null);
      expect((await one.signIn(ADA)).status).toBe(400);
    } finally {
      nonsense = null;
      said.mockRestore();
    }
  });

  test('is off without a key', async () => {
    const without = Bun.serve({ port: 0, routes: setUpAccounts({ ...env, STEAM_APP_ID: '480' }, database).routes });
    const ask = (path: string, method = 'GET') =>
      fetch(new URL(path, without.url), {
        method,
        headers: { Origin: ORIGIN },
        body: method === 'GET' ? undefined : '{}',
      });
    expect(await (await ask('/api/account')).json()).toEqual({ status: 'guest' });
    expect((await ask('/api/steam-sign-in', 'POST')).status).toBe(404);
    expect((await ask('/api/account/discord', 'POST')).status).toBe(404);
    await without.stop(true);
  });

  test('is connected to an account from Discord, which stays the same one', async () => {
    const [one, other] = [program(), program()];
    expect((await one.go('/api/account/steam', 'PUT', { ticket: ticketOf(ADA) })).status).toBe(401);
    await one.signInAtDiscord('100');
    const mine = save('Mochi');
    await one.go('/api/account', 'PUT', { revision: 0, save: mine });
    const { id } = await one.account();
    expect(await one.connectSteam(ADA)).toEqual({ result: 'done' });
    // Once more changes nothing
    expect(await one.connectSteam(ADA)).toEqual({ result: 'done' });
    expect(connected[0]).toEqual({ id, discordId: '100', steamId: ADA });
    expect(await one.connectSteam(BEE)).toEqual({ result: 'other' });
    await other.signIn(ADA);
    expect(await other.account()).toMatchObject({
      id,
      save: mine,
      person: { name: 'discord-100' },
      connected: { discord: true, steam: true },
    });
  });

  test('has Discord connected to its account, which the browser only brings to the program', async () => {
    const [one, other] = [program(), program()];
    expect((await one.go('/api/account/discord', 'POST', { port: 5000 })).status).toBe(401);
    await one.signIn(ADA);
    const { id } = await one.account();
    expect((await one.go('/api/account/discord', 'POST', { port: 80 })).status).toBe(400);
    expect(await one.connectDiscord('100')).toEqual({ result: 'done' });
    expect(await one.connectDiscord('101')).toEqual({ result: 'other' });
    await other.signInAtDiscord('100');
    expect((await other.account()).id).toBe(id);
    // As they changed nothing, that's still theirs alone
    await other.signInAtDiscord('101');
    expect((await other.account()).id).not.toBe(id);
  });

  test("connects nobody who was sent somebody else's link", async () => {
    const [bad, victim, theirs] = [program(), program(), browser()];
    await bad.signIn(BEE);
    // Their browser asks a program on their own computer, where there's none
    const at = new URL(await theirs.leadsTo(await bad.linkFor())).searchParams.get('state');
    const comesBack = `/api/auth/discord/callback?code=100&state=${at}`;
    const back = await theirs.leadsTo(comesBack);
    expect(back).toStartWith('http://127.0.0.1:5000/?grant=');
    // Nor once more, when nothing answers there: it says yes to nothing by itself
    expect(await theirs.leadsTo(comesBack)).toStartWith('http://127.0.0.1:5000/?grant=');
    expect((await bad.account()).connected).toEqual({ discord: false, steam: true });
    // Nobody is signed in there by it either, and what it brought is no good for others
    expect(await theirs.account()).toMatchObject({ status: 'guest' });
    await victim.signIn(ADA);
    const grant = new URL(back).searchParams.get('grant');
    expect((await victim.go('/api/account/discord', 'PUT', { grant })).status).toBe(400);
    expect((await victim.go('/api/account/discord', 'PUT', {})).status).toBe(400);
  });

  test('says so when nothing came of it at Discord', async () => {
    const [one, theirs] = [program(), browser()];
    await one.signIn(ADA);
    const nowhere = `${ORIGIN}/link/not-connected`;
    expect(await theirs.leadsTo('/api/auth/discord/connect?link=nonsense')).toBe(nowhere);
    /** What the program gets to hear from the browser. */
    const hears = async (back: string) => {
      const { origin: door, searchParams } = new URL(back);
      expect(door).toBe('http://127.0.0.1:5000');
      const grant = searchParams.get('grant');
      const [first, again] = [
        await one.go('/api/account/discord', 'PUT', { grant }),
        await one.go('/api/account/discord', 'PUT', { grant }),
      ];
      // Only once, as with somebody
      expect(again.status).toBe(400);
      return first.json() as Promise<unknown>;
    };
    /** Goes to Discord and comes back like this, in the same browser or another one. */
    const comesBack = async (how: string, { leadsTo } = theirs) => {
      const at = new URL(await theirs.leadsTo(await one.linkFor()));
      expect(at.searchParams.get('prompt')).toBe('consent');
      return leadsTo(`/api/auth/discord/callback?${how}&state=${at.searchParams.get('state')}`);
    };
    expect(await hears(await comesBack('error=access_denied'))).toEqual({ result: 'canceled' });
    expect(await hears(await comesBack('error=server_error'))).toEqual({ result: 'failed' });
    expect(await hears(await comesBack(''))).toEqual({ result: 'failed' });
    // In a browser that wasn't sent there from here, nobody is connected either
    expect(await hears(await comesBack('code=100', program()))).toEqual({ result: 'failed' });
    const log = spyOn(console, 'error').mockImplementation(() => {});
    isDiscordDown = true;
    expect(await hears(await comesBack('code=100'))).toEqual({ result: 'failed' });
    isDiscordDown = false;
    log.mockRestore();
    // Another try has begun meanwhile
    const at = new URL(await theirs.leadsTo(await one.linkFor()));
    await one.linkFor();
    const late = `/api/auth/discord/callback?error=access_denied&state=${at.searchParams.get('state')}`;
    expect(await theirs.leadsTo(late)).toBe(nowhere);
    expect((await one.account()).connected).toEqual({ discord: false, steam: true });
    expect((await fetch(new URL('/link/not-connected', game.url))).status).toBe(200);
  });

  test('never makes one account out of two, and loses neither', async () => {
    const [atSteam, atDiscord] = [program(), program()];
    await atSteam.signIn(ADA);
    await atSteam.go('/api/account', 'PUT', { revision: 0, save: save('At Steam') });
    await atDiscord.signInAtDiscord('100');
    await atDiscord.go('/api/account', 'PUT', { revision: 0, save: save('At Discord') });
    expect(await atDiscord.connectSteam(ADA)).toEqual({ result: 'taken' });
    expect(await atSteam.connectDiscord('100')).toEqual({ result: 'taken' });
    expect(connected).toEqual([]);
    expect(await atSteam.account()).toMatchObject({ save: { name: 'At Steam' }, connected: { discord: false } });
    expect(await atDiscord.account()).toMatchObject({ save: { name: 'At Discord' }, connected: { steam: false } });
    // The way there is that says: without the other one
    await atSteam.go('/api/account', 'DELETE');
    expect(await atDiscord.connectSteam(ADA)).toEqual({ result: 'done' });
  });

  test('is in what someone gets to read about themselves, and gone with the account', async () => {
    const one = program();
    const data = async () => (await (await one.go('/api/account/data')).json()) as Record<string, unknown>;
    await sql`INSERT INTO measures (steam_id, name, reason, note, measure, taken_by) VALUES (${ADA}, 'M', 'spam', 'Hm', 'warn', 'Mod')`;
    await one.signIn(ADA);
    expect(await data()).toMatchObject({ discord: null, steam: { id: ADA }, warningsAndBans: [{ note: 'Hm' }] });
    await one.connectDiscord('100');
    expect(await data()).toMatchObject({ discord: { id: '100' }, steam: { id: ADA } });
    await one.go('/api/account', 'DELETE');
    expect(await sql`SELECT 1 FROM accounts`).toHaveLength(0);
    expect(await sql`SELECT 1 FROM sessions`).toHaveLength(0);
  });

  describe('and disconnecting', () => {
    /** An account that Discord 100 and Ada at Steam both lead to. */
    async function withBoth() {
      const one = program();
      await one.signIn(ADA);
      await one.go('/api/account', 'PUT', { revision: 0, save: save('Mochi') });
      expect(await one.connectDiscord('100')).toEqual({ result: 'done' });
      return { one, id: (await one.account()).id };
    }

    test('leaves the account as it is, with only one way into it', async () => {
      const { one, id } = await withBoth();
      const theirs = program();
      await theirs.signInAtDiscord('100');
      expect((await theirs.account()).id).toBe(id);
      expect(await one.disconnect('discord')).toBe('done');
      expect(disconnected).toEqual([id]);
      expect(await one.account()).toMatchObject({
        id,
        person: null,
        connected: { discord: false, steam: true },
        save: { name: 'Mochi' },
      });
      const [row] = await sql`SELECT discord_name, discord_avatar FROM accounts`;
      expect(row).toEqual({ discord_name: null, discord_avatar: null });
      // Whoever came from there is out, and gets an account of their own
      expect(await theirs.account()).toMatchObject({ status: 'guest' });
      await theirs.signInAtDiscord('100');
      expect((await theirs.account()).id).not.toBe(id);
      // Another device was faster, which changes nothing
      expect(await one.disconnect('discord')).toBe('done');
      expect(await one.disconnect('steam')).toBe('last');
      expect((await one.account()).connected).toEqual({ discord: false, steam: true });
    });

    test('works for Steam as well, which can go to another account then', async () => {
      const { one } = await withBoth();
      const other = program();
      expect(await other.disconnect('steam')).toBe('signed out');
      expect(await one.disconnect('steam')).toBe('done');
      expect(await one.disconnect('discord')).toBe('last');
      expect((await one.account()).person?.name).toBe('discord-100');
      await other.signInAtDiscord('200');
      expect(await other.connectSteam(ADA)).toEqual({ result: 'done' });
    });

    test('never takes both, also when both are asked for at once', async () => {
      const accounts = new Accounts(database);
      for (let round = 0; round < 20; round++) {
        await sql`DELETE FROM accounts`;
        const token = await accounts.signInFromSteam(ADA);
        const { id } = (await accounts.find(token))!;
        await accounts.connectDiscord(id, { id: '100', name: 'ada', avatar: null });
        const results = await Promise.all([
          accounts.disconnect(id, 'discord', token),
          accounts.disconnect(id, 'steam', token),
          // Someone comes back from there at the same moment, to this account or to a new one
          accounts.signIn({ id: '100', name: 'ada', avatar: null }).then(() => 'in'),
        ]);
        expect(results.toSorted()).toEqual(['done', 'in', 'last']);
        const [mine, others] = [await accounts.find(token), await sql`SELECT 1 FROM sessions WHERE account_id = ${id}`];
        expect([mine!.discordId, mine!.steamId].filter((one) => one !== null)).toHaveLength(1);
        expect(mine!.id).toBe(id);
        if (mine!.discordId === null) expect(others).toHaveLength(1);
      }
    });

    test('lets in no program that was allowed to before', async () => {
      const { one, id } = await withBoth();
      const [theirs, late, soon] = [program(), program(), program()];
      await theirs.signInAtDiscord('100');
      const allow = async (secret: string) => {
        const secretHash = new Bun.CryptoHasher('sha256').update(secret).digest('hex');
        const asked = await late.go('/api/program-sign-in', 'POST', { secretHash, device: 'linux' });
        const { code } = (await asked.json()) as { code: string };
        const answered = await fetch(new URL('/link/answer', game.url), {
          method: 'POST',
          redirect: 'manual',
          headers: { Origin: ORIGIN, Cookie: `session=${theirs.cookies.get('session')}` },
          body: new URLSearchParams({ code, account: id, answer: 'yes', compared: 'yes' }),
        });
        expect(answered.headers.get('Location')).toBe(`${ORIGIN}/link/done`);
      };
      const [first, second] = ['a'.repeat(43), 'b'.repeat(43)];
      await allow(first);
      await soon.go('/api/program-sign-in/session', 'POST', { secret: first });
      expect((await soon.account()).id).toBe(id);
      await allow(second);
      expect(await one.disconnect('discord')).toBe('done');
      const got = await late.go('/api/program-sign-in/session', 'POST', { secret: second });
      expect(await got.json()).toEqual({ status: 'over' });
      for (const other of [theirs, late, soon]) expect((await other.account()).status).toBe('guest' as never);
    });
  });

  describe('and bans', () => {
    /** Someone at everyone's camp, as whoever is signed in there. */
    async function visit(who: ReturnType<typeof program>, player: string) {
      const cookie = [...who.cookies].map(([k, v]) => `${k}=${v}`).join('; ');
      const visitor = await visitors!.visitorOf(new Request(ORIGIN, { headers: { Cookie: cookie } }));
      const heard: ServerEvent[] = [];
      const seen: { closed: number | null } = { closed: null };
      const person: Person = { player, visitor, name: player, look: randomLook(), browser: null, address: null };
      const close = (code: number) => {
        seen.closed = code;
        moderation.leave(player);
      };
      moderation.enter({ ...person, camp: new Camp(), send: (event) => void heard.push(event), close });
      return { person, heard, seen };
    }
    const mod = { id: Bun.randomUUIDv7(), discordId: '900', steamId: null, role: 'developer' as const };
    const ban = (player: string) =>
      moderation.measure(mod, { measure: 'game', hours: null, reason: 'insults', note: '' }, { player });
    const letsIn = (one: Person) => moderation.letsIn(one, () => {});
    const restart = async () => {
      moderation = new Moderation(new ModerationStore(database), new Set());
      moderation.goOn();
      await new ModerationStore(database).bans();
      await Bun.sleep(20);
    };

    test('count for whoever comes from Steam, also with a new account', async () => {
      const one = program();
      await one.signIn(ADA);
      const { person, seen } = await visit(one, 'ada');
      expect(await ban('ada')).toBe('done');
      expect([seen.closed, letsIn(person)]).toEqual([CLOSE_BANNED, false]);
      await one.go('/api/account', 'DELETE');
      await restart();
      await one.signIn(ADA);
      expect((await visit(one, 'ada')).seen.closed).toBe(CLOSE_BANNED);
    });

    test("don't end by connecting the other one and deleting the account", async () => {
      const one = program();
      await one.signInAtDiscord('100');
      await visit(one, 'ada');
      await ban('ada');
      expect(await one.connectSteam(ADA)).toEqual({ result: 'done' });
      await one.go('/api/account', 'DELETE');
      await one.signIn(ADA);
      expect((await visit(one, 'ada')).seen.closed).toBe(CLOSE_BANNED);
      await restart();
      expect((await visit(one, 'ada')).seen.closed).toBe(CLOSE_BANNED);
    });

    test('and reports miss neither of both when someone connects at the same moment', async () => {
      const store = new ModerationStore(database);
      const accounts = new Accounts(database);
      const because = { reason: 'spam', note: '' } as const;
      const whom = { discordId: '100', steamId: null, browser: null, name: 'ada', look: null };
      for (let round = 0; round < 40; round++) {
        await sql`DELETE FROM accounts`;
        await sql`DELETE FROM measures`;
        await sql`DELETE FROM reports`;
        const one = await accounts.find(await accounts.signIn({ id: '100', name: 'ada', avatar: null }));
        const taken = { ...whom, ...because, id: crypto.randomUUID(), measure: 'game', by: 'Mod' } as const;
        await Promise.all([
          accounts.connectSteam(one!.id, ADA),
          Bun.sleep(round % 4).then(() => store.add({ ...taken, at: new Date(), until: null })),
          Bun.sleep(round % 4).then(() => store.addReport(whom, because, 'Bee', 'Camp', [])),
        ]);
        for (const row of [...(await sql`SELECT * FROM measures`), ...(await sql`SELECT * FROM reports`)])
          expect(row).toMatchObject({ discord_id: '100', steam_id: ADA });
      }
    });

    test('are for both right away, not only after a restart', async () => {
      const one = program();
      await one.signInAtDiscord('100');
      await visit(one, 'ada');
      // Connected at another server, or just now: nobody has said so to this one yet
      await sql`UPDATE accounts SET steam_id = ${ADA} WHERE discord_id = '100'`;
      await ban('ada');
      await one.go('/api/account', 'DELETE');
      await one.signIn(ADA);
      expect((await visit(one, 'as someone new')).seen.closed).toBe(CLOSE_BANNED);
    });

    test("don't end by disconnecting, wherever they come from after that", async () => {
      const one = program();
      await one.signIn(ADA);
      await one.connectDiscord('100');
      await visit(one, 'ada');
      await ban('ada');
      expect([await one.disconnect('discord'), await one.disconnect('steam')]).toEqual(['banned', 'banned']);
      // Once it's over, they can. What was done keeps both IDs.
      await sql`UPDATE measures SET lifted_at = now()`;
      expect(await one.disconnect('discord')).toBe('done');
      await sql`UPDATE measures SET lifted_at = NULL`;
      await restart();
      const other = program();
      await other.signInAtDiscord('100');
      expect((await other.account()).connected).toEqual({ discord: true, steam: false });
      expect((await visit(other, 'from Discord')).seen.closed).toBe(CLOSE_BANNED);
      expect((await visit(one, 'from Steam')).seen.closed).toBe(CLOSE_BANNED);
    });

    test('are for both when someone disconnects at the same moment', async () => {
      const accounts = new Accounts(database);
      for (let round = 0; round < 20; round++) {
        await sql`DELETE FROM accounts`;
        await sql`DELETE FROM measures`;
        moderation = new Moderation(new ModerationStore(database), new Set());
        const one = program();
        await one.signIn(ADA);
        await one.connectDiscord('100');
        const { id } = await one.account();
        await visit(one, 'ada');
        const token = one.cookies.get('session')!;
        await Promise.all([ban('ada'), Bun.sleep(round % 4).then(() => accounts.disconnect(id, 'discord', token))]);
        for (const row of await sql`SELECT * FROM measures`)
          expect(row).toMatchObject({ discord_id: '100', steam_id: ADA });
      }
    });

    test('come along to where someone plays when they connect who is banned', async () => {
      const [one, other] = [program(), program()];
      await one.signIn(ADA);
      await visit(one, 'ada');
      await ban('ada');
      await one.go('/api/account', 'DELETE');
      await other.signInAtDiscord('200');
      const { seen } = await visit(other, 'bee');
      expect(seen.closed).toBeNull();
      expect(await other.connectSteam(ADA)).toEqual({ result: 'done' });
      expect(seen.closed).toBe(CLOSE_BANNED);
    });
  });
});
