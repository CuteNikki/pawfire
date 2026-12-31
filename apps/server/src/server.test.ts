import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'bun:test';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import {
  CLOSE_AGAIN,
  CLOSE_BANNED,
  CLOSE_ELSEWHERE,
  CLOSE_FULL,
  CLOSE_GONE,
  CLOSE_KICKED,
  EVERYONES_CAMP,
  GAMES,
  hasSnow,
  Land,
  landOf,
  newCode,
  parseCode,
  randomLook,
  seatAt,
  SNOWBALL,
  tablesOn,
  type CampListing,
  type ClientEvent,
  type Seat,
  type ServerEvent,
} from '@pawfire/shared';

import { openDatabase } from './database';
import { MOST_OF_ADDRESS } from './moderation/kept';

/** This needs a database of its own, which it empties: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
/** How long to wait for something that comes, in ms, and for what shouldn't. */
const PATIENCE = 5000;
const MOMENT = 200;
/** Where players connect from. */
const HOMES = {
  home: '192.0.2.1',
  elsewhere: '192.0.2.2',
  busy: '192.0.2.3',
  guesser: '192.0.2.4',
  school: '192.0.2.5',
  renamer: '192.0.2.6',
  // Two networks of one home, and what a proxy that hides everyone would say
  upstairs: '2001:db8:1:200::1',
  downstairs: '2001:db8:1:2ff::1',
  hidden: '172.18.0.1',
};

/** With headers, which only Bun's own has. */
const Connection = WebSocket as unknown as new (
  url: string,
  options: Bun.WebSocketOptions,
) => WebSocket & { terminate(): void };

