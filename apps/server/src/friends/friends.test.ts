import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'bun:test';

import { randomLook, type CampDetails, type FriendNews, type FriendsAnswer } from '@campfire/shared';

import { Camp } from '../camps/camp';
import { openDatabase } from '../database';
import { FriendStore } from './friend-store';
import { Friends } from './friends';
import { friendRoutes } from './routes';

/** These need a database of their own, which they empty: see the README. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const details: CampDetails = { name: 'Cozy corner', isPublic: false, accountsOnly: false, size: 4, tags: [] };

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
    await sql`DROP TABLE IF EXISTS sessions, camps, friends, blocks, accounts, migrations`;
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

  /** Someone at a camp. Their id there is their name, unless they're there twice. */
  async function visit(who: Who | 'guest', camp: Camp, player: string = who) {
    const heard: (FriendNews | null)[] = [];
    const seen = { removed: false };
    await friends.enter(player, {
      account: who === 'guest' ? null : people[who],
      name: who,
      camp,
      send: (event) => event.type === 'friends' && heard.push(event.news),
      remove: () => (seen.removed = true),
    });
    return { heard, seen, news: () => heard.splice(0).filter((news) => news !== null) };
  }
  const names = async (who: Who) => {
    const answer = await friends.of(people[who]);
    return Object.fromEntries(
      (Object.keys(answer) as (keyof FriendsAnswer)[]).map((kind) => [kind, answer[kind].map(({ name }) => name)]),
    );
  };
  const idOf = async (who: Who, kind: keyof FriendsAnswer) => (await friends.of(people[who]))[kind][0]?.id ?? '';
  const befriend = async (one: Who, other: Who) => {
    expect(await friends.ask(people[one], other)).toBe('asked');
    expect(await friends.accept(people[other], await idOf(other, 'asking'))).toBe(true);
  };
  const none = { friends: [], asking: [], asked: [], blocked: [] };

  test('someone asks, and the other one says yes', async () => {
    const [anna, ben] = [await visit('anna', everyones), await visit('ben', everyones)];
    expect(await friends.ask(people.anna, 'ben')).toBe('asked');
    expect(ben.news()).toEqual([{ kind: 'asked', name: 'anna' }]);
    expect(await names('anna')).toEqual({ ...none, asked: ['ben'] });
    expect((await friends.of(people.ben)).asking).toMatchObject([{ name: 'anna', player: 'anna' }]);
    expect(await friends.ask(people.anna, 'ben')).toBe('already');
    // Nobody can say yes for someone else
    expect(await friends.accept(people.anna, await idOf('ben', 'asking'))).toBe(false);

    expect(await friends.accept(people.ben, await idOf('ben', 'asking'))).toBe(true);
    expect(anna.news()).toEqual([{ kind: 'accepted', name: 'ben' }]);
    expect(await names('anna')).toEqual({ ...none, friends: ['ben'] });
    expect(await names('ben')).toEqual({ ...none, friends: ['anna'] });

    await friends.drop(people.ben, await idOf('ben', 'friends'));
    expect(await names('anna')).toEqual(none);
    expect(anna.heard.at(-1)).toBeNull();
  });

  test('both ask, so they are friends', async () => {
    const [anna] = [await visit('anna', everyones), await visit('ben', everyones)];
    await friends.ask(people.anna, 'ben');
    expect(await friends.ask(people.ben, 'anna')).toBe('friends');
    expect(anna.news()).toEqual([{ kind: 'accepted', name: 'ben' }]);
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
    expect(anna.news()).toEqual([{ kind: 'invited', name: 'ben', camp: 'Cozy corner' }]);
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
    expect(await back(10 * 60_000)).toEqual([{ kind: 'online', name: 'ben' }]);
  });

  test('whoever is blocked has to go, and hears nothing about it', async () => {
    const [anna, ben] = [await visit('anna', annas), await visit('ben', annas)];
    await befriend('anna', 'ben');
    ben.news();
    expect(await friends.isUnwanted(people.ben, annas)).toBe(false);
    expect(await friends.block(people.anna, 'ben')).toBe('blocked');
    expect(ben.seen.removed).toBe(true);
    expect(ben.news()).toEqual([]);
    expect(await friends.isUnwanted(people.ben, annas)).toBe(true);
    expect(await friends.isUnwanted(people.ben, everyones)).toBe(false);
    expect(await friends.isUnwanted(people.cleo, annas)).toBe(false);
    expect(await friends.isUnwanted(null, annas)).toBe(false);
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
    expect(await friends.isUnwanted(people.ben, annas)).toBe(false);
    expect(await friends.ask(people.anna, 'ben')).toBe('friends');
  });

  test('someone who asks can be blocked, and guests only have to leave', async () => {
    await visit('anna', annas);
    const ben = await visit('ben', annas);
    const guest = await visit('guest', annas);
    await friends.ask(people.ben, 'anna');
    expect(await friends.blockTie(people.cleo, await idOf('anna', 'asking'))).toBe(false);
    expect(await friends.blockTie(people.anna, await idOf('anna', 'asking'))).toBe(true);
    expect(ben.seen.removed).toBe(true);
    expect(await names('anna')).toEqual({ ...none, blocked: ['ben'] });
    expect(await friends.block(people.ben, 'guest')).toBe('guest');
    expect(guest.seen.removed).toBe(false);
    expect(await friends.block(people.anna, 'guest')).toBe('guest');
    expect(guest.seen.removed).toBe(true);
  });

  test('only answers those who are signed in, and only the game itself', async () => {
    const visitors = {
      origin: ORIGIN,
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
    expect(await ask('GET', '/api/friends')).toEqual([200, none]);
    expect((await ask('GET', '/api/friends', 'nobody'))[0]).toBe(401);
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
});
