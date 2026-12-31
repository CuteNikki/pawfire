import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'bun:test';

import { randomLook, type CampDetails, type FriendNews } from '@campfire/shared';

import { Camp } from '../camps/camp';
import { openDatabase } from '../database';
import { FriendStore } from './friend-store';
import { Friends } from './friends';
import type { Traces } from './passing-blocks';
import { friendRoutes } from './routes';

/** These need a database of their own, which they empty: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const details: CampDetails = {
  name: 'Cozy corner',
  isPublic: false,
  accountsOnly: false,
  voice: true,
  size: 4,
  tags: [],
  island: 'medium',
  seed: 3,
};

describe.skipIf(!url)('friends', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  const people = { anna: Bun.randomUUIDv7(), ben: Bun.randomUUIDv7(), cleo: Bun.randomUUIDv7() };
  type Who = keyof typeof people;
  const clock = { now: 0 };
  let friends: Friends;
  let everyones: Camp;
  let annas: Camp;

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
  });
  beforeEach(async () => {
    // And with them everything about them
    await sql`DELETE FROM accounts`;
    for (const [name, id] of Object.entries(people))
      await sql`
        INSERT INTO accounts (id, discord_id, save)
        VALUES (${id}, ${id}, ${JSON.stringify({ name, look: randomLook() })}::text::jsonb)`;
    clock.now = 0;
    friends = new Friends(new FriendStore(database), () => clock.now);
    everyones = new Camp(undefined, undefined, undefined, undefined, 'nobody');
    annas = new Camp(undefined, undefined, undefined, { ...details, code: 'BCDFGH' }, { account: people.anna });
  });
  afterAll(async () => {
    await Promise.all([database.close(), sql.close()]);
  });

  const tracesOf = (who: Who | 'guest', player: string, traces: Partial<Traces> = {}): Traces => ({
    player,
    account: who === 'guest' ? null : people[who],
    browser: null,
    address: null,
    ...traces,
  });
  /** Whether someone would be kept out. */
  const isUnwanted = (who: Who | 'guest', camp: Camp, traces: Partial<Traces> = {}) =>
    friends.isUnwanted({ ...tracesOf(who, crypto.randomUUID(), traces), name: who, look: randomLook() }, camp);

  /** Someone at a camp. Their id there is their name, unless they're there twice. */
  async function visit(
    who: Who | 'guest',
    camp: Camp,
    player: string = who,
    traces: Partial<Traces> = {},
    isHidden = () => false,
    isStaff = () => false,
  ) {
    const heard: (FriendNews | null)[] = [];
    const seen = { removed: false };
    await friends.enter({
      ...tracesOf(who, player, traces),
      isHidden,
      isStaff,
      look: randomLook(),
      name: who,
      camp,
      send: (event) => event.type === 'friends' && heard.push(event.news),
      remove: () => (seen.removed = true),
    });
    return { heard, seen, news: () => heard.splice(0).filter((news) => news !== null) };
  }
  const KINDS = ['friends', 'asking', 'asked', 'blocked'] as const;
  const names = async (who: Who) => {
    const answer = await friends.of(people[who]);
    return Object.fromEntries(KINDS.map((kind) => [kind, answer[kind].map(({ name }) => name)]));
  };
  const idOf = async (who: Who, kind: (typeof KINDS)[number]) => (await friends.of(people[who]))[kind][0]?.id ?? '';
  const befriend = async (one: Who, other: Who) => {
    expect(await friends.ask(people[one], other)).toBe('asked');
    expect(await friends.accept(people[other], await idOf(other, 'asking'))).toBe(true);
  };
  const none = { friends: [], asking: [], asked: [], blocked: [] };

  test('someone asks, and the other one says yes', async () => {
    const [anna, ben] = [await visit('anna', everyones), await visit('ben', everyones)];
    expect(await friends.ask(people.anna, 'ben')).toBe('asked');
    expect(ben.news()).toMatchObject([{ kind: 'asked', name: 'anna', look: {} }]);
    expect(await names('anna')).toEqual({ ...none, asked: ['ben'] });
    expect((await friends.of(people.ben)).asking).toMatchObject([{ name: 'anna', player: 'anna' }]);
    expect(await friends.ask(people.anna, 'ben')).toBe('already');
    // Nobody can say yes for someone else
    expect(await friends.accept(people.anna, await idOf('ben', 'asking'))).toBe(false);

    expect(await friends.accept(people.ben, await idOf('ben', 'asking'))).toBe(true);
    expect(anna.news()).toMatchObject([{ kind: 'accepted', name: 'ben', look: {} }]);
    expect(await names('anna')).toEqual({ ...none, friends: ['ben'] });
    expect(await names('ben')).toEqual({ ...none, friends: ['anna'] });

    await friends.drop(people.ben, await idOf('ben', 'friends'));
    expect(await names('anna')).toEqual(none);
    expect(anna.heard.at(-1)).toBeNull();
  });

  test('when someone was here is forgotten once it does not matter anymore', async () => {
    const anna = await visit('anna', everyones);
    await visit('ben', everyones);
    await befriend('anna', 'ben');
    await friends.leave('ben');
    clock.now += 5 * 60_000;
    friends.goOn();
    expect(friends.gone).toBe(1);
    clock.now += 1;
    friends.goOn();
    expect(friends.gone).toBe(0);
    anna.news();
    await visit('ben', annas, 'ben 2');
    expect(anna.news()).toMatchObject([{ kind: 'online', name: 'ben' }]);
  });

  test('both ask, so they are friends', async () => {
    const [anna] = [await visit('anna', everyones), await visit('ben', everyones)];
    await friends.ask(people.anna, 'ben');
    expect(await friends.ask(people.ben, 'anna')).toBe('friends');
    expect(anna.news()).toMatchObject([{ kind: 'accepted', name: 'ben', look: {} }]);
  });

  test('only someone else at the same camp with an account can be asked', async () => {
    await visit('anna', everyones);
    await visit('anna', everyones, 'anna 2');
    await visit('ben', annas);
    await visit('guest', everyones);
    expect(await friends.ask(people.anna, 'ben')).toBe('gone');
    expect(await friends.ask(people.anna, 'nobody')).toBe('gone');
    expect(await friends.ask(people.anna, 'guest')).toBe('guest');
    expect(await friends.ask(people.anna, 'anna')).toBe('already');
    expect(await friends.ask(people.cleo, 'anna')).toBe('gone');
  });

  test('someone unseen is as good as gone, for whoever met them before', async () => {
    let hidden = false;
    await visit('anna', everyones);
    const ben = await visit('ben', everyones, 'ben', {}, () => hidden);
    expect(await friends.setMuted(people.anna, 'ben', true)).toBe('done');
    hidden = true;
    expect(await friends.ask(people.anna, 'ben')).toBe('gone');
    expect(await friends.block(people.anna, 'ben')).toBe('gone');
    expect(await friends.setMuted(people.anna, 'ben', false)).toBe('gone');
    expect(friends.neighbor(people.anna, 'ben')).toBeNull();
    expect(ben.news()).toEqual([]);
    hidden = false;
    expect(await friends.ask(people.anna, 'ben')).toBe('asked');
  });

  test('a no stays between whoever says it and the server', async () => {
    const [anna, ben] = [await visit('anna', everyones), await visit('ben', everyones)];
    await friends.ask(people.anna, 'ben');
    anna.heard.length = 0;
    await friends.drop(people.ben, await idOf('ben', 'asking'));
    expect(anna.heard).toEqual([]);
    expect(await names('anna')).toEqual({ ...none, asked: ['ben'] });
    expect(await names('ben')).toEqual(none);

    // Taking it back and asking again doesn't get around it
    ben.news();
    await friends.drop(people.anna, await idOf('anna', 'asked'));
    expect(await names('anna')).toEqual(none);
    expect(await friends.ask(people.anna, 'ben')).toBe('asked');
    expect(ben.news()).toEqual([]);
    expect(await names('ben')).toEqual(none);

    // But they can change their mind
    expect(await friends.ask(people.ben, 'anna')).toBe('friends');
    expect(await names('anna')).toEqual({ ...none, friends: ['ben'] });
  });

  test('friends see where someone is, but not at a camp that is only for those with an invite', async () => {
    const anna = await visit('anna', everyones);
    await visit('ben', everyones);
    await befriend('anna', 'ben');
    const ben = async () => (await friends.of(people.anna)).friends[0];
    expect(await ben()).toMatchObject({ isOnline: true, player: 'ben', camp: { code: null }, invites: false });

    // The new camp lets them in before they leave the old one
    anna.news();
    const other = new Camp(undefined, undefined, undefined, { ...details, code: 'XXXXXX' }, { account: people.cleo });
    await visit('ben', other, 'ben 2');
    await friends.leave('ben');
    expect(await ben()).toMatchObject({ isOnline: true, player: null, camp: null });
    expect(anna.news()).toEqual([]);

    expect(await friends.invite(people.ben, await idOf('ben', 'friends'))).toBe(true);
    expect(anna.news()).toMatchObject([{ kind: 'invited', name: 'ben', look: {}, camp: 'Cozy corner' }]);
    expect(await ben()).toMatchObject({ camp: { code: 'XXXXXX', name: 'Cozy corner' }, invites: true });
    // The invite is over once they leave
    await visit('ben', everyones, 'ben 3');
    await friends.leave('ben 2');
    await visit('ben', other, 'ben 4');
    await friends.leave('ben 3');
    expect(await ben()).toMatchObject({ camp: null, invites: false });

    await friends.leave('ben 4');
    expect(await ben()).toMatchObject({ isOnline: false, camp: null, player: null });
    expect(await friends.invite(people.anna, await idOf('anna', 'friends'))).toBe(false);
  });

  test('friends hear when someone is back, but not every time they lose the connection', async () => {
    const anna = await visit('anna', everyones);
    await visit('ben', everyones);
    await befriend('anna', 'ben');
    anna.news();
    const back = async (after: number) => {
      await friends.leave('ben');
      clock.now += after;
      await visit('ben', annas);
      return anna.news();
    };
    expect(await back(1000)).toEqual([]);
    expect(await back(10 * 60_000)).toMatchObject([{ kind: 'online', name: 'ben', look: {} }]);
  });

  test('whoever is blocked has to go, and hears nothing about it', async () => {
    const [anna, ben] = [await visit('anna', annas), await visit('ben', annas)];
    await befriend('anna', 'ben');
    ben.news();
    expect(await isUnwanted('ben', annas)).toBe(false);
    expect(await friends.block(people.anna, 'ben')).toBe('blocked');
    expect(ben.seen.removed).toBe(true);
    expect(ben.news()).toEqual([]);
    expect(await isUnwanted('ben', annas)).toBe(true);
    expect(await isUnwanted('ben', everyones)).toBe(false);
    expect(await isUnwanted('cleo', annas)).toBe(false);
    expect(await isUnwanted('guest', annas)).toBe(false);
    expect(await names('anna')).toEqual({ ...none, blocked: ['ben'] });
    expect(await names('ben')).toEqual(none);

    // It looks as if they had asked
    anna.news();
    expect(await friends.ask(people.ben, 'anna')).toBe('asked');
    expect(await names('ben')).toEqual({ ...none, asked: ['anna'] });
    expect(anna.news()).toEqual([]);
    expect(await names('anna')).toEqual({ ...none, blocked: ['ben'] });
    expect(await friends.ask(people.anna, 'ben')).toBe('blocked');

    await friends.unblock(people.anna, await idOf('anna', 'blocked'));
    expect(await isUnwanted('ben', annas)).toBe(false);
    expect(await friends.ask(people.anna, 'ben')).toBe('friends');
  });

  test('someone who asks can be blocked', async () => {
    await visit('anna', annas);
    const ben = await visit('ben', annas);
    await friends.ask(people.ben, 'anna');
    expect(await friends.blockTie(people.cleo, await idOf('anna', 'asking'))).toBe('gone');
    expect(await friends.blockTie(people.anna, await idOf('anna', 'asking'))).toBe('blocked');
    expect(ben.seen.removed).toBe(true);
    expect(await names('anna')).toEqual({ ...none, blocked: ['ben'] });
  });

  test('nobody can block those who look after the game, and it counts again once they no longer do', async () => {
    let isStaff = false;
    friends.isStaff = (account) => Promise.resolve(isStaff && account === people.ben);
    await visit('anna', annas);
    const ben = await visit('ben', annas, 'ben', {}, undefined, () => isStaff);
    await befriend('anna', 'ben');
    isStaff = true;
    expect(await friends.block(people.anna, 'ben')).toBe('staff');
    expect(await friends.blockTie(people.anna, await idOf('anna', 'friends'))).toBe('staff');
    expect(ben.seen.removed).toBe(false);
    expect(await names('anna')).toEqual({ ...none, friends: ['ben'] });

    // From before they did
    isStaff = false;
    expect(await friends.block(people.anna, 'ben')).toBe('blocked');
    expect(Object.keys((await friends.of(people.anna)).unheard)).toEqual(['ben']);
    isStaff = true;
    expect((await friends.of(people.anna)).unheard).toEqual({});
    isStaff = false;
    expect(Object.keys((await friends.of(people.anna)).unheard)).toEqual(['ben']);
  });

  test('guests are blocked for a day, by their browser and their address', async () => {
    const home = { address: '203.0.113.5' };
    await visit('anna', annas, 'anna', home);
    const guest = await visit('guest', annas, 'guest', { browser: 'one', ...home });
    const sibling = await visit('guest', annas, 'sibling', { browser: 'two', ...home });
    expect(await friends.block(people.ben, 'guest')).toBe('gone');
    expect(await friends.block(people.anna, 'guest')).toBe('guest');
    expect([guest.seen.removed, sibling.seen.removed]).toEqual([true, false]);
    expect((await friends.of(people.anna)).blocked).toMatchObject([{ name: 'guest', isGuest: true }]);
    await friends.leave('guest');

    // From elsewhere, with a new browser, or with an account
    expect(await isUnwanted('guest', annas, { browser: 'one', address: '198.51.100.1' })).toBe(true);
    expect(await isUnwanted('guest', annas, { browser: 'new', ...home })).toBe(true);
    expect(await isUnwanted('guest', annas, home)).toBe(true);
    expect(await isUnwanted('ben', annas, { browser: 'one' })).toBe(true);
    // But nobody else
    expect(await isUnwanted('guest', annas, { browser: 'two', ...home })).toBe(false);
    expect(await isUnwanted('guest', annas, { browser: 'new', address: '198.51.100.1' })).toBe(false);
    expect(await isUnwanted('guest', annas)).toBe(false);
    expect(await isUnwanted('ben', annas, { browser: 'new', ...home })).toBe(false);
    expect(await isUnwanted('anna', annas, { browser: 'one', ...home })).toBe(false);

    clock.now += 25 * 60 * 60_000;
    expect(await isUnwanted('guest', annas, { browser: 'one' })).toBe(false);
    expect(await names('anna')).toEqual(none);
  });

  test('a blocked guest can be let in again', async () => {
    await visit('anna', annas);
    await visit('guest', annas, 'guest', { browser: 'one' });
    await friends.block(people.anna, 'guest');
    const id = await idOf('anna', 'blocked');
    await friends.unblock(people.ben, id);
    expect(await isUnwanted('guest', annas, { browser: 'one' })).toBe(true);
    await friends.unblock(people.anna, id);
    expect(await isUnwanted('guest', annas, { browser: 'one' })).toBe(false);
  });

  test('unblocking a guest counts more than someone else at the same address', async () => {
    const home = { address: '203.0.113.5' };
    await visit('anna', annas);
    await visit('guest', annas, 'guest', { browser: 'one', ...home });
    await friends.block(people.anna, 'guest');
    await friends.leave('guest');
    await visit('ben', annas, 'ben', { browser: 'bens', ...home });
    await friends.block(people.anna, 'ben');
    await friends.leave('ben');
    const guest = (await friends.of(people.anna)).blocked.find(({ isGuest }) => isGuest);
    await friends.unblock(people.anna, guest?.id ?? '');
    expect(await isUnwanted('guest', annas, { browser: 'one', ...home })).toBe(false);
    expect(await isUnwanted('ben', annas, { browser: 'bens', ...home })).toBe(true);
    expect(await isUnwanted('guest', annas, { browser: 'one', ...home })).toBe(false);
    expect(await isUnwanted('guest', annas, { browser: 'bens', ...home })).toBe(true);
  });

  test('someone with a blocked account can not come back as a guest', async () => {
    await visit('anna', annas);
    await visit('ben', annas, 'ben', { browser: 'bens' });
    await friends.block(people.anna, 'ben');
    expect(await isUnwanted('guest', annas, { browser: 'bens' })).toBe(true);
    // Only the account is on the list
    expect((await friends.of(people.anna)).blocked).toMatchObject([{ name: 'ben', isGuest: false }]);

    // Nor much later, after they've tried with the account
    clock.now += 25 * 60 * 60_000;
    expect(await isUnwanted('guest', annas, { browser: 'bens' })).toBe(false);
    expect(await isUnwanted('ben', annas, { browser: 'bens' })).toBe(true);
    expect(await isUnwanted('guest', annas, { browser: 'bens' })).toBe(true);

    await friends.unblock(people.anna, await idOf('anna', 'blocked'));
    expect(await isUnwanted('guest', annas, { browser: 'bens' })).toBe(false);
  });

  test("whoever is blocked isn't heard when they come back to everyone's camp", async () => {
    const anna = await visit('anna', everyones);
    await visit('ben', everyones, 'ben', { browser: 'bens' });
    await visit('guest', everyones, 'guest', { browser: 'one' });
    await visit('guest', everyones, 'other', { browser: 'two' });
    await friends.block(people.anna, 'ben');
    await friends.block(people.anna, 'guest');
    const unheard = async () => Object.keys((await friends.of(people.anna)).unheard);
    expect(await unheard()).toEqual(['ben', 'guest']);
    await friends.leave('ben');
    await friends.leave('guest');
    expect(await unheard()).toEqual([]);

    anna.heard.length = 0;
    await visit('ben', everyones, 'ben 2', { browser: 'elsewhere' });
    await visit('guest', everyones, 'ben 3', { browser: 'bens' });
    await visit('guest', everyones, 'guest 2', { browser: 'one' });
    expect(anna.heard).toEqual([null, null, null]);
    expect(await unheard()).toEqual(['ben 2', 'ben 3', 'guest 2']);
    // Whichever way they came, it's known what to take back
    const { blocked, unheard: blocks } = await friends.of(people.anna);
    const [bens, guests] = blocked.map(({ id }) => id);
    expect(blocks).toEqual({ 'ben 2': bens ?? '', 'ben 3': bens ?? '', 'guest 2': guests ?? '' });

    // Nor do they get to ask with an account
    await visit('cleo', everyones, 'cleo', { browser: 'one' });
    expect(await friends.ask(people.cleo, 'anna')).toBe('asked');
    expect((await friends.of(people.anna)).asking).toEqual([]);
    expect(anna.news()).toEqual([]);
  });

  test("whoever is blocked can't touch those who blocked them, nor the other way around", async () => {
    const apart = (one: string, other: string) => {
      const either = friends.areApart(one, other);
      expect(friends.areApart(other, one)).toBe(either);
      return either;
    };
    await visit('anna', everyones);
    await visit('ben', everyones);
    await visit('cleo', everyones);
    await visit('guest', everyones, 'guest', { browser: 'g' });
    expect(['ben', 'cleo', 'guest', 'nobody'].map((other) => apart('anna', other))).toEqual([
      false,
      false,
      false,
      false,
    ]);
    await friends.block(people.anna, 'ben');
    await friends.block(people.anna, 'guest');
    expect(['ben', 'cleo', 'guest'].map((other) => apart('anna', other))).toEqual([true, false, true]);
    expect(apart('ben', 'cleo')).toBe(false);
    // Only the database knows after a restart
    friends = new Friends(new FriendStore(database), () => clock.now);
    await visit('ben', everyones);
    await visit('anna', everyones);
    expect(apart('anna', 'ben')).toBe(true);
    await friends.unblock(people.anna, await idOf('anna', 'blocked'));
    expect(apart('anna', 'ben')).toBe(false);
  });

  test('whoever is muted stays that way, wherever they go', async () => {
    const mutedBy = async (who: Who) => (await friends.of(people[who])).muted;
    const { heard } = await visit('anna', everyones);
    await visit('ben', everyones);
    await visit('guest', everyones);
    expect(await friends.setMuted(people.anna, 'ben', true)).toBe('done');
    expect(await friends.setMuted(people.anna, 'ben', true)).toBe('done');
    expect(await friends.setMuted(people.anna, 'guest', true)).toBe('guest');
    expect(await friends.setMuted(people.anna, 'anna', true)).toBe('gone');
    expect(await friends.setMuted(people.anna, 'nobody', true)).toBe('gone');
    expect(await mutedBy('anna')).toEqual(['ben']);
    expect(await mutedBy('ben')).toEqual([]);

    await friends.leave('ben');
    expect(await mutedBy('anna')).toEqual([]);
    heard.length = 0;
    await visit('ben', everyones, 'ben again');
    expect(heard).toEqual([null]);
    expect(await mutedBy('anna')).toEqual(['ben again']);

    // Also after the server was restarted, and in a party
    friends = new Friends(new FriendStore(database), () => clock.now);
    await visit('ben', annas);
    await visit('anna', everyones);
    expect(await mutedBy('anna')).toEqual([]);
    friends.membersWith = () => [
      { id: 'me', account: people.anna },
      { id: 'member', account: people.ben },
    ];
    expect(await mutedBy('anna')).toEqual(['member']);
    expect(await friends.setMuted(people.anna, 'member', false)).toBe('done');
    expect(await mutedBy('anna')).toEqual([]);
  });

  test('only answers those who are signed in, and only the game itself', async () => {
    const visitors = {
      origin: ORIGIN,
      visitorOf: async () => null,
      accountOf: async (request: Request) => people[request.headers.get('Who') as Who] ?? null,
    };
    using server = Bun.serve({ port: 0, routes: friendRoutes(friends, visitors), fetch: () => new Response() });
    const ask = async (method: string, path: string, who = 'anna', body?: unknown, Origin = ORIGIN) => {
      const response = await fetch(new URL(path, server.url), {
        method,
        headers: { Origin, Who: who },
        ...(body !== undefined && { body: JSON.stringify(body) }),
      });
      return [response.status, await response.json()] as const;
    };
    await visit('anna', everyones);
    await visit('ben', everyones);
    expect(await ask('GET', '/api/friends')).toEqual([200, { ...none, unheard: {}, muted: [] }]);
    expect((await ask('GET', '/api/friends', 'nobody'))[0]).toBe(401);
    // Only what is meant, one by one
    expect((await ask('PUT', '/api/privacy', 'nobody', { seen: 'online' }))[0]).toBe(401);
    expect((await ask('PUT', '/api/privacy', 'anna', { seen: 'everything' }))[0]).toBe(400);
    expect((await ask('PUT', '/api/privacy', 'anna', { seen: 'online' }))[0]).toBe(200);
    expect(await ask('PUT', '/api/privacy', 'anna', { whispers: 'friends' })).toMatchObject([
      200,
      { privacy: { seen: 'online', whispers: 'friends', friendRequests: true } },
    ]);
    expect((await ask('POST', '/api/friends', 'anna', { player: 'ben' }, 'http://other.test'))[0]).toBe(403);
    expect((await ask('POST', '/api/friends', 'anna', { player: 5 }))[0]).toBe(400);
    expect(await ask('POST', '/api/friends', 'anna', { player: 'ben' })).toEqual([200, { result: 'asked' }]);
    const id = await idOf('ben', 'asking');
    expect((await ask('PUT', `/api/friends/${id}`, 'cleo'))[0]).toBe(404);
    expect((await ask('PUT', '/api/friends/nonsense', 'ben'))[0]).toBe(404);
    expect((await ask('PUT', `/api/friends/${id}`, 'ben'))[0]).toBe(200);
    expect((await ask('POST', `/api/friends/${id}/invite`))[0]).toBe(200);
    expect(await ask('POST', '/api/blocks', 'anna', { player: 'ben' })).toEqual([200, { result: 'blocked' }]);
    expect((await ask('DELETE', `/api/blocks/${await idOf('anna', 'blocked')}`, 'ben'))[0]).toBe(200);
    expect(await names('anna')).toEqual({ ...none, blocked: ['ben'] });
    expect((await ask('DELETE', `/api/blocks/${await idOf('anna', 'blocked')}`))[0]).toBe(200);
    expect(await names('anna')).toEqual(none);
  });

  describe('privacy', () => {
    /** Ben, as Anna sees him in her list. */
    const benSeen = async () => (await friends.of(people.anna)).friends[0];

    test('friends only see as much as someone wants', async () => {
      const anna = await visit('anna', everyones);
      await visit('ben', everyones);
      await befriend('anna', 'ben');
      await visit('ben', new Camp(undefined, undefined, undefined, undefined, 'nobody'), 'ben 2');
      await friends.leave('ben');
      expect(await benSeen()).toMatchObject({ isOnline: true, camp: { code: null }, player: null });

      anna.heard.length = 0;
      await friends.changePrivacy(people.ben, { seen: 'online' });
      expect(anna.heard).toEqual([null]);
      expect(await benSeen()).toMatchObject({ isOnline: true, camp: null });
      await friends.changePrivacy(people.ben, { seen: 'nothing' });
      expect(await benSeen()).toMatchObject({ isOnline: false, camp: null });
      expect(await friends.invite(people.anna, await idOf('anna', 'friends'))).toBe(false);
    });

    test('nobody hears about someone who is hidden, not even that something changed', async () => {
      const anna = await visit('anna', everyones);
      await visit('ben', everyones);
      await befriend('anna', 'ben');
      await friends.changePrivacy(people.ben, { seen: 'nothing' });
      anna.heard.length = 0;
      // Those at the same camp see them go
      await friends.leave('ben');
      expect(anna.heard).toEqual([null]);
      clock.now += 60 * 60_000;
      await visit('ben', annas, 'ben 2');
      await friends.leave('ben 2');
      expect(anna.heard).toEqual([null]);
      // It stays that way, and those at the same camp still see each other
      await visit('ben', everyones, 'ben 3');
      expect(await benSeen()).toMatchObject({ isOnline: true, player: 'ben 3' });
    });

    test('nobody hears about someone who looks after the game unseen, whatever they were to each other', async () => {
      const ghost = { hidden: false };
      const come = (player: string) =>
        visit(
          'ben',
          everyones,
          player,
          {},
          () => ghost.hidden,
          () => true,
        );
      const [anna, cleo] = [await visit('anna', everyones), await visit('cleo', annas)];
      await come('ben');
      await befriend('anna', 'ben');
      await visit('cleo', everyones, 'cleo here');
      await befriend('cleo', 'ben');
      await friends.leave('cleo here');
      expect(await friends.setMuted(people.anna, 'ben', true)).toBe('done');
      expect((await friends.of(people.anna)).muted).toEqual(['ben']);
      await friends.leave('ben');

      const heard = () => [anna, cleo].map((one) => one.heard.splice(0).length);
      heard();
      ghost.hidden = true;
      await come('ben 2');
      // Such as when they only fly
      await friends.vanish('ben 2');
      expect((await friends.of(people.anna)).muted).toEqual([]);
      await friends.leave('ben 2');
      expect(heard()).toEqual([0, 0]);

      await come('ben 3');
      ghost.hidden = false;
      await friends.vanish('ben 3');
      expect(heard().every((times) => times > 0)).toBe(true);
      expect((await friends.of(people.anna)).muted).toEqual(['ben 3']);
      ghost.hidden = true;
      await friends.vanish('ben 3');
      expect(heard()).toEqual([1, 1]);
      expect((await friends.of(people.anna)).muted).toEqual([]);
      // Whoever they write to knows, and hears that they leave
      const id = (await friends.of(people.ben)).friends.find(({ name }) => name === 'anna')?.id ?? '';
      expect(await friends.write('ben 3', id, 'psst')).toBe('anna');
      heard();
      await friends.leave('ben 3');
      expect(heard()).toEqual([1, 0]);
    });

    test('someone whom nobody sees asks nobody to be friends, nor to come there', async () => {
      const ghost = { hidden: false };
      const [anna, cleo] = [await visit('anna', everyones), await visit('cleo', everyones)];
      await visit('ben', everyones, 'ben', {}, () => ghost.hidden);
      await befriend('anna', 'ben');
      const id = await idOf('ben', 'friends');
      ghost.hidden = true;
      await friends.vanish('ben');
      for (const { heard } of [anna, cleo]) heard.length = 0;
      expect(await friends.ask(people.ben, 'cleo')).toBe('gone');
      expect(await friends.invite(people.ben, id)).toBe(false);
      expect([anna.heard, cleo.heard]).toEqual([[], []]);
      ghost.hidden = false;
      await friends.vanish('ben');
      expect(await friends.ask(people.ben, 'cleo')).toBe('asked');
      expect(await friends.invite(people.ben, id)).toBe(true);
    });

    test('someone who is hidden looks just like someone who does not play', async () => {
      const ghost = { hidden: false };
      await visit('anna', everyones);
      const come = (player: string) => visit('ben', everyones, player, {}, () => ghost.hidden);
      await come('ben');
      await befriend('anna', 'ben');
      expect(await benSeen()).toMatchObject({ takesCampInvites: true, takesPartyInvites: true, takesWhispers: true });
      await friends.leave('ben');
      const gone = await friends.of(people.anna);
      ghost.hidden = true;
      await come('ben 2');
      expect(await friends.of(people.anna)).toEqual(gone);
      await friends.leave('ben 2');
      // Nor do friends learn that someone plays who doesn't want them to see that
      ghost.hidden = false;
      await visit('ben', annas, 'ben 3');
      await friends.changePrivacy(people.ben, { seen: 'nothing' });
      expect(await friends.of(people.anna)).toEqual(gone);
    });

    test('whoever is invited sees where to, also by someone who is hidden', async () => {
      const [anna] = [await visit('anna', everyones), await visit('ben', everyones)];
      await befriend('anna', 'ben');
      await friends.changePrivacy(people.ben, { seen: 'nothing' });
      await visit('ben', annas, 'ben 2');
      await friends.leave('ben');
      expect((await benSeen())?.isOnline).toBe(false);
      anna.heard.length = 0;
      expect(await friends.invite(people.ben, await idOf('ben', 'friends'))).toBe(true);
      expect(anna.news()).toMatchObject([{ kind: 'invited' }]);
      expect(await benSeen()).toMatchObject({ isOnline: true, invites: true, camp: { code: 'BCDFGH' } });
    });

    test('someone who takes no requests only gets those they asked themselves', async () => {
      const [, ben] = [await visit('anna', everyones), await visit('ben', everyones)];
      await friends.changePrivacy(people.ben, { friendRequests: false });
      expect(await friends.ask(people.anna, 'ben')).toBe('closed');
      expect(ben.heard).toEqual([null]);
      expect(await names('anna')).toEqual(none);
      await friends.ask(people.ben, 'anna');
      expect(await friends.ask(people.anna, 'ben')).toBe('friends');
    });

    test('friends can write to each other from anywhere', async () => {
      const heard: Record<string, string[]> = { anna: [], ben: [] };
      const enter = (who: Who, camp: Camp | null) =>
        friends.enter({
          ...tracesOf(who, who),
          look: randomLook(),
          name: who,
          camp,
          remove: () => {},
          send: (event) => {
            if (event.type === 'friend-chat')
              heard[who]?.push(`${event.sent ? 'to' : 'from'} ${event.name}: ${event.text}`);
            if (event.type === 'friend-missed') heard[who]?.push(event.why);
          },
        });
      const read = (who: Who) => heard[who]?.splice(0);
      await enter('anna', everyones);
      await enter('ben', everyones);
      await befriend('anna', 'ben');
      const id = await idOf('anna', 'friends');
      await friends.leave('ben');
      expect(await friends.write('anna', id, 'hello')).toBeNull();
      expect(read('anna')).toEqual(['away']);

      await enter('ben', annas);
      expect(await friends.write('anna', id, 'hello')).toBe('ben');
      expect([read('anna'), read('ben')]).toEqual([['to ben: hello'], ['from anna: hello']]);

      // Also from the menu, and to there
      await enter('ben', null);
      expect(await friends.write('anna', id, 'in the menu?')).toBe('ben');
      expect(await friends.write('ben', id, 'yes')).toBe('anna');
      expect([read('anna'), read('ben')]).toEqual([
        ['to ben: in the menu?', 'from ben: yes'],
        ['from anna: in the menu?', 'to anna: yes'],
      ]);
      await enter('ben', annas);

      // Whoever is hidden can't be told apart from someone who doesn't play, until they write themselves
      await friends.changePrivacy(people.ben, { seen: 'nothing' });
      expect(await friends.write('anna', id, 'still there?')).toBeNull();
      expect([read('anna'), read('ben')]).toEqual([['away'], []]);
      expect(await friends.write('ben', id, 'yes')).toBe('anna');
      expect(await friends.write('anna', id, 'good')).toBe('ben');
      expect(read('ben')).toEqual(['to anna: yes', 'from anna: good']);

      await friends.changePrivacy(people.ben, { whispers: 'nobody' });
      read('anna');
      clock.now += 10_000;
      expect(await friends.write('anna', id, 'hello?')).toBeNull();
      expect(read('anna')).toEqual(['closed']);

      // Nobody else can use it, and not that much at once
      await visit('cleo', everyones);
      expect(await friends.write('cleo', id, 'hi')).toBeNull();
      for (let i = 0; i < 9; i++) {
        await friends.write('ben', id, 'spam');
        // Coming again with another name doesn't help
        await enter('ben', null);
      }
      expect(read('ben')?.length).toBeLessThan(6);
    });

    test('someone who takes no invites to camps gets none', async () => {
      const [, ben] = [await visit('anna', everyones), await visit('ben', everyones)];
      await befriend('anna', 'ben');
      await friends.changePrivacy(people.ben, { campInvites: false });
      expect(await benSeen()).toMatchObject({ takesCampInvites: false, takesPartyInvites: true });
      ben.heard.length = 0;
      expect(await friends.invite(people.anna, await idOf('anna', 'friends'))).toBe(false);
      expect(ben.heard).toEqual([]);
    });

    test('whispers only come from those someone wants them from', async () => {
      await visit('anna', everyones);
      await visit('ben', everyones);
      await visit('cleo', everyones);
      await visit('guest', everyones);
      const heard = () => ['anna', 'cleo', 'guest'].filter((from) => friends.hears('ben', from));
      expect(heard()).toEqual(['anna', 'cleo', 'guest']);
      await friends.changePrivacy(people.ben, { whispers: 'friends' });
      expect(heard()).toEqual([]);
      await befriend('anna', 'ben');
      expect(heard()).toEqual(['anna']);
      await friends.drop(people.anna, await idOf('anna', 'friends'));
      expect(heard()).toEqual([]);
      await friends.changePrivacy(people.ben, { whispers: 'nobody' });
      await befriend('anna', 'ben');
      expect(heard()).toEqual([]);
      // Known again after coming back
      await friends.changePrivacy(people.ben, { whispers: 'friends' });
      await friends.leave('ben');
      await visit('ben', everyones);
      expect(heard()).toEqual(['anna']);
    });
  });
});