/** The whole server, for what only happens where all of it is put together. */
describe.skipIf(!url)('the server', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  let folder: string;
  let server: Bun.Subprocess<'ignore', 'pipe', 'inherit'>;
  /** A voice server where nobody is. */
  let voices: Bun.Server<undefined>;
  let address: string;

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
    // Where nobody keeps any settings
    folder = await mkdtemp(join(tmpdir(), 'server-'));
    voices = Bun.serve({ port: 0, hostname: '127.0.0.1', fetch: () => Response.json({ rooms: [] }) });
    server = Bun.spawn([process.execPath, join(import.meta.dir, 'index.ts')], {
      cwd: folder,
      env: {
        PATH: Bun.env['PATH'],
        DATABASE_URL: url,
        PORT: '0',
        PUBLIC_URL: ORIGIN,
        PROXIES: '1',
        DISCORD_CLIENT_ID: 'app',
        DISCORD_CLIENT_SECRET: 'secret',
        DEVELOPERS: 'dev',
        SESSIONS_EVERY: String(MOMENT),
        UNSURE_EVERY: String(MOMENT),
        LIVEKIT_URL: `ws://127.0.0.1:${voices.port}`,
        LIVEKIT_API_KEY: 'key',
        LIVEKIT_API_SECRET: 'a-secret-that-is-long-enough-for-it',
      },
      stdin: 'ignore',
      stdout: 'pipe',
      stderr: 'inherit',
    });
    let said = '';
    for await (const part of server.stdout.pipeThrough(new TextDecoderStream())) {
      said += part;
      address = /Game server on (\S+)\n/.exec(said)?.[1] ?? '';
      if (address) break;
    }
  });
  beforeEach(async () => {
    await sql`DELETE FROM accounts`;
    await sql`DELETE FROM staff_actions`;
    await sql`DELETE FROM reports`;
  });
  afterAll(async () => {
    server.kill();
    await Promise.all([
      voices.stop(true),
      server.exited,
      database.close(),
      sql.close(),
      rm(folder, { recursive: true }),
    ]);
  });

  const until = async (is: () => boolean) => {
    for (const began = performance.now(); !is() && performance.now() - began < PATIENCE;) await Bun.sleep(10);
    expect(is()).toBe(true);
  };
  /** Someone with an account, who is signed in. */
  async function person(name: string, isModerator = false) {
    const id = Bun.randomUUIDv7();
    const save = JSON.stringify({ name, look: randomLook() });
    await sql`
      INSERT INTO accounts (id, discord_id, save, is_moderator)
      VALUES (${id}, ${name}, ${save}::text::jsonb, ${isModerator})`;
    const token = new Bun.CryptoHasher('sha256').update(id).digest('hex');
    await sql`INSERT INTO sessions (token_hash, account_id, expires_at) VALUES (${token}, ${id}, now() + interval '1 day')`;
    return { id, name, session: id };
  }
  /** The same one on another device. */
  async function elsewhere(one: Someone) {
    const session = Bun.randomUUIDv7();
    const hash = new Bun.CryptoHasher('sha256').update(session).digest('hex');
    await sql`INSERT INTO sessions (token_hash, account_id, expires_at) VALUES (${hash}, ${one.id}, now() + interval '1 day')`;
    return { ...one, session };
  }
  type Someone = Awaited<ReturnType<typeof person>>;
  const headersOf = (who: Someone | null, home: keyof typeof HOMES = 'home') => ({
    Origin: ORIGIN,
    'X-Forwarded-For': HOMES[home],
    ...(who && { Cookie: `session=${who.session}` }),
  });
  async function ask(
    who: Someone | null,
    method: string,
    path: string,
    body?: unknown,
    home: keyof typeof HOMES = 'home',
  ) {
    const response = await fetch(new URL(`/api/${path}`, address), {
      method,
      headers: headersOf(who, home),
      ...(body !== undefined && { body: JSON.stringify(body) }),
    });
    return { status: response.status, body: (await response.json()) as unknown };
  }
  async function makeCamp(who: Someone, isPublic = true) {
    const details = { name: 'Cozy corner', isPublic, accountsOnly: false, voice: false, size: 8, tags: [] };
    const made = await ask(who, 'POST', 'camps', { details: { ...details, island: 'medium', seed: 3 }, changes: [] });
    return (made.body as CampListing).code ?? '';
  }
  /** Opens a connection, which isn't at a camp until it joins one. */
  async function connect(who: Someone | null, home: keyof typeof HOMES = 'home') {
    const socket = new Connection(new URL('/ws', address).href, { headers: headersOf(who, home) });
    const heard: ServerEvent[] = [];
    const seen: { closed: number | null } = { closed: null };
    socket.binaryType = 'arraybuffer';
    socket.addEventListener('message', ({ data }) => {
      if (typeof data === 'string') heard.push(JSON.parse(data) as ServerEvent);
    });
    socket.addEventListener('close', ({ code }) => (seen.closed = code));
    await until(() => socket.readyState === WebSocket.OPEN);
    const does = (event: ClientEvent) => socket.send(JSON.stringify(event));
    const get = <Type extends ServerEvent['type']>(type: Type) =>
      heard.filter((event): event is Extract<ServerEvent, { type: Type }> => event.type === type);
    const join = async (camp: string | null, hidden = false) => {
      does({
        type: 'join',
        name: who?.name ?? 'Guest',
        look: randomLook(),
        camp,
        browser: null,
        ...(hidden && { hidden }),
      });
      await until(() => get('welcome').length > 0);
      return get('welcome')[0]?.you ?? '';
    };
    return { seen, does, get, join, close: () => socket.close(), breakOff: () => socket.terminate() };
  }

  test('a connection from before someone stopped looking after the game is worth nothing', async () => {
    const [dev, mod] = [await person('dev'), await person('mod', true)];
    const early = await connect(mod);
    await Bun.sleep(MOMENT);
    expect((await ask(dev, 'DELETE', `moderation/game-moderators/${mod.id}`)).status).toBe(200);
    await early.join(null, true);
    early.does({ type: 'ghost', hidden: true });
    await Bun.sleep(MOMENT);
    expect([early.get('ghost'), early.get('role'), early.get('reports')]).toEqual([[], [], []]);
    early.close();
  });

  test('a report has what got to others, whatever else was sent after that', async () => {
    const [dev, anna, ben] = [await person('dev'), await person('anna'), await person('ben')];
    const [annas, bens] = [await connect(anna), await connect(ben)];
    const she = await annas.join(null);
    const player = await bens.join(null);
    await Bun.sleep(MOMENT);
    bens.does({ type: 'chat', text: 'something awful' });
    bens.does({ type: 'chat', text: 'and more', to: she });
    await until(() => annas.get('chat').length === 2);
    // To nobody, and to everyone, but more than anyone may write
    for (let i = 0; i < 20; i++) bens.does({ type: 'chat', text: `${i}`, to: 'nobody' });
    for (let i = 0; i < 20; i++) bens.does({ type: 'chat', text: `everyone ${i}` });
    await Bun.sleep(MOMENT);
    expect((await ask(anna, 'POST', 'reports', { player, reason: 'insults', note: '' })).status).toBe(200);
    const { reports } = (await ask(dev, 'GET', 'moderation')).body as { reports: { lines: string[] }[] };
    expect(reports[0]?.lines).toEqual(annas.get('chat').map(({ text }) => text));
    for (const { close } of [annas, bens]) close();
  });

  test('a join that nobody can read is answered right away, and changes nothing for those who are in', async () => {
    const anna = await person('anna');
    const nameless = { type: 'join', name: ' ', look: randomLook(), camp: null, browser: null } as const;
    const lost = { ...nameless, name: 'anna', camp: 'nowhere' };
    for (const [event, code] of [
      [nameless, CLOSE_FULL],
      [lost, CLOSE_GONE],
    ] as const) {
      const one = await connect(anna);
      const began = performance.now();
      one.does(event);
      await until(() => one.seen.closed !== null);
      expect(one.seen.closed).toBe(code);
      expect(performance.now() - began).toBeLessThan(1000);
    }
    const [there, inTheMenu] = [await connect(anna), await connect(await person('ben'))];
    await there.join(null);
    inTheMenu.does({ type: 'menu', name: 'ben', look: randomLook(), browser: null });
    for (const one of [there, inTheMenu]) one.does(nameless);
    await Bun.sleep(MOMENT);
    expect([there.seen.closed, inTheMenu.seen.closed]).toEqual([null, null]);
    for (const { close } of [there, inTheMenu]) close();
  });

  test('whoever comes while the database is away is a guest until it is back, and then who they are', async () => {
    const anna = await person('anna');
    await sql`ALTER TABLE sessions RENAME TO away`;
    const [early, guest] = [await connect(anna), await connect(null)];
    try {
      await early.join(null);
      await guest.join(null);
      // Sent back now, they would come again and again
      await Bun.sleep(3 * MOMENT);
      expect([early.seen.closed, guest.seen.closed]).toEqual([null, null]);
    } finally {
      await sql`ALTER TABLE away RENAME TO sessions`;
    }
    await until(() => early.seen.closed !== null);
    expect([early.seen.closed, guest.seen.closed]).toEqual([CLOSE_AGAIN, null]);
    const again = await connect(anna);
    await again.join(null);
    await Bun.sleep(3 * MOMENT);
    expect(again.seen.closed).toBeNull();
    for (const { close } of [guest, again]) close();
  });

  test('nobody finds a camp by trying codes, and whoever was at one gets back to it', async () => {
    const code = await makeCamp(await person('anna'));
    const joins = (camp: string | null, was?: string) =>
      ({ type: 'join', name: 'Guest', look: randomLook(), camp, browser: null, ...(was && { was }) }) as const;
    const look = async (camp: string, home: keyof typeof HOMES = 'guesser') =>
      (await ask(null, 'GET', `camps/${camp}`, undefined, home)).status;
    const there = await connect(null, 'guesser');
    const player = await there.join(code);

    // An old link is only one of them, however often it's followed, and what can't be a code is none
    const old = newCode();
    for (let i = 0; i < 20; i++) expect([await look(old), await look('nowhere')]).toEqual([404, 404]);
    const wrong = await connect(null, 'guesser');
    wrong.does(joins(newCode()));
    await until(() => wrong.seen.closed !== null);
    expect([wrong.seen.closed, wrong.get('measure')]).toEqual([CLOSE_GONE, []]);
    // Also not with many at once
    const answers = await Promise.all(Array.from({ length: 40 }, () => look(newCode())));
    expect(answers.filter((status) => status === 404)).toHaveLength(8);
    expect(answers.filter((status) => status === 429)).toHaveLength(32);

    // Which one is right isn't told either
    expect([await look(code), await look(code, 'elsewhere'), await look(newCode(), 'elsewhere')]).toEqual([
      429, 200, 404,
    ]);
    for (const event of [joins(code), joins(newCode()), joins(newCode(), player)]) {
      const one = await connect(null, 'guesser');
      one.does(event);
      await until(() => one.seen.closed !== null);
      expect([one.seen.closed, one.get('welcome')]).toEqual([CLOSE_BANNED, []]);
      expect(one.get('measure')[0]).toMatchObject({ measure: 'game', reason: 'other', lifted: false });
      expect(one.get('measure')[0]?.note).toContain('camp codes');
    }
    // Before the server knows that they are gone, and after
    there.close();
    for (const event of [joins(code, player), joins(null)]) {
      const one = await connect(null, 'guesser');
      one.does(event);
      await until(() => one.get('welcome').length > 0);
      one.close();
    }
  });

  test('a camp gets a new code: whoever is there stays or comes back, and the old one is worth nothing to anyone else', async () => {
    const [anna, ben, cleo, dan] = [
      await person('anna'),
      await person('ben'),
      await person('cleo'),
      await person('dan'),
    ];
    for (const friend of [cleo, dan])
      await sql`INSERT INTO friends (asked_by, asked, state) VALUES (${anna.id}, ${friend.id}, 'friends')`;
    const details = { name: 'Cozy corner', isPublic: false, accountsOnly: false, voice: true, size: 8, tags: [] };
    const made = { details: { ...details, island: 'medium', seed: 3 }, changes: [] };
    const old = ((await ask(anna, 'POST', 'camps', made)).body as CampListing).code ?? '';
    const come = async (camp: string, browser: string, who: Someone | null = null) => {
      const one = await connect(who, 'elsewhere');
      one.does({ type: 'join', name: who?.name ?? 'Guest', look: randomLook(), camp, browser });
      await until(() => one.get('welcome').length > 0 || one.seen.closed !== null);
      return { ...one, isIn: one.get('welcome').length > 0, you: one.get('welcome')[0]?.you ?? '' };
    };
    const browserOf = (letter: string) => letter.repeat(32);
    const roomsOf = ({ get }: Awaited<ReturnType<typeof connect>>) =>
      get('voice').map(({ token }) => {
        const { video } = JSON.parse(atob((token.split('.')[1] ?? '').replace(/-/g, '+').replace(/_/g, '/'))) as {
          video: { room: string };
        };
        return video.room;
      });
    const annas = await come(old, browserOf('a'), anna);
    const loses = await come(old, browserOf('b'));
    const leaves = await come(old, browserOf('c'));
    const kicked = await come(old, browserOf('d'));
    const early = await come(old, browserOf('e'));
    const [cleos, dans] = [await connect(cleo), await connect(dan)];
    for (const one of [cleos, dans]) await one.join(null);
    const listOf = async (who: Someone) =>
      ((await ask(who, 'GET', 'friends')).body as { friends: { id: string; camp: { code: string } | null }[] }).friends;
    const [tie]: { id: string }[] = await sql`SELECT id FROM friends WHERE asked = ${cleo.id}`;
    expect((await ask(anna, 'POST', `friends/${tie?.id}/invite`)).status).toBe(200);
    await Bun.sleep(MOMENT);
    const news = [cleos, dans].map(({ get }) => get('friends').length);
    // Right before
    early.breakOff();
    await Bun.sleep(MOMENT);

    // Only the owner can, and only from the game itself
    const seen = { code: old };
    expect((await ask(null, 'POST', 'camps/mine/code', seen)).status).toBe(401);
    expect((await ask(ben, 'POST', 'camps/mine/code', seen)).status).toBe(404);
    expect((await ask(ben, 'POST', `camps/${old}/code`, seen)).status).toBe(404);
    const answers = await Promise.all([1, 2].map(() => ask(anna, 'POST', 'camps/mine/code', seen)));
    const { code } = (answers[0]?.body ?? {}) as { code: string };
    expect(answers.map(({ status, body }) => [status, body])).toEqual([1, 2].map(() => [200, { code }]));
    expect(parseCode(code)).toBe(code);
    expect(code).not.toBe(old);
    await Bun.sleep(MOMENT);
    for (const { get, seen } of [annas, loses, leaves, kicked]) {
      expect(get('about').map(({ about }) => about.code)).toEqual([code]);
      expect(seen.closed).toBeNull();
    }
    // Whoever is invited still sees where to, and nobody else hears that anything happened
    expect([cleos, dans].map(({ get }, i) => get('friends').length - (news[i] ?? 0))).toEqual([1, 0]);
    expect((await listOf(cleo)).map(({ camp }) => camp?.code)).toEqual([code]);
    expect((await listOf(dan)).map(({ camp }) => camp)).toEqual([null]);

    expect((await ask(anna, 'POST', 'camps/mine/kept-out', { player: kicked.you, stays: false })).status).toBe(200);
    loses.breakOff();
    leaves.close();
    await Bun.sleep(MOMENT);
    const look = async (camp: string) => {
      const { status, body } = await ask(null, 'GET', `camps/${camp}`, undefined, 'elsewhere');
      return { status, body };
    };
    expect(await look(old)).toEqual(await look(newCode()));
    const gone = [
      await come(old, browserOf('c')),
      await come(old, browserOf('d')),
      await come(old, browserOf('f')),
      await come(old, browserOf('f'), ben),
    ];
    expect(gone.map(({ seen, get }) => [seen.closed, get('about'), get('welcome')])).toEqual(
      gone.map(() => [CLOSE_GONE, [], []]),
    );
    // With what a game says that has never heard of the new one
    const back = [await come(old, browserOf('b')), await come(old, browserOf('e'))];
    expect(back.map(({ get }) => get('welcome')[0]?.about.code)).toEqual([code, code]);
    const late = await come(code, browserOf('g'));
    await until(() => late.get('voice').length > 0 && back.every(({ get }) => get('voice').length > 0));
    expect(new Set([annas, loses, late, ...back].flatMap(roomsOf)).size).toBe(1);
    // Before the server knows that the connection is gone
    const twice = await come(old, browserOf('b'));
    expect(twice.isIn).toBe(true);
    // They came in with the new one, and it works for whoever comes along
    expect((await look(code)).status).toBe(200);
    for (const { close } of [annas, cleos, dans, late, twice, ...back]) close();
  });

  test('a party whose leader called them to a camp hears of its new code', async () => {
    const [anna, ben] = [await person('anna'), await person('ben')];
    const old = await makeCamp(anna);
    const [before, bens] = [await connect(anna), await connect(ben)];
    await before.join(null);
    const you = await bens.join(null);
    expect((await ask(anna, 'POST', 'party')).status).toBe(200);
    await ask(anna, 'POST', 'party/invites', { who: you });
    await until(() => bens.get('party').some(({ invites }) => invites.length > 0));
    const invite = bens.get('party').at(-1)?.invites[0]?.id ?? '';
    expect((await ask(ben, 'PUT', `parties/${invite}`)).status).toBe(200);
    const annas = await connect(anna);
    await annas.join(old);
    const known = () =>
      bens
        .get('party')
        .at(-1)
        ?.party?.members.find(({ name }) => name === 'anna')?.camp?.code;
    await until(() => known() === old);
    const { code } = (await ask(anna, 'POST', 'camps/mine/code', { code: old })).body as { code: string };
    await until(() => known() === code);
    expect(known()).toBe(code);
    for (const { close } of [before, bens, annas]) close();
  });

  test('whoever was sent out hears nothing of the new code, neither from a friend who had invited them nor from their party', async () => {
    const [anna, ben, cleo] = [await person('anna'), await person('ben'), await person('cleo')];
    const [tie]: { id: string }[] = await sql`
      INSERT INTO friends (asked_by, asked, state) VALUES (${ben.id}, ${cleo.id}, 'friends') RETURNING id`;
    const old = await makeCamp(anna, false);
    const [bens, cleos, back] = [await connect(ben), await connect(cleo), await connect(cleo)];
    await bens.join(old);
    await cleos.join(null);
    expect((await ask(ben, 'POST', 'party')).status).toBe(200);
    expect((await ask(ben, 'POST', 'party/invites', { who: tie?.id })).status).toBe(200);
    await until(() => cleos.get('party').some(({ invites }) => invites.length > 0));
    const invite = cleos.get('party').at(-1)?.invites[0]?.id ?? '';
    expect((await ask(cleo, 'PUT', `parties/${invite}`)).status).toBe(200);
    expect((await ask(ben, 'POST', `friends/${tie?.id}/invite`)).status).toBe(200);
    expect((await ask(ben, 'POST', 'party/call')).status).toBe(200);
    const known = async ({ get } = cleos) => {
      const { friends } = (await ask(cleo, 'GET', 'friends')).body as { friends: { camp: { code: string } | null }[] };
      const { party } = get('party').at(-1) ?? {};
      return [friends[0]?.camp?.code, party?.members.find(({ name }) => name === 'ben')?.camp?.code];
    };
    await until(
      () =>
        cleos
          .get('party')
          .at(-1)
          ?.party?.members.some(({ camp }) => camp !== null) ?? false,
    );
    expect(await known()).toEqual([old, old]);

    const there = await connect(cleo);
    const you = await there.join(old);
    expect((await ask(anna, 'POST', 'camps/mine/kept-out', { player: you, stays: false })).status).toBe(200);
    await until(() => there.seen.closed !== null);
    const { code } = (await ask(anna, 'POST', 'camps/mine/code', { code: old })).body as { code: string };
    // Then they're in the menu again
    await back.join(null);
    await until(() => back.get('party').at(-1)?.party?.members.length === 2);
    expect(await known(back)).toEqual([undefined, undefined]);
    // Unless they are invited once more
    expect((await ask(ben, 'POST', `friends/${tie?.id}/invite`)).status).toBe(200);
    expect((await known(back))[0]).toBe(code);
    for (const { close } of [bens, cleos, there, back]) close();
  });

  test('a game that gave up on a silent connection itself comes back with the old code, but nobody who left or was sent out', async () => {
    const anna = await person('anna');
    const old = await makeCamp(anna);
    const come = async (browser: string, was?: string) => {
      const one = await connect(null, 'elsewhere');
      one.does({ type: 'join', name: 'Guest', look: randomLook(), camp: old, browser, ...(was && { was }) });
      await until(() => one.get('welcome').length > 0 || one.seen.closed !== null);
      return { ...one, isIn: one.get('welcome').length > 0, you: one.get('welcome')[0]?.you ?? '' };
    };
    const [silent, leaver, sentOut] = ['a'.repeat(32), 'b'.repeat(32), 'c'.repeat(32)];
    const [one, other, third] = [await come(silent), await come(leaver), await come(sentOut)];
    const { code } = (await ask(anna, 'POST', 'camps/mine/code', { code: old })).body as { code: string };
    expect((await ask(anna, 'POST', 'camps/mine/kept-out', { player: third.you, stays: false })).status).toBe(200);
    // Just as whoever leaves, only that the game says who it was when it comes back
    one.close();
    other.close();
    await Bun.sleep(MOMENT);
    const back = await come(silent, one.you);
    expect(back.get('welcome')[0]?.about.code).toBe(code);
    const others = [await come(leaver), await come(leaver, one.you), await come(sentOut, third.you)];
    expect(others.map(({ isIn, seen }) => [isIn, seen.closed])).toEqual(others.map(() => [false, CLOSE_GONE]));
    back.close();
  });

  test('wrong codes count for the old one of a camp too, but not for whoever was there', async () => {
    const anna = await person('anna');
    const old = await makeCamp(anna);
    const come = async (browser: string, camp = old) => {
      const one = await connect(null, 'renamer');
      one.does({ type: 'join', name: 'Guest', look: randomLook(), camp, browser });
      await until(() => one.get('welcome').length > 0 || one.seen.closed !== null);
      return one;
    };
    const [mine, other] = ['a'.repeat(32), 'b'.repeat(32)];
    const there = await come(mine);
    expect((await ask(anna, 'POST', 'camps/mine/code', { code: old })).status).toBe(200);
    const look = async (camp: string) => (await ask(null, 'GET', `camps/${camp}`, undefined, 'renamer')).status;
    const tries: number[] = [await look(old)];
    for (let i = 0; i < 9; i++) tries.push(await look(newCode()));
    expect([...tries, await look(old)]).toEqual([...tries.map(() => 404), 429]);
    there.breakOff();
    await Bun.sleep(MOMENT);
    expect((await come(other)).seen.closed).toBe(CLOSE_BANNED);
    const back = await come(mine);
    expect(back.get('welcome')).toHaveLength(1);
    back.close();
  });

  test('guests from one place leave room for everyone else, and whoever has an account gets in with them', async () => {
    const someone = () => crypto.randomUUID().replaceAll('-', '');
    const browsers = Array.from({ length: 40 }, someone);
    const come = async (browser: string, was?: string, home: keyof typeof HOMES = 'school', who?: Someone) => {
      const one = await connect(who ?? null, home);
      one.does({ type: 'join', name: 'Guest', look: randomLook(), camp: null, browser, ...(was && { was }) });
      await until(() => one.get('welcome').length > 0 || one.seen.closed !== null);
      return { ...one, browser, you: one.get('welcome')[0]?.you };
    };
    // Also not all at once
    const all = await Promise.all(browsers.map((browser) => come(browser)));
    const [there, others] = [all.filter(({ you }) => you), all.filter(({ you }) => !you)];
    expect(there).toHaveLength(20);
    for (const { seen, get } of others) {
      expect(seen.closed).toBe(CLOSE_BANNED);
      expect(get('measure')[0]).toMatchObject({ measure: 'game', reason: 'other', lifted: false });
      expect(get('measure')[0]?.note).toContain('Sign in');
    }
    const anna = await come(someone(), undefined, 'school', await person('anna'));
    const guest = await come(someone(), undefined, 'elsewhere');
    // Who lost the connection has their place, and only one
    const [first] = there;
    const back = await come(first?.browser ?? '', first?.you);
    const late = await come(someone());
    expect([anna, guest, back, late].map(({ you }) => Boolean(you))).toEqual([true, true, true, false]);
    // They are all still welcome at another camp, and here once there's room
    const own = await connect(null, 'school');
    await own.join(await makeCamp(await person('ben')));
    back.close();
    await Bun.sleep(MOMENT);
    const next = await come(someone());
    expect(next.you).toBeString();
    for (const { close } of [...there, anna, guest, own, next]) close();
    await Bun.sleep(MOMENT);
  });

  test('all networks of a home share its places for guests, and nobody shares any where everyone may seem to be', async () => {
    const come = async (home: keyof typeof HOMES) => {
      const one = await connect(null, home);
      const browser = crypto.randomUUID().replaceAll('-', '');
      one.does({ type: 'join', name: 'Guest', look: randomLook(), camp: null, browser });
      await until(() => one.get('welcome').length > 0 || one.seen.closed !== null);
      return { ...one, isIn: one.get('welcome').length > 0 };
    };
    const many = (home: keyof typeof HOMES, count: number) =>
      Promise.all(Array.from({ length: count }, () => come(home)));
    const family = [...(await many('upstairs', 15)), ...(await many('downstairs', 15))];
    const hidden = await many('hidden', 25);
    expect([family, hidden].map((all) => all.filter(({ isIn }) => isIn).length)).toEqual([20, 25]);
    for (const { close } of [...family, ...hidden]) close();
    await Bun.sleep(MOMENT);

    // Nor does someone who tries codes there keep the others from their camps
    const code = await makeCamp(await person('anna'));
    const look = async (camp: string) => (await ask(null, 'GET', `camps/${camp}`, undefined, 'hidden')).status;
    const answers = await Promise.all(Array.from({ length: 40 }, () => look(newCode())));
    expect(answers.every((status) => status === 404)).toBe(true);
    expect(await look(code)).toBe(200);
  });

  test('what someone writes in the first moment counts like everything else', async () => {
    const [dev, anna, ben, cleo] = [
      await person('dev'),
      await person('anna'),
      await person('ben'),
      await person('cleo'),
    ];
    const [annas, bens] = [await connect(anna), await connect(ben)];
    await annas.join(null);
    const player = await bens.join(null);
    await Bun.sleep(MOMENT);
    const ban = { player, measure: 'chat', reason: 'insults', note: '', hours: 1 };
    expect((await ask(dev, 'POST', 'moderation/measures', ban)).body).toEqual({ result: 'done' });
    bens.close();
    // Before the server knows who they are
    const [again, cleos] = [await connect(ben), await connect(cleo)];
    for (const [name, { does }] of [
      ['ben', again],
      ['cleo', cleos],
    ] as const) {
      does({ type: 'join', name, look: randomLook(), camp: null, browser: null });
      does({ type: 'chat', text: `from ${name}` });
    }
    await until(() => annas.get('chat').length > 0);
    await Bun.sleep(MOMENT);
    expect(annas.get('chat').map(({ text }) => text)).toEqual(['from cleo']);
    const about = { player: cleos.get('welcome')[0]?.you ?? '', reason: 'insults', note: '' };
    expect((await ask(anna, 'POST', 'reports', about)).status).toBe(200);
    const { reports, measures } = (await ask(dev, 'GET', 'moderation')).body as {
      reports: { lines: string[] }[];
      measures: { id: string }[];
    };
    expect(reports[0]?.lines).toEqual(['from cleo']);
    // It's for this address too, and so for the guests of the other tests
    expect((await ask(dev, 'DELETE', `moderation/measures/${measures[0]?.id}`)).status).toBe(200);
    for (const { close } of [annas, again, cleos]) close();
  });

  test('whoever is blocked gets no seat across from those who blocked them, and no snowball of theirs hits', async () => {
    const [dev, anna, ben, cleo] = [
      await person('dev'),
      await person('anna'),
      await person('ben'),
      await person('cleo'),
    ];
    const lines = [await connect(dev), await connect(anna), await connect(ben), await connect(cleo)] as const;
    const [devs, annas, bens, cleos] = lines;
    const land = new Land(landOf(EVERYONES_CAMP));
    const table = tablesOn(land.props).findIndex(({ shape }) => GAMES[shape] === 'ticTacToe');
    const poseAt = (x: number, z: number) => ({ x, y: land.floorHeight(x, z), z, yaw: 0, speed: 0, grounded: true });
    const bySeat = (seat: Seat) => {
      const { x, z } = seatAt(tablesOn(land.props)[table]!, seat);
      return poseAt(x, z);
    };
    const come = async ({ does, get }: (typeof lines)[number], name: string, at: ReturnType<typeof poseAt>) => {
      does({ type: 'join', name, look: randomLook(), camp: null, browser: null, at });
      await until(() => get('welcome').length > 0);
      return get('welcome')[0]?.you ?? '';
    };
    await devs.join(null);
    const she = await come(annas, 'anna', bySeat(0));
    const he = await come(bens, 'ben', bySeat(1));
    const other = await come(cleos, 'cleo', bySeat(1));
    await Bun.sleep(MOMENT);
    expect((await ask(anna, 'POST', 'blocks', { player: he })).status).toBe(200);

    annas.does({ type: 'sit-down', table, seat: 0, game: 'ticTacToe' });
    await until(() => bens.get('table').length > 0);
    bens.does({ type: 'sit-down', table, seat: 1, game: 'ticTacToe' });
    // It tells him who sits there, so that his game doesn't believe that he does
    await until(() => bens.get('table').length === 2);
    expect(bens.get('table')[1]).toMatchObject({ table, state: { seats: [she, null], moves: null } });
    expect(annas.get('table')).toHaveLength(1);
    cleos.does({ type: 'sit-down', table, seat: 1, game: 'ticTacToe' });
    await until(() => annas.get('table').length === 2);
    expect(annas.get('table')[1]).toMatchObject({ table, state: { seats: [she, other], moves: [] } });
    // Nor the other way around
    for (const { does } of [annas, cleos]) does({ type: 'get-up' });
    bens.does({ type: 'sit-down', table, seat: 1, game: 'ticTacToe' });
    await until(() => annas.get('table').at(-1)?.state.seats[1] === he);
    const [hers, his] = [annas.get('table').length, bens.get('table').length];
    annas.does({ type: 'sit-down', table, seat: 0, game: 'ticTacToe' });
    await until(() => annas.get('table').length > hers);
    expect(annas.get('table').at(-1)?.state.seats).toEqual([null, he]);
    expect(bens.get('table')).toHaveLength(his);
    bens.does({ type: 'get-up' });

    // The one who throws it says whom it hits, and everyone else sees it fly on if that's nobody
    devs.does({ type: 'season', change: 'winter' });
    const spots = Array.from({ length: 900 }, (_, i) => poseAt((i % 30) * 2 - 30, Math.floor(i / 30) * 2 - 30));
    const snowy = spots.find((spot) => hasSnow(land, 'winter', spot) && land.near(spot.x, spot.z).length === 0)!;
    const from = { x: snowy.x, y: snowy.y + SNOWBALL.high, z: snowy.z };
    const velocity = { x: 0, y: 1, z: SNOWBALL.speed * 0.9 };
    for (const { close } of [annas, bens, cleos]) close();
    const [ben2, cleo2, anna2] = [await connect(ben), await connect(cleo), await connect(anna)];
    await come(ben2, 'ben', snowy);
    await come(cleo2, 'cleo', snowy);
    const target = await come(anna2, 'anna', poseAt(snowy.x, snowy.z + 5));
    await Bun.sleep(MOMENT);
    for (const line of [ben2, cleo2]) {
      line.does({ type: 'snowball' });
      line.does({ type: 'throw', from, velocity });
    }
    await until(() => anna2.get('throw').length === 2);
    await Bun.sleep(600);
    for (const line of [ben2, cleo2]) line.does({ type: 'splat', to: target });
    await until(() => anna2.get('splat').length > 0);
    await Bun.sleep(MOMENT);
    expect(anna2.get('splat').map(({ id }) => id)).toEqual([cleo2.get('welcome')[0]?.you ?? '']);
    devs.does({ type: 'season', change: 'go' });
    await Bun.sleep(MOMENT);
    for (const { close } of [devs, ben2, cleo2, anna2]) close();
  }, 15_000);

  test("whoever can't write can't roll a die or flip a coin either, and hears why", async () => {
    const [dev, anna, ben] = [await person('dev'), await person('anna'), await person('ben')];
    const [annas, bens] = [await connect(anna), await connect(ben)];
    await annas.join(null);
    const player = await bens.join(null);
    await Bun.sleep(MOMENT);
    bens.does({ type: 'roll', of: 'coin' });
    await until(() => annas.get('roll').length === 1);
    const ban = { player, measure: 'chat', reason: 'spam', note: '', hours: 1 };
    expect((await ask(dev, 'POST', 'moderation/measures', ban)).body).toEqual({ result: 'done' });
    await until(() => bens.get('measure').length === 1);
    for (const of of ['dice', 'coin', 'dice'] as const) bens.does({ type: 'roll', of });
    await until(() => bens.get('measure').length === 2);
    expect(bens.get('measure')[1]).toMatchObject({ measure: 'chat', reason: 'spam', lifted: false });
    // Nor before it's clear who they are
    bens.close();
    const again = await connect(ben);
    again.does({ type: 'join', name: 'ben', look: randomLook(), camp: null, browser: null });
    again.does({ type: 'roll', of: 'dice' });
    annas.does({ type: 'roll', of: 'dice' });
    await until(() => annas.get('roll').length > 1 && again.get('measure').length > 0);
    await Bun.sleep(MOMENT);
    expect(annas.get('roll').map(({ name }) => name)).toEqual(['ben', 'anna']);
    expect(bens.get('measure')).toHaveLength(2);
    const { measures } = (await ask(dev, 'GET', 'moderation')).body as { measures: { id: string }[] };
    expect((await ask(dev, 'DELETE', `moderation/measures/${measures[0]?.id}`)).status).toBe(200);
    for (const { close } of [annas, again]) close();
  });

  test('nobody gets a line with a hateful word, wherever it was written, and whoever wrote it hears why', async () => {
    const [dev, anna, ben, cleo] = [
      await person('dev'),
      await person('anna'),
      await person('ben'),
      await person('cleo'),
    ];
    await sql`INSERT INTO friends (asked_by, asked, state) VALUES (${anna.id}, ${ben.id}, 'friends')`;
    const { friends } = (await ask(ben, 'GET', 'friends')).body as { friends: { id: string }[] };
    const friend = friends[0]?.id ?? '';
    const annas = await connect(anna);
    const she = await annas.join(null);
    await Bun.sleep(MOMENT);
    const told = "That message wasn't sent, as it has a word that isn't allowed here.";
    const bans: string[] = [];
    /** Has the ban of whoever wrote it end again. */
    const forgive = async () => {
      const { measures } = (await ask(dev, 'GET', 'moderation')).body as {
        measures: { id: string; isOn: boolean; tried: string; by: string }[];
      };
      for (const { id, tried, by, isOn } of measures) {
        if (!isOn) continue;
        expect(by).toBe('Automatic');
        bans.push(tried);
        await ask(dev, 'DELETE', `moderation/measures/${id}`);
      }
    };
    const lines: ClientEvent[] = [
      { type: 'chat', text: 'n1gger 1' },
      { type: 'chat', text: 'n1gger 2', action: true },
      { type: 'chat', text: 'n1gger 3', to: she },
      { type: 'friend-chat', text: 'n1gger 4', to: friend },
      { type: 'party-chat', text: 'n1gger 5' },
    ];
    for (const isInMenu of [false, true]) {
      for (const line of lines.slice(isInMenu ? 3 : 0)) {
        const bens = await connect(ben);
        if (isInMenu) bens.does({ type: 'menu', name: 'ben', look: randomLook(), browser: null });
        else await bens.join(null);
        await Bun.sleep(MOMENT);
        bens.does(line);
        bens.does({ type: 'chat', text: 'and something else' });
        await until(() => bens.get('measure').length > 0);
        // Older games only show something in the menu if it's from the party
        const inMenu = { type: 'party-chat' as const, id: '', name: 'Pawfire', text: told };
        expect(bens.get('announcement').map(({ text }) => text)).toEqual(isInMenu ? [] : [told]);
        expect(bens.get('measure')[0]).toMatchObject({ measure: 'chat', lifted: false, reason: 'other' });
        expect([bens.get('chat'), bens.get('friend-chat'), bens.get('party-chat')]).toEqual([
          [],
          [],
          isInMenu ? [inMenu] : [],
        ]);
        expect(bens.seen.closed).toBeNull();
        await Bun.sleep(50);
        await forgive();
        bens.close();
      }
    }
    expect(bans).toEqual(['n1gger 1', 'n1gger 2', 'n1gger 3', 'n1gger 4', 'n1gger 5', 'n1gger 4', 'n1gger 5']);
    // It may be a coincidence, so it only isn't sent
    const cleos = await connect(cleo);
    await cleos.join(null);
    await Bun.sleep(MOMENT);
    for (const text of ['n i g g a', 'nig', 'ger', 'sorry']) cleos.does({ type: 'chat', text });
    await until(() => annas.get('chat').length === 2);
    expect(annas.get('chat').map(({ text }) => text)).toEqual(['nig', 'sorry']);
    // It says so, as a real announcement sounds different
    const refusal = { type: 'announcement' as const, text: told, failed: true as const };
    expect(cleos.get('announcement')).toEqual([refusal, refusal]);
    expect(cleos.get('measure')).toEqual([]);
    // Also not from a developer, who may quote it but not to everyone
    const devs = await connect(dev);
    await devs.join(null);
    await Bun.sleep(MOMENT);
    devs.does({ type: 'announce', text: 'nigger' });
    devs.does({ type: 'announce', text: 'all is well' });
    await until(() => annas.get('announcement').length > 0);
    expect(annas.get('announcement').map(({ text }) => text)).toEqual(['all is well']);
    expect([devs.get('measure'), annas.get('friend-chat')]).toEqual([[], []]);
    for (const { close } of [annas, cleos, devs]) close();
  });

  test('a name with a hateful word is not shown to anyone, and keeps nobody from playing', async () => {
    const [anna, ben] = [await person('anna'), await person('n1gger')];
    const isAllowed = async (name: unknown) => (await ask(null, 'POST', 'name', { name })).body;
    expect([await isAllowed('Nigel'), await isAllowed('N1gger')]).toEqual([{ isAllowed: true }, { isAllowed: false }]);
    expect((await ask(null, 'POST', 'name', {})).status).toBe(400);
    // Their account had it before
    await sql`INSERT INTO friends (asked_by, asked, state) VALUES (${anna.id}, ${ben.id}, 'friends')`;
    const { friends } = (await ask(anna, 'GET', 'friends')).body as { friends: { name: string }[] };
    expect(friends[0]?.name).toBe('Someone');
    const annas = await connect(anna);
    const code = await makeCamp(anna);
    await annas.join(code);
    const bens = await connect(ben);
    await bens.join(code);
    expect(
      bens
        .get('welcome')[0]
        ?.players.map(({ name }) => name)
        .toSorted(),
    ).toEqual(['Someone', 'anna']);
    await until(() => bens.get('announcement').length > 0 && annas.get('joined').length > 0);
    expect(annas.get('joined')[0]?.player.name).toBe('Someone');
    expect(annas.get('announcement')).toEqual([]);

    // The same for camps
    const details = {
      isPublic: true,
      accountsOnly: false,
      voice: false,
      size: 8,
      tags: [],
      island: 'medium',
      seed: 3,
    } as const;
    const bad = { ...details, name: 'Nigga camp' };
    expect((await ask(ben, 'POST', 'camps', { details: bad, changes: [] })).status).toBe(422);
    expect((await ask(anna, 'PUT', 'camps/mine', { details: bad, changes: [] })).status).toBe(422);
    await Bun.sleep(MOMENT);
    annas.does({ type: 'details', details: { ...bad, tags: [] } });
    annas.does({ type: 'details', details: { ...details, tags: [], name: 'Nigerian camp' } });
    await until(() => bens.get('about').length > 0);
    expect(bens.get('about').map(({ about }) => about.name)).toEqual(['Nigerian camp']);
    expect(annas.get('announcement')).toHaveLength(1);
    const hers = Bun.randomUUIDv7();
    await sql`INSERT INTO accounts (id, discord_id) VALUES (${hers}, 'old')`;
    await sql`
      INSERT INTO camps (code, owner_id, name, is_public, accounts_only, voice, size, tags, island, seed, sky)
      SELECT 'BCDFGH', ${hers}, 'nigga', is_public, accounts_only, voice, size, tags, island, seed, sky FROM camps WHERE code = ${code}`;
    expect((await ask(null, 'GET', 'camps/BCDFGH')).body).toMatchObject({ name: 'Camp' });
    for (const { close } of [annas, bens]) close();
  });

  test('nobody gets out of a report by coming back again and again', async () => {
    const [dev, anna, ben] = [await person('dev'), await person('anna'), await person('ben')];
    const [annas, theirs] = [await connect(anna), await connect(null, 'elsewhere')];
    await annas.join(null);
    const player = await theirs.join(null);
    theirs.does({ type: 'chat', text: 'something awful' });
    await until(() => annas.get('chat').length > 0);
    theirs.close();
    const again = async () => {
      const guest = await connect(null, 'elsewhere');
      await guest.join(null);
      for (let i = 0; i < 5; i++) guest.does({ type: 'chat', text: 'x' });
      guest.does({ type: 'ping' });
      await until(() => guest.get('pong').length > 0);
      guest.close();
    };
    // Until nobody hears them anymore, which must happen
    for (let round = 0, before = -1; round < 320 && annas.get('chat').length > before; round++) {
      before = annas.get('chat').length;
      await Promise.all(Array.from({ length: 10 }, again));
    }
    // Whoever is stopped is told, and nobody else is stopped, also not at the same address
    const [guest, bens, other] = [
      await connect(null, 'elsewhere'),
      await connect(ben, 'elsewhere'),
      await connect(null),
    ];
    for (const [text, one] of Object.entries({ guest, ben: bens, other })) {
      await one.join(null);
      one.does({ type: 'chat', text });
    }
    await until(() => guest.get('announcement').length > 0);
    await until(() => annas.get('chat').some(({ text }) => text === 'other'));
    await Bun.sleep(MOMENT);
    const heard = annas.get('chat').map(({ text }) => text);
    expect(heard.filter((text) => text !== 'x')).toEqual(['something awful', 'ben', 'other']);
    expect(heard.length).toBeLessThan(MOST_OF_ADDRESS);
    expect([bens.get('announcement'), other.get('announcement')]).toEqual([[], []]);
    expect((await ask(anna, 'POST', 'reports', { player, reason: 'insults', note: '' })).body).toEqual({
      result: 'done',
    });
    const { reports } = (await ask(dev, 'GET', 'moderation')).body as { reports: { lines: string[] }[] };
    expect(reports[0]?.lines).toEqual(['something awful']);
    for (const { close } of [annas, guest, bens, other]) close();
  }, 60_000);

  test('until it is clear who someone is, only their first lines wait, and nobody sees them write', async () => {
    const [anna, ben] = [await person('anna'), await person('ben')];
    const [annas, bens] = [await connect(anna), await connect(ben)];
    await annas.join(null);
    await Bun.sleep(MOMENT);
    // They hear back about each one that counts
    const lines = ['one', 'two', 'three', 'four', 'five', 'six', 'seven'];
    await sql.begin(async (slow) => {
      // The database takes its time to say who they are
      await slow`LOCK TABLE sessions IN ACCESS EXCLUSIVE MODE`;
      await bens.join(null);
      for (const text of lines) bens.does({ type: 'chat', text, to: 'nobody' });
      bens.does({ type: 'typing', on: true });
      await Bun.sleep(MOMENT);
      expect([bens.get('whisper-gone'), annas.get('typing')]).toEqual([[], []]);
    });
    await until(() => bens.get('whisper-gone').length > 0);
    // From then on they all do
    bens.does({ type: 'typing', on: true });
    bens.does({ type: 'chat', text: 'eight', to: 'nobody' });
    await until(() => annas.get('typing').length > 0);
    await Bun.sleep(MOMENT);
    expect(bens.get('whisper-gone')).toHaveLength(6);
    for (const { close } of [annas, bens]) close();
  });

  test('nobody sends so much that the server only has time for them, and no player gets near that', async () => {
    const one = await connect(null, 'busy');
    await one.join(null);
    // All of what a game sends in half a minute, when its line was stuck
    for (let i = 0; i < 600; i++) one.does({ type: 'ping' });
    await until(() => one.get('pong').length === 600);
    for (let i = 0; i < 5000; i++) one.does({ type: 'ping' });
    await Bun.sleep(MOMENT * 5);
    // Those that are earned back meanwhile count as well
    expect(one.get('pong').length).toBeLessThan(2500);

    const other = await connect(null, 'busy');
    await other.join(null);
    for (let i = 0; i < 300; i++) other.does({ type: 'chat', text: 'n i g g a' });
    other.does({ type: 'ping' });
    await until(() => other.get('pong').length === 1);
    // Each one that was looked through is answered
    expect(other.get('announcement').length).toBeGreaterThanOrEqual(40);
    expect(other.get('announcement').length).toBeLessThan(60);
    // They are still there, and heard again after a moment
    await Bun.sleep(1000);
    other.does({ type: 'chat', text: 'sorry' });
    await until(() => other.get('chat').length === 1);
    expect([one.seen.closed, other.seen.closed]).toEqual([null, null]);
    for (const { close } of [one, other]) close();
  });

  test('whoever signs out is a guest from then on, also on the connection that they had', async () => {
    const [anna, ben] = [await person('anna'), await person('ben')];
    const phone = await elsewhere(ben);
    const code = await makeCamp(ben);
    const [annas, bens, benInTheMenu] = [await connect(anna), await connect(ben), await connect(phone)];
    benInTheMenu.does({ type: 'menu', name: 'ben', look: randomLook(), browser: null });
    await annas.join(code);
    const was = await bens.join(code);
    await Bun.sleep(MOMENT);
    expect((await ask(anna, 'POST', 'friends', { player: was })).body).toEqual({ result: 'asked' });
    await ask(ben, 'POST', 'friends', { player: annas.get('welcome')[0]?.you });
    const [friend] = ((await ask(anna, 'GET', 'friends')).body as { friends: { id: string }[] }).friends;
    await Bun.sleep(MOMENT);

    expect((await ask(ben, 'POST', 'sign-out')).status).toBe(200);
    const heard = bens.get('friend-chat').length;
    annas.does({ type: 'friend-chat', to: friend?.id ?? '', text: 'only for ben' });
    annas.does({ type: 'chat', text: 'psst', to: was });
    await until(() => bens.seen.closed === CLOSE_AGAIN);
    await until(() => benInTheMenu.get('friend-chat').length === 1);
    expect([bens.get('friend-chat').length, bens.get('chat')]).toEqual([heard, []]);
    // The other device is still them
    expect([benInTheMenu.seen.closed, (await ask(phone, 'GET', 'friends')).status]).toEqual([null, 200]);

    // Coming back, as the game does by itself, it's a guest: nobody's friend, and without a say in what was their camp
    const back = await connect(ben);
    const you = await back.join(code);
    await Bun.sleep(MOMENT);
    expect(back.get('welcome')[0]?.players.find(({ id }) => id === you)).toMatchObject({ isOwner: false });
    expect((await ask(anna, 'POST', 'friends', { player: you })).body).toEqual({ result: 'guest' });
    annas.does({ type: 'friend-chat', to: friend?.id ?? '', text: 'and this' });
    await until(() => benInTheMenu.get('friend-chat').length === 2);
    expect(back.get('friend-chat')).toEqual([]);
    for (const { close } of [annas, benInTheMenu, back]) close();
  });

  test('a session that has run out, or ended somewhere else, ends for whoever is connected with it', async () => {
    const [anna, ben] = [await person('anna'), await person('ben')];
    const phone = await elsewhere(ben);
    const [annas, bens, benInTheMenu] = [await connect(anna), await connect(ben), await connect(phone)];
    for (const one of [annas, bens]) await one.join(null);
    benInTheMenu.does({ type: 'menu', name: 'ben', look: randomLook(), browser: null });
    const hash = new Bun.CryptoHasher('sha256').update(ben.session).digest('hex');
    await sql`UPDATE sessions SET expires_at = now() WHERE token_hash = ${hash}`;
    await until(() => bens.seen.closed === CLOSE_AGAIN);
    await Bun.sleep(2 * MOMENT);
    expect([annas.seen.closed, benInTheMenu.seen.closed]).toEqual([null, null]);

    // The game comes back with what it began with, at a camp and in the menu, and can stay, as a guest
    const [back, inTheMenu] = [await connect(ben), await connect(ben)];
    await back.join(null);
    inTheMenu.does({ type: 'menu', name: 'ben', look: randomLook(), browser: null });
    await Bun.sleep(5 * MOMENT);
    expect([back.seen.closed, inTheMenu.seen.closed]).toEqual([null, null]);
    for (const { close } of [annas, benInTheMenu, back, inTheMenu]) close();
  });

  test('whoever comes with a session that is over is not sent away before they join, and is a guest', async () => {
    const anna = await person('anna');
    await sql`DELETE FROM sessions WHERE account_id = ${anna.id}`;
    const annas = await connect(anna);
    await Bun.sleep(3 * MOMENT);
    expect(annas.seen.closed).toBeNull();
    const player = await annas.join(null);
    await Bun.sleep(3 * MOMENT);
    expect(annas.seen.closed).toBeNull();
    const ben = await person('ben');
    const bens = await connect(ben);
    await bens.join(null);
    await Bun.sleep(MOMENT);
    expect((await ask(ben, 'POST', 'friends', { player })).body).toEqual({ result: 'guest' });
    for (const { close } of [annas, bens]) close();
  });

  test('whoever deletes their account has nothing to say anymore, and neither have those they picked', async () => {
    const [anna, ben, cleo] = [await person('anna'), await person('ben'), await person('cleo')];
    const code = await makeCamp(anna);
    const annas = await connect(anna);
    await annas.join(code);
    const [bens, cleos] = [await connect(ben), await connect(cleo)];
    for (const player of [await bens.join(code), await cleos.join(code)]) {
      const picked = await ask(anna, 'POST', `camps/${code}/camp-moderators`, { player });
      expect(picked.body).toEqual({ result: 'done' });
    }
    const benIs = annas.get('camp-moderator')[0]?.id;

    // A helper, whose game comes back as a guest's
    expect((await ask(ben, 'DELETE', 'account')).status).toBe(200);
    await until(() => bens.seen.closed === CLOSE_AGAIN);
    await until(() => annas.get('left').some(({ id }) => id === benIs));
    const back = await connect(ben);
    await back.join(code);
    expect(back.get('welcome')[0]?.players.map((one) => one.isCampModerator)).toEqual([false, true, false]);
    const { campModerators } = (await ask(anna, 'GET', 'camps/mine/camp-moderators')).body as {
      campModerators: { name: string }[];
    };
    expect(campModerators.map(({ name }) => name)).toEqual(['cleo']);

    // The owner. Those who are there can stay, but nobody looks after it.
    expect((await ask(cleo, 'GET', `camps/${code}/history`)).status).toBe(200);
    expect((await ask(anna, 'DELETE', 'account')).status).toBe(200);
    await until(() => annas.seen.closed === CLOSE_AGAIN);
    await until(() => cleos.get('camp-moderator').some(({ on }) => !on));
    expect((await ask(cleo, 'GET', `camps/${code}/history`)).status).toBe(404);
    cleos.does({ type: 'weather', change: 'snow' });
    await Bun.sleep(MOMENT);
    expect(cleos.get('weather')).toEqual([]);
    expect(cleos.seen.closed).toBeNull();
    for (const { close } of [back, cleos]) close();
  });

  test('an owner who picks many islands at once gets the last one, without making all of them', async () => {
    const [anna, ben] = [await person('anna'), await person('ben')];
    const code = await makeCamp(anna);
    const annas = await connect(anna);
    await annas.join(code);
    const bens = await connect(ben);
    await bens.join(code);
    const about = annas.get('welcome')[0]?.about;
    if (!about) throw new Error('There is no camp');
    const seedsBenSaw = () => bens.get('about').map(({ about: { seed } }) => seed);

    for (let seed = 100; seed <= 107; seed++) annas.does({ type: 'details', details: { ...about, seed } });
    await until(() => seedsBenSaw().at(-1) === 107);
    for (let seed = 200; seed <= 220; seed++)
      expect((await ask(anna, 'PUT', 'camps/mine', { details: { ...about, seed }, changes: [] })).body).toMatchObject({
        camp: { seed },
      });
    await until(() => seedsBenSaw().at(-1) === 220);
    expect(seedsBenSaw().length).toBeLessThanOrEqual(6);

    // Nobody else takes them anywhere
    bens.does({ type: 'details', details: { ...about, seed: 5 } });
    await Bun.sleep(MOMENT);
    expect(seedsBenSaw().at(-1)).toBe(220);
    for (const { close } of [annas, bens]) close();
  }, 15_000);

  test('the link of a camp leads to the program that its player has open, and else to the game in the browser', async () => {
    const [anna, ben] = [await person('anna'), await person('ben')];
    const code = await makeCamp(anna);
    const open = async (who: Someone | null, path: string) => {
      const response = await fetch(new URL(path, address), { headers: headersOf(who), redirect: 'manual' });
      return { to: response.headers.get('Location'), page: await response.text() };
    };
    const bens = await connect(ben);
    const [name, look] = [ben.name, randomLook()];
    // A browser is the place already
    bens.does({ type: 'menu', name, look, browser: null });
    await Bun.sleep(MOMENT);
    expect((await open(ben, `/join?camp=${code}`)).to).toBe(`/?camp=${code}`);
    bens.does({ type: 'menu', name, look, browser: null, program: true });
    await Bun.sleep(MOMENT);

    const { to, page } = await open(ben, `/join?camp=${code.toLowerCase()}`);
    expect(to).toBeNull();
    expect(page).toContain('Cozy corner');
    expect(page).toContain(`href="/?camp=${code}"`);
    await until(() => bens.get('go').length === 1);
    expect(bens.get('go')[0]?.camp).toEqual({ code, name: 'Cozy corner' });

    // Nobody else's program goes anywhere, and nobody goes to a camp that isn't there
    expect((await open(anna, `/join?camp=${code}`)).to).toBe(`/?camp=${code}`);
    expect((await open(null, `/join?camp=${code}`)).to).toBe(`/?camp=${code}`);
    expect((await open(null, '/join')).to).toBe('/?camp=everyone');
    expect((await open(ben, '/join?camp=BBBBBB')).to).toBe('/?camp=BBBBBB');
    expect((await open(ben, '/join?camp=//evil.test')).to).toBe('/?camp=%2F%2Fevil.test');
    expect(bens.get('go').length).toBe(1);
    bens.close();
    await Bun.sleep(MOMENT);

    // The same from one camp to another, and to everyone's
    const there = await connect(ben);
    there.does({ type: 'join', name, look, camp: code, browser: null, program: true });
    await until(() => there.get('welcome').length > 0);
    await Bun.sleep(MOMENT);
    expect((await open(ben, '/join')).to).toBeNull();
    await until(() => there.get('go').length === 1);
    expect(there.get('go')[0]?.camp.code).toBeNull();
    there.close();
    await Bun.sleep(MOMENT);
    expect((await open(ben, '/join')).to).toBe('/?camp=everyone');
  });

  test('a guest who comes back before the lost connection is closed is there only once', async () => {
    const [browser, other] = ['a', 'b'].map((digit) => digit.repeat(32)) as [string, string];
    const come = async (from: string, was?: string) => {
      const line = await connect(null);
      line.does({ type: 'join', name: 'Guest', look: randomLook(), camp: null, browser: from, ...(was && { was }) });
      await until(() => line.get('welcome').length > 0);
      const { you, players } = line.get('welcome')[0]!;
      return { ...line, you, there: players.map(({ id }) => id) };
    };
    const lost = await come(browser);
    const back = await come(browser, lost.you);
    expect(back.there).toEqual([back.you]);
    await until(() => lost.seen.closed === CLOSE_ELSEWHERE);
    // Everyone knows the ids of the others
    const stranger = await come(other, back.you);
    expect(stranger.there).toEqual([back.you, stranger.you]);
    await Bun.sleep(MOMENT);
    expect(back.seen.closed).toBeNull();
    for (const { close } of [back, stranger]) close();
  });

  test('a whisper to someone who has left or whom nobody sees reaches nobody, and says so', async () => {
    const [anna, ben, dev] = [await connect(null), await connect(null), await connect(await person('dev'))];
    const [me, was] = [await anna.join(null), await ben.join(null)];
    anna.does({ type: 'chat', text: 'Psst', to: was });
    await until(() => ben.get('chat').length > 0);
    ben.close();
    await until(() => anna.get('left').some(({ id }) => id === was));
    const back = await connect(null);
    await back.join(null);
    anna.does({ type: 'chat', text: 'Still there?', to: was });
    // The same for both, or it would tell that someone is there
    const hidden = await dev.join(null, true);
    anna.does({ type: 'chat', text: 'Anyone there?', to: hidden });
    await until(() => anna.get('whisper-gone').length > 1);
    expect(anna.get('whisper-gone')).toEqual([was, hidden].map((to) => ({ type: 'whisper-gone', to })));
    // Older games send the next line to everyone after this one
    expect(anna.get('whisper-closed')).toEqual([]);
    expect(anna.get('chat')).toMatchObject([{ id: me, text: 'Psst', to: was }]);
    expect([back.get('chat'), dev.get('chat')]).toEqual([[], []]);
    for (const { close } of [anna, back, dev]) close();
  });

  test('nobody notices someone unseen who comes, flies and leaves, also not their friends or whoever muted them', async () => {
    const [dev, anna] = [await person('dev'), await person('anna')];
    const [annas, before] = [await connect(anna), await connect(dev)];
    const me = await annas.join(null);
    const player = await before.join(null);
    await Bun.sleep(MOMENT);
    await ask(anna, 'POST', 'friends', { player });
    expect((await ask(dev, 'POST', 'friends', { player: me })).body).toEqual({ result: 'friends' });
    expect((await ask(anna, 'PUT', 'mutes', { who: player, muted: true })).body).toEqual({ result: 'done' });
    before.close();
    await until(() => annas.get('left').length > 0);
    await Bun.sleep(MOMENT);

    const heard = () => annas.get('friends').length + annas.get('party').length + annas.get('joined').length;
    const count = heard();
    const unseen = await connect(dev);
    await unseen.join(null, true);
    unseen.does({ type: 'ghost', flying: true });
    await Bun.sleep(MOMENT);
    expect((await ask(anna, 'GET', 'friends')).body).toMatchObject({ muted: [], friends: [{ isOnline: false }] });
    unseen.close();
    await Bun.sleep(MOMENT);
    expect(heard()).toBe(count);
    expect(annas.get('left').length).toBe(1);
    annas.close();
  });

  test('whoever vanishes, listens or shows themselves gets one pass for that, which says what it is', async () => {
    const [dev, mod, anna] = [await person('dev'), await person('mod', true), await person('anna')];
    const [mods, annas] = [await connect(mod), await connect(anna)];
    await mods.join(null);
    const player = await annas.join(null);
    await Bun.sleep(MOMENT);
    expect((await ask(mod, 'POST', 'reports', { player, reason: 'voice', note: '' })).status).toBe(200);
    const { reports } = (await ask(mod, 'GET', 'moderation')).body as { reports: { id: string }[] };
    const passes = async (does: () => unknown, due = 1) => {
      const { length } = mods.get('voice');
      await does();
      // Another one may come right after it
      await until(() => mods.get('voice').length >= length + due);
      await Bun.sleep(MOMENT);
      return mods
        .get('voice')
        .slice(length)
        .map((pass) => [pass.listensOnly, pass.unseen]);
    };
    const [seen, hidden, listening] = [
      [false, false],
      [true, false],
      [true, true],
    ];
    const ghost = (more: { hidden?: boolean; flying?: boolean }, due?: number) =>
      passes(() => mods.does({ type: 'ghost', ...more }), due);
    const listen = () => passes(() => mods.does({ type: 'look-into', report: reports[0]?.id ?? '' }));
    expect(await ghost({ hidden: true })).toEqual([hidden]);
    expect(await ghost({ flying: true }, 0)).toEqual([]);
    expect(await listen()).toEqual([listening]);
    expect(await ghost({ hidden: false })).toEqual([seen]);
    expect(await listen()).toEqual([listening]);
    // Nobody goes on being unseen who doesn't look after the game anymore
    expect(await passes(() => ask(dev, 'DELETE', `moderation/game-moderators/${mod.id}`))).toEqual([seen]);
    for (const { close } of [mods, annas]) close();
  });

  test('whoever lost the connection is back for the others, but nobody who was sent out', async () => {
    const [dev, anna, ben] = [await person('dev'), await person('anna'), await person('ben')];
    const annas = await connect(anna);
    await annas.join(null);
    const joins = { type: 'join' as const, name: 'ben', look: randomLook(), camp: null, browser: 'be'.repeat(16) };
    /** Whether the others hear that he is back. */
    const comes = async (was?: string) => {
      const bens = await connect(ben);
      const { length } = annas.get('joined');
      bens.does({ ...joins, was });
      await until(() => annas.get('joined').length > length);
      const { player, isBack } = annas.get('joined')[length] ?? {};
      return { bens, id: player?.id ?? '', isBack: isBack === true };
    };
    const first = await comes();
    first.bens.close();
    await until(() => annas.get('left').length === 1);
    const second = await comes(first.id);
    // Before the server has noticed that the other line is gone
    const third = await comes(second.id);
    expect([first.isBack, second.isBack, third.isBack]).toEqual([false, true, true]);
    await Bun.sleep(MOMENT);
    const kick = { player: third.id, measure: 'kick', reason: 'spam', note: '', hours: null };
    expect((await ask(dev, 'POST', 'moderation/measures', kick)).body).toEqual({ result: 'done' });
    await until(() => annas.get('left').some(({ id }) => id === third.id));
    const fourth = await comes(third.id);
    expect(fourth.isBack).toBe(false);
    for (const { close } of [annas, fourth.bens]) close();
  });

  test('whoever is sent out has the time to read why, and is gone for everyone at once', async () => {
    const [dev, anna, ben] = [await person('dev'), await person('anna'), await person('ben')];
    const [annas, bens] = [await connect(anna), await connect(ben)];
    await annas.join(null);
    const player = await bens.join(null);
    await Bun.sleep(MOMENT);
    const measure = { player, reason: 'spam', note: 'Too many of them' };
    const kick = { ...measure, measure: 'kick', hours: null };
    expect((await ask(dev, 'POST', 'moderation/measures', kick)).body).toEqual({ result: 'done' });
    await until(() => bens.get('measure').length > 0);
    await until(() => annas.get('left').some(({ id }) => id === player));
    bens.does({ type: 'chat', text: 'Still here' });
    bens.does({ type: 'ping' });
    annas.does({ type: 'chat', text: 'Is he gone?' });
    await until(() => annas.get('chat').length > 0);
    await Bun.sleep(MOMENT);
    expect(bens.seen.closed).toBeNull();
    expect(bens.get('measure')).toMatchObject([{ measure: 'kick', reason: 'spam', note: 'Too many of them' }]);
    expect(annas.get('chat').map(({ text }) => text)).toEqual(['Is he gone?']);
    expect([bens.get('chat'), bens.get('pong')]).toEqual([[], []]);
    await until(() => bens.seen.closed === CLOSE_KICKED);

    // The same for those in the menu, and at every new try. It's for this address too, so no other guest gets in after this.
    const waiting = await connect(ben);
    waiting.does({ type: 'menu', name: 'ben', look: randomLook(), browser: null });
    const back = await connect(ben);
    const ban = { ...measure, player: await back.join(null), measure: 'game', hours: 1 };
    await Bun.sleep(MOMENT);
    expect((await ask(dev, 'POST', 'moderation/measures', ban)).body).toEqual({ result: 'done' });
    const again = await connect(ben);
    again.does({ type: 'join', name: 'ben', look: randomLook(), camp: null, browser: null });
    for (const line of [back, waiting, again]) {
      await until(() => line.get('measure').length > 0);
      expect(line.seen.closed).toBeNull();
    }
    for (const line of [back, waiting, again]) await until(() => line.seen.closed === CLOSE_BANNED);
    expect(back.get('measure')).toMatchObject([{ measure: 'game', reason: 'spam', lifted: false }]);
    annas.close();
  });
});
