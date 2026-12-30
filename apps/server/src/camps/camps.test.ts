import { SQL } from 'bun';
import { afterAll, beforeAll, describe, expect, test } from 'bun:test';

import { randomLook, type CampDetails, type ClientEvent, type ServerEvent } from '@campfire/shared';

import { openDatabase } from '../database';
import type { Camp } from './camp';
import { CampStore } from './camp-store';
import { Camps } from './camps';
import { campRoutes } from './routes';

/** These need a database of their own, which they empty: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const details: CampDetails = {
  name: 'Cozy corner',
  isPublic: true,
  accountsOnly: false,
  voice: true,
  size: 2,
  tags: ['chill'],
  island: 'large',
  seed: 4_294_967_295,
};

function join(camp: Camp, id: string, account: string | null = null) {
  const inbox: ServerEvent[] = [];
  camp.join(
    id,
    { type: 'join', name: id, look: randomLook(), camp: null, browser: null },
    (event) => inbox.push(structuredClone(event)),
    account,
  );
  return { inbox, send: (event: Exclude<ClientEvent, { type: 'join' }>) => camp.handle(id, event) };
}

test('nobody changes the camp that belongs to nobody, unless there are no accounts', async () => {
  const owned = new Camps(null, true).everyones;
  const { inbox, send } = join(owned, 'anna', 'account');
  expect(inbox[0]).toMatchObject({ mayChange: false, about: { code: null }, players: [{ isOwner: false }] });
  send({ type: 'weather', change: 'snow' });
  send({ type: 'details', details });
  expect(inbox.length).toBe(1);

  const free = join(new Camps(null, false).everyones, 'anna');
  expect(free.inbox[0]).toMatchObject({ mayChange: true, players: [{ isOwner: false }] });
  free.send({ type: 'weather', change: 'snow' });
  expect(free.inbox.at(-1)).toMatchObject({ type: 'weather', campWeather: { picked: 'snow' } });
  // It keeps its name all the same
  free.send({ type: 'details', details });
  expect(free.inbox.length).toBe(2);
});

describe.skipIf(!url)('camps in the database', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  const store = new CampStore(database);
  const clock = { now: 0 };
  const open = () => new Camps(store, true, () => clock.now);
  const [anna, ben] = [Bun.randomUUIDv7(), Bun.randomUUIDv7()];
  /** Every camp is saved about once a second. */
  const goOn = async (camps: Camps) => {
    camps.goOn();
    await Bun.sleep(50);
  };

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
    for (const id of [anna, ben]) await sql`INSERT INTO accounts (id, discord_id) VALUES (${id}, ${id})`;
  });
  afterAll(async () => {
    await Promise.all([database.close(), sql.close()]);
  });

  test('everyone has one camp of their own, which only they change', async () => {
    const camps = open();
    const made = await camps.create(anna, details, [
      { type: 'weather', change: 'fog' },
      { type: 'rule', rule: 'timeCycle', value: false },
    ]);
    expect(made).toMatchObject({ ...details, players: 0 });
    expect(await camps.create(anna, details, [])).toBeNull();
    const code = made?.code ?? '';
    expect(await camps.ownedBy(anna)).toEqual(made);
    expect(await camps.ownedBy(ben)).toBeNull();

    const [camp, same] = await Promise.all([camps.find(code), camps.find(code)]);
    if (!camp) throw new Error('There is no camp');
    expect(same).toBe(camp);
    const guest = join(camp, 'guest');
    expect(guest.inbox[0]).toMatchObject({
      mayChange: false,
      about: { code, name: 'Cozy corner' },
      campWeather: { picked: 'fog' },
      campTime: { moves: false },
    });
    guest.send({ type: 'weather', change: 'rain' });
    guest.send({ type: 'details', details: { ...details, name: 'Mine now' } });
    expect(guest.inbox.length).toBe(1);

    const owner = join(camp, 'owner', anna);
    expect(owner.inbox[0]).toMatchObject({ mayChange: true, players: [{ isOwner: false }, { isOwner: true }] });
    owner.send({ type: 'weather', change: 'rain' });
    owner.send({ type: 'details', details: { ...details, name: 'Rainy corner', accountsOnly: true } });
    expect(guest.inbox.slice(-2)).toMatchObject([
      { type: 'weather' },
      { type: 'about', about: { name: 'Rainy corner' } },
    ]);
    let heard = 0;
    camps.onVoice = () => void heard++;
    const quiet = { ...details, name: 'Rainy corner', accountsOnly: true, voice: false };
    await camps.own(anna, quiet);
    expect(guest.inbox.at(-1)).toMatchObject({ type: 'about', about: { voice: false } });
    expect(heard).toBe(0);
    await camps.own(anna, { ...quiet, voice: true });
    await camps.own(anna, { ...quiet, voice: true });
    expect(heard).toBe(1);
    await camps.own(anna, quiet);
    // Two are all it has room for, but its owner always gets in
    expect([null, ben, anna].map((account) => camp.hasRoomFor(account))).toEqual([false, false, true]);

    await goOn(camps);
    const restarted = open();
    expect(await restarted.look(code)).toMatchObject({
      name: 'Rainy corner',
      accountsOnly: true,
      voice: false,
      players: 0,
    });
    expect((await restarted.find(code))?.sky.weather.picked).toBe('rain');
  });

  test('the list has public camps with someone in them, and empty ones close', async () => {
    const camps = open();
    const names = () => camps.list().map(({ name }) => name);
    const code = (await camps.ownedBy(anna))?.code ?? '';
    const camp = await camps.find(code);
    if (!camp) throw new Error('There is no camp');
    expect(names()).toEqual(["Everyone's camp"]);
    const { send } = join(camp, 'anna', anna);
    expect(names()).toEqual(["Everyone's camp", 'Rainy corner']);
    send({ type: 'details', details: { ...details, isPublic: false } });
    expect(names()).toEqual(["Everyone's camp"]);
    expect(await camps.find('BCDFGH')).toBeNull();

    camp.leave('anna');
    await goOn(camps);
    expect(await camps.find(code)).toBe(camp);
    clock.now += 61_000;
    await goOn(camps);
    expect(await camps.find(code)).not.toBe(camp);
  });

  test('camps are made and found on the website, but only from there', async () => {
    const camps = open();
    const visitors = {
      origin: ORIGIN,
      visitorOf: async () => null,
      accountOf: async (request: Request) => request.headers.get('Account'),
    };
    const server = Bun.serve({ port: 0, routes: campRoutes(camps, visitors) });
    const post = (body: unknown, headers: Record<string, string> = { Account: ben }) =>
      fetch(new URL('/api/camps', server.url), {
        method: 'POST',
        body: JSON.stringify(body),
        headers: { Origin: ORIGIN, ...headers },
      });
    const wanted = {
      details: { ...details, isPublic: false },
      changes: [{ type: 'season', change: 'fall' }, { type: 'reel' }],
    };
    expect((await post(wanted, { Account: ben, Origin: 'http://elsewhere.test' })).status).toBe(403);
    expect((await post(wanted, {})).status).toBe(401);
    expect((await post({ details: { ...details, size: 500 }, changes: [] })).status).toBe(400);
    const made = await post(wanted);
    expect(made.status).toBe(201);
    const { code } = (await made.json()) as { code: string };
    expect((await post(wanted)).status).toBe(409);
    expect((await camps.find(code))?.sky.season).toMatchObject({ season: 'fall', moves: false });

    const get = async (path: string, account = '') =>
      (await fetch(new URL(path, server.url), { headers: account ? { Account: account } : {} })).json();
    expect(await get(`/api/camps/${code.toLowerCase()}`)).toMatchObject({ code, name: 'Cozy corner' });
    expect(await get('/api/camps/nowhere')).toEqual({ error: 'no such camp' });
    expect(await get('/api/camps')).toMatchObject({ mine: null });
    expect(await get('/api/camps', ben)).toMatchObject({ mine: { code } });

    // Its owner changes it from anywhere, and those who are there see it
    const put = (body: unknown, headers: Record<string, string> = { Account: ben }) =>
      fetch(new URL('/api/camps/mine', server.url), {
        method: 'PUT',
        headers: { Origin: ORIGIN, ...headers },
        body: JSON.stringify(body),
      });
    const camp = await camps.find(code);
    if (!camp) throw new Error('It has just been there');
    const { inbox } = join(camp, 'someone');
    expect(await get('/api/camps/mine', ben)).toMatchObject({
      camp: { code, players: 1 },
      sky: { season: { moves: false } },
      hasTeam: true,
    });
    expect((await put({ changes: [] }, {})).status).toBe(401);
    expect((await put({ changes: [] }, { Account: ben, Origin: 'http://elsewhere.test' })).status).toBe(403);
    expect((await put({ details: { ...details, size: 500 }, changes: [] })).status).toBe(400);
    expect((await put({ details: { ...details, name: 'Cozier corner' }, changes: [] })).status).toBe(200);
    expect(inbox.at(-1)).toMatchObject({ type: 'about', about: { code, name: 'Cozier corner' } });
    expect((await put({ changes: [{ type: 'weather', change: 'snow' }] })).status).toBe(200);
    expect(inbox.at(-1)).toMatchObject({ type: 'camp', campWeather: { picked: 'snow' } });
    expect(camp.about.name).toBe('Cozier corner');
    // Its name is older there, and only what they changed counts
    expect((await put({ details: { ...details, voice: false, changed: ['voice'] }, changes: [] })).status).toBe(200);
    expect(camp.about).toMatchObject({ name: 'Cozier corner', voice: false });
    await server.stop(true);
  });

  test("what a developer decided about everyone's camp is still there after a restart", async () => {
    const camps = open();
    await goOn(camps);
    const { about } = camps.everyones;
    camps.everyones.restoreAbout({ ...about, name: 'The big fire', size: 50, voice: false, tags: ['chill'] });
    await goOn(camps);
    const restarted = open();
    await goOn(restarted);
    expect(restarted.everyones.about).toEqual({
      ...about,
      name: 'The big fire',
      size: 50,
      voice: false,
      tags: ['chill'],
    });
    expect(restarted.list()[0]?.name).toBe('The big fire');
    restarted.everyones.restoreAbout(about);
    await goOn(restarted);
  });

  test("everyone's camp goes on after a restart, and an owner's camp goes with their account", async () => {
    const before = open();
    await goOn(before);
    before.everyones.sky = { ...before.everyones.sky, seasonStart: 7 };
    await goOn(before);
    const after = open();
    await goOn(after);
    expect(after.everyones.sky.seasonStart).toBe(7);

    const code = (await after.ownedBy(ben))?.code ?? '';
    await sql`DELETE FROM accounts WHERE id = ${ben}`;
    expect(await open().find(code)).toBeNull();
  });
});
