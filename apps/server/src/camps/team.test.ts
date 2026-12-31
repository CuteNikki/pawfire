import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'bun:test';

import {
  CLOSE_KICKED,
  mayAct,
  MOST_CAMP_MODERATORS,
  randomLook,
  type CampDetails,
  type CampHistoryAnswer,
  type ClientEvent,
  type ServerEvent,
} from '@pawfire/shared';

import type { Visitor } from '../accounts/accounts';
import { dataOf } from '../accounts/data';
import { openDatabase } from '../database';
import { Doors } from '../moderation/kept-out';
import { Moderation } from '../moderation/moderation';
import { ModerationStore } from '../moderation/moderation-store';
import { moderationRoutes } from '../moderation/routes';
import { sendSlowly } from '../moderation/slowly';
import { CampHistory } from './camp-history';
import { CampStore } from './camp-store';
import { Camps } from './camps';
import { MOST_CODES, Team } from './team';

/** These need a database of their own, which they empty: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const details: CampDetails = {
  name: 'Cozy corner',
  isPublic: true,
  accountsOnly: false,
  voice: true,
  size: 12,
  tags: ['chill'],
  island: 'medium',
  seed: 3,
};

test('owners act on anyone, and those who help only on visitors', () => {
  const acts = (mine: Parameters<typeof mayAct>[0]) =>
    (['owner', 'camp-moderator', null] as const).map((theirs) => mayAct(mine, theirs));
  expect(acts('owner')).toEqual([false, true, true]);
  expect(acts('camp-moderator')).toEqual([false, false, true]);
  expect(acts(null)).toEqual([false, false, false]);
});

describe.skipIf(!url)('those who look after a camp', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  const people = {
    anna: Bun.randomUUIDv7(),
    ben: Bun.randomUUIDv7(),
    cleo: Bun.randomUUIDv7(),
    dan: Bun.randomUUIDv7(),
    staff: Bun.randomUUIDv7(),
  };
  type Who = keyof typeof people;
  let camps: Camps;
  let team: Team;
  let moderation: Moderation;
  let doors: Doors;
  let code: string;

  /** As when the server starts. */
  const start = () => {
    camps = new Camps(new CampStore(database), true);
    moderation = new Moderation(new ModerationStore(database), new Set());
    team = new Team(camps, new CampStore(database), new CampHistory(database), moderation);
    doors = new Doors(database, moderation, team);
  };
  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
  });
  beforeEach(async () => {
    // What the last test did may still be written down
    await Bun.sleep(100);
    await sql`DELETE FROM accounts`;
    for (const [name, id] of Object.entries(people))
      await sql`
        INSERT INTO accounts (id, discord_id, save)
        VALUES (${id}, ${`discord ${name}`}, ${JSON.stringify({ name, look: randomLook() })}::text::jsonb)`;
    start();
    code = (await camps.create(people.anna, details, []))?.code ?? '';
  });
  afterAll(async () => {
    await Promise.all([database.close(), sql.close()]);
  });

  const visitorOf = (who: Who): Visitor => ({
    id: people[who],
    discordId: `discord ${who}`,
    steamId: null,
    role: who === 'staff' ? 'moderator' : null,
  });
  const placeOf = async (who: Who) => {
    const place = await team.placeOf(people[who], who === 'anna' ? null : code);
    if (!place) throw new Error(`${who} looks after nothing`);
    return place;
  };
  /** Someone comes to Anna's camp, or to another one, by an id that is their name. */
  async function visit(who: Who | 'guest', at = code) {
    const camp = at ? await camps.find(at) : camps.everyones;
    if (!camp) throw new Error('There is no camp');
    const heard: ServerEvent[] = [];
    const seen: { closed: number | null; why: string } = { closed: null, why: '' };
    const send = (event: ServerEvent) => void heard.push(structuredClone(event));
    const visitor = who === 'guest' ? null : visitorOf(who);
    const look = randomLook();
    camp.join(who, { type: 'join', name: who, look, camp: null, browser: null }, send, visitor?.id ?? null);
    const close = (closed: number, why: string) => {
      Object.assign(seen, { closed, why });
      moderation.leave(who);
      camp.leave(who);
    };
    moderation.enter({ player: who, visitor, name: who, look, browser: `${who}s`, address: null, camp, send, close });
    return {
      camp,
      heard,
      seen,
      told: () => heard.filter(({ type }) => type === 'camp-moderator'),
      /** As the server gives everything on. */
      does: (event: ClientEvent) => {
        if (event.type === 'join' || event.type === 'menu') return;
        camp.handle(who, event);
        if (event.type === 'ghost' || event.type === 'go-to' || event.type === 'bring' || event.type === 'announce')
          moderation.handle(who, event);
      },
    };
  }
  const pick = async (by: Who, player: string) => team.pickCampModerator(people[by], await placeOf(by), player);
  const sendOut = async (by: Who, player: string, stays = false) =>
    doors.sendOut(people[by], await placeOf(by), player, stays);
  const read = async (before: string | null = null): Promise<CampHistoryAnswer> =>
    team.read(await placeOf('anna'), before);
  /** The game's routes, for asking as someone. */
  function serve() {
    const visitors = {
      origin: ORIGIN,
      visitorOf: async (request: Request) => {
        const who = request.headers.get('Who') as Who | null;
        return who && visitorOf(who);
      },
      accountOf: async (request: Request) => people[request.headers.get('Who') as Who] ?? null,
    };
    const server = Bun.serve({ port: 0, routes: moderationRoutes(moderation, doors, team, visitors) });
    const ask = async (who: Who | null, method: string, path: string, body?: unknown, origin = ORIGIN) => {
      const response = await fetch(new URL(`/api/${path}`, server.url), {
        method,
        headers: { Origin: origin, ...(who && { Who: who }) },
        ...(body !== undefined && { body: body instanceof ReadableStream ? body : JSON.stringify(body) }),
      });
      return { status: response.status, body: (await response.json()) as unknown };
    };
    return { ask, stop: () => server.stop(true) };
  }

  test('the owner picks those with an account who are there, and it counts right away', async () => {
    const anna = await visit('anna');
    const ben = await visit('ben');
    const elsewhere = await visit('cleo', '');
    await visit('guest');
    ben.does({ type: 'weather', change: 'snow' });
    ben.does({ type: 'details', details: { ...details, name: 'Mine now' } });
    expect(ben.camp.about.name).toBe('Cozy corner');
    expect(await team.placeOf(people.ben, code)).toBeNull();

    expect(await pick('anna', 'guest')).toBe('guest');
    expect(await pick('anna', 'cleo')).toBe('gone');
    expect(elsewhere.told()).toEqual([]);
    expect(await pick('anna', 'ben')).toBe('done');
    // Those who are there see a mark, and only who it is hears of which camp
    expect(ben.told()).toEqual([{ type: 'camp-moderator', id: 'ben', on: true, camp: 'Cozy corner' }]);
    expect(anna.told()).toEqual([{ type: 'camp-moderator', id: 'ben', on: true }]);
    ben.does({ type: 'weather', change: 'snow' });
    expect(anna.heard.at(-1)).toMatchObject({ type: 'weather', campWeather: { picked: 'snow' } });
    expect((await team.campModerators(await placeOf('ben'))).map(({ name }) => name)).toEqual(['ben']);

    // Those who come see it as well, also after a restart
    const dan = await visit('dan');
    const isHelping = (heard: ServerEvent[]) =>
      heard.flatMap((event) => (event.type === 'welcome' ? event.players : [])).map((one) => one.isCampModerator);
    expect(isHelping(dan.heard)).toEqual([false, true, false, false]);
    start();
    const back = await visit('ben');
    expect(back.heard[0]).toMatchObject({ mayChange: false, players: [{ isOwner: false, isCampModerator: true }] });

    const [first] = await team.campModerators(await placeOf('anna'));
    expect(await team.dropCampModerator(people.ben, await placeOf('ben'), first?.id ?? '')).toBe(false);
    expect(await team.dropCampModerator(people.anna, await placeOf('anna'), first?.id ?? '')).toBe(true);
    expect(back.told()).toEqual([{ type: 'camp-moderator', id: 'ben', on: false, camp: 'Cozy corner' }]);
    back.does({ type: 'details', details: { ...details, name: 'Mine now' } });
    expect(back.camp.about.name).toBe('Cozy corner');
    expect(await team.placeOf(people.ben, code)).toBeNull();
  });

  test('those who help change its name, tags and sky, and nothing else', async () => {
    await visit('anna');
    const ben = await visit('ben');
    await pick('anna', 'ben');
    ben.does({
      type: 'details',
      details: {
        name: 'Rainy corner',
        isPublic: false,
        accountsOnly: true,
        voice: false,
        size: 2,
        tags: [],
        island: 'large',
        seed: 99,
      },
    });
    expect(ben.camp.about).toEqual({ ...details, name: 'Rainy corner', tags: [], code });
    ben.does({ type: 'season', change: 'fall' });
    ben.does({ type: 'rule', rule: 'timeCycle', value: false });
    expect(ben.camp.sky).toMatchObject({ season: { season: 'fall' }, time: { moves: false } });
    expect(await pick('ben', 'anna')).toBe('gone');
    expect(await camps.ownedBy(people.ben)).toBeNull();
  });

  test('those who help send visitors out, but not each other, the owner or the staff', async () => {
    await visit('anna');
    await visit('ben');
    const cleo = await visit('cleo');
    const dan = await visit('dan');
    await visit('staff');
    await visit('guest');
    for (const who of ['ben', 'cleo']) expect(await pick('anna', who)).toBe('done');
    expect(await sendOut('ben', 'anna')).toBe('team');
    expect(await sendOut('ben', 'cleo', true)).toBe('team');
    expect(await sendOut('ben', 'staff', true)).toBe('staff');
    expect(await sendOut('ben', 'ben')).toBe('gone');
    expect(await sendOut('ben', 'guest')).toBe('done');
    expect(await sendOut('ben', 'dan', true)).toBe('done');
    expect(dan.seen.closed).not.toBeNull();
    const [kept] = await doors.list(await placeOf('cleo'));
    expect(kept).toMatchObject({ name: 'dan' });
    await doors.letIn(people.cleo, await placeOf('cleo'), kept?.id ?? '');
    expect(await doors.list(await placeOf('anna'))).toEqual([]);

    // Sent out for now they still help, and kept out they don't
    expect(await sendOut('anna', 'cleo')).toBe('done');
    expect(cleo.seen.closed).toBe(CLOSE_KICKED);
    expect(await team.placeOf(people.cleo, code)).toMatchObject({ rank: 'camp-moderator' });
    await visit('cleo');
    expect(await sendOut('anna', 'cleo', true)).toBe('done');
    expect(await team.placeOf(people.cleo, code)).toBeNull();
    // As when the owner blocks someone
    await team.forget(people.anna, people.ben);
    expect(await team.campModerators(await placeOf('anna'))).toEqual([]);

    expect((await read()).events.map(({ action, by, whom }) => `${by.name} ${action} ${whom?.name}`)).toEqual([
      'anna drop-camp-moderator ben',
      'anna drop-camp-moderator cleo',
      'anna keep-out cleo',
      'anna send-out cleo',
      'cleo let-in dan',
      'ben keep-out dan',
      'ben send-out guest',
      'anna pick-camp-moderator cleo',
      'anna pick-camp-moderator ben',
    ]);
  });

  test('only the owner gets a new code, of which the history tells without saying it', async () => {
    const anna = await visit('anna');
    await visit('ben');
    await pick('anna', 'ben');
    const before = await placeOf('anna');
    expect(await team.recode(people.ben, await placeOf('ben'), code)).toBeNull();
    const { ask, stop } = serve();
    expect((await ask('ben', 'POST', `camps/${code}/code`, { code })).status).toBe(403);
    expect((await ask('anna', 'POST', 'camps/mine/code', { code }, 'http://else.test')).status).toBe(403);
    expect(anna.camp.about.code).toBe(code);
    const told: string[] = [];
    team.onRecoded = ({ about }) => void told.push(about.code ?? '');
    const codes = new Set([code]);
    const get = async (seen: string) => {
      const { status, body } = await ask('anna', 'POST', 'camps/mine/code', { code: seen });
      return status === 200 ? (body as { code: string }).code : status;
    };
    // At the same time, and again from a page that still shows the old one
    const [first, second] = await Promise.all([get(code), get(code)]);
    expect([second, await get(code)]).toEqual([first, first]);
    let now = String(first);
    codes.add(now);
    for (let i = 1; i < MOST_CODES; i++) codes.add((now = String(await get(now))));
    expect([await get(now), codes.size]).toEqual([429, MOST_CODES + 1]);
    await stop();
    expect(told).toEqual([...codes].slice(1));

    // The camp is the same one, also after a restart, and none of its old codes leads anywhere
    expect((await placeOf('anna')).id).toBe(before.id);
    expect(await camps.find(now)).toBe(anna.camp);
    const events = (await read()).events.filter(({ action }) => action === 'new-code');
    expect(events.map(({ by, whom, edits }) => [by.name, whom, edits])).toEqual(
      Array.from({ length: MOST_CODES }, () => ['anna', null, []]),
    );
    const data = await dataOf(sql, people.anna);
    expect(data?.campHistory.find((one) => one['action'] === 'new-code')).toMatchObject({ about: null, by: 'anna' });
    expect(JSON.stringify([events, data?.campHistory])).not.toMatch(new RegExp([...codes].join('|')));
    start();
    for (const old of codes) expect((await camps.look(old))?.name).toBe(old === now ? 'Cozy corner' : undefined);
    code = now;
    expect((await visit('ben')).camp.rankOf(people.ben)).toBe('camp-moderator');
  });

  test('nobody has an old code forever', async () => {
    let now = 0;
    const store = new CampStore(database);
    const some = new Camps(store, true, () => now);
    const camp = await some.find(code);
    const guest = { type: 'join', name: 'Guest', look: randomLook(), camp: code, browser: 'g' } as const;
    if (!camp) throw new Error('There is no camp');
    camp.join('guest', guest, () => {});
    const next = await some.recode(camp);
    for (now = 0; now < 60 * 60_000; now += 60_000) some.goOn();
    expect(await some.findAgain(code, 'g')).toBe(camp);
    expect(await some.findAgain(code, 'x')).toBeNull();
    camp.leave('guest', true);
    some.left(camp, 'g', 'guest', 'lost');
    const left = now;
    // The camp has closed meanwhile, as nobody was there
    for (; now < left + 170_000; now += 10_000) {
      some.goOn();
      await Bun.sleep(5);
    }
    expect(some.all).toHaveLength(1);
    expect((await some.findAgain(code, 'g'))?.about.code).toBe(next ?? '');
    now = left + 190_000;
    some.goOn();
    expect(await some.findAgain(code, 'g')).toBeNull();
    expect(await some.recode(some.everyones)).toBeNull();
    // Another camp can have it someday, and then it's that one's
    await sql`DELETE FROM camps`;
    expect(await some.recode(camp)).toBeNull();
  });

  test('there are never more than so many, however fast they are picked', async () => {
    const { camp } = await visit('anna');
    const place = await placeOf('anna');
    const players = await Promise.all(
      Array.from({ length: MOST_CAMP_MODERATORS + 4 }, async (_, n) => {
        const id = Bun.randomUUIDv7();
        await sql`INSERT INTO accounts (id, discord_id) VALUES (${id}, ${id})`;
        const [player, visitor, look] = [`${n}`, { id, discordId: id, steamId: null, role: null }, randomLook()];
        const [send, close] = [() => {}, () => {}];
        moderation.enter({ player, visitor, name: player, look, browser: null, address: null, camp, send, close });
        return player;
      }),
    );
    const results = await Promise.all(players.map((player) => team.pickCampModerator(people.anna, place, player)));
    expect(results.toSorted().filter((result) => result === 'full').length).toBe(4);
    expect((await team.campModerators(place)).length).toBe(MOST_CAMP_MODERATORS);

    // Nor is someone picked twice
    await read();
    await sql`DELETE FROM camp_moderators`;
    await sql`DELETE FROM camp_history`;
    await visit('ben');
    const twice = await Promise.all([pick('anna', 'ben'), pick('anna', 'ben')]);
    expect(twice).toEqual(['done', 'done']);
    expect((await read()).events.map(({ action }) => action)).toEqual(['pick-camp-moderator']);
  });

  test('what is asked for twice at once is only done once', async () => {
    await visit('anna');
    await visit('ben');
    await visit('cleo');
    await visit('guest');
    await pick('anna', 'ben');
    const place = await placeOf('anna');
    const [moderator] = await team.campModerators(place);
    const drop = () => team.dropCampModerator(people.anna, place, moderator?.id ?? '');
    await Promise.all([drop(), drop()]);
    expect(await drop()).toBe(false);
    for (const player of ['cleo', 'guest'])
      await Promise.all([sendOut('anna', player, true), sendOut('anna', player, true)]);
    expect((await read()).events.map(({ action, whom }) => `${action} ${whom?.name}`)).toEqual([
      'keep-out guest',
      'keep-out cleo',
      'drop-camp-moderator ben',
      'pick-camp-moderator ben',
    ]);
  });

  test('whoever is sent out can tell who did it by the words they get', async () => {
    await visit('anna');
    await visit('ben');
    await pick('anna', 'ben');
    for (const by of ['anna', 'ben'] as const) {
      const cleo = await visit('cleo');
      expect(await sendOut(by, 'cleo')).toBe('done');
      expect(cleo.seen).toEqual({ closed: CLOSE_KICKED, why: 'The owner sent them out' });
    }
    // The program only knows it was a game moderator by exactly this
    const cleo = await visit('cleo');
    const kick = { measure: 'kick', hours: null, reason: 'spam', note: '' } as const;
    expect(await moderation.measure(visitorOf('staff'), kick, { player: 'cleo' })).toBe('done');
    expect(cleo.seen).toEqual({ closed: CLOSE_KICKED, why: 'They were sent out' });
  });

  test('nobody can find out about someone who is unseen', async () => {
    await visit('anna');
    await visit('ben');
    await pick('anna', 'ben');
    const staff = await visit('staff');
    const cleo = await visit('cleo');
    expect(await sendOut('ben', 'staff')).toBe('staff');
    staff.does({ type: 'ghost', hidden: true });
    moderation.leave('cleo');
    cleo.camp.leave('cleo');
    const report = { reason: 'spam', note: '' } as const;
    // Just like someone who left, who can still be reported for a while
    for (const player of ['staff', 'cleo', 'nobody']) {
      expect([await sendOut('anna', player), await sendOut('ben', player, true)]).toEqual(['gone', 'gone']);
      expect(await pick('anna', player)).toBe('gone');
      expect(await moderation.report(people.anna, player, report)).toBe(player === 'nobody' ? 'gone' : 'done');
    }
    expect(staff.seen.closed).toBeNull();
    expect(await team.placeOf(people.staff, code)).toBeNull();
  });

  test('there are only so many, and they can stop by themselves', async () => {
    await visit('anna');
    await visit('ben');
    for (let n = 0; n < MOST_CAMP_MODERATORS; n++) {
      const id = Bun.randomUUIDv7();
      await sql`INSERT INTO accounts (id, discord_id) VALUES (${id}, ${id})`;
      await sql`INSERT INTO camp_moderators (camp, account) SELECT id, ${id} FROM camps WHERE code = ${code}`;
    }
    expect(await pick('anna', 'ben')).toBe('full');
    await sql`DELETE FROM camp_moderators`;
    expect(await pick('anna', 'ben')).toBe('done');
    // The wheel only knows who it is at the camp
    expect(await team.dropCampModerator(people.anna, await placeOf('anna'), 'anna')).toBe(false);
    expect(await team.dropCampModerator(people.anna, await placeOf('anna'), 'ben')).toBe(true);
    expect(await pick('anna', 'ben')).toBe('done');
    // Wherever they are by then
    const ben = await visit('ben', '');
    await team.resign(people.ben, await placeOf('ben'));
    expect(ben.told()).toEqual([{ type: 'camp-moderator', id: null, on: false, camp: 'Cozy corner' }]);
    await team.resign(people.anna, await placeOf('anna'));
    expect((await placeOf('anna')).rank).toBe('owner');
  });

  test('looking after a camp never makes anyone look after the game, or another camp', async () => {
    const dans = (await camps.create(people.dan, { ...details, name: 'Quiet corner' }, []))?.code ?? '';
    const anna = await visit('anna');
    const ben = await visit('ben');
    await visit('cleo');
    await pick('anna', 'ben');
    const { ask, stop } = serve();
    const everything: ClientEvent[] = [
      { type: 'ghost', hidden: true, flying: true },
      { type: 'go-to', to: 'cleo' },
      { type: 'bring', who: 'cleo' },
      { type: 'announce', text: 'I am the staff' },
      // What a changed game could send, which the server doesn't know
      ...['role', 'game-moderator', 'camp-moderator'].map(
        (type) => ({ type, id: 'ben', role: 'moderator', on: true, name: 'ben' }) as unknown as { type: 'reel' },
      ),
    ];
    for (const [who, { does }] of [
      ['anna', anna],
      ['ben', ben],
    ] as const) {
      for (const event of everything) does(event);
      for (const player of ['anna', 'ben', 'cleo']) {
        expect((await ask(who, 'POST', 'moderation/game-moderators', { player, name: player })).status).toBe(404);
        // Whatever else is sent along to pick someone for the camp changes nothing about that
        const body = { player, name: player, role: 'moderator', scope: 'game' };
        await ask(who, 'POST', `camps/${code}/camp-moderators`, body);
      }
      for (const path of ['moderation', 'moderation/history']) expect((await ask(who, 'GET', path)).status).toBe(404);
      expect((await ask(who, 'POST', 'moderation/measures', { player: 'cleo' })).status).toBe(404);
      expect(await moderation.pickGameModerator(visitorOf(who), 'cleo', 'cleo')).toBe('forbidden');
    }
    const picked: unknown[] = await sql`SELECT 1 FROM accounts WHERE is_moderator`;
    expect(picked.length).toBe(0);
    const heard = [...anna.heard, ...ben.heard].map(({ type }) => type);
    for (const type of ['role', 'ghost', 'announcement', 'game-moderator', 'reports'])
      expect(heard).not.toContain(type);
    expect(ben.camp.isHidden('ben')).toBe(false);

    // Nor does it let them do anything at another camp
    expect(await team.placeOf(people.ben, dans)).toBeNull();
    for (const path of ['camp-moderators', 'kept-out', 'history'])
      expect((await ask('ben', 'GET', `camps/${dans}/${path}`)).status).toBe(404);
    await visit('cleo', dans);
    const there = await visit('ben', dans);
    expect((await ask('ben', 'POST', `camps/${dans}/kept-out`, { player: 'cleo', stays: true })).status).toBe(404);
    // Not even with their own camp's code, as whoever it is about isn't there
    const out = await ask('ben', 'POST', `camps/${code}/kept-out`, { player: 'cleo', stays: true });
    expect(out.body).toEqual({ result: 'gone' });
    there.does({ type: 'details', details: { ...details, name: 'Mine now' } });
    there.does({ type: 'weather', change: 'snow' });
    expect(there.camp.about.name).toBe('Quiet corner');
    expect(there.heard.map(({ type }) => type)).not.toContain('weather');
    await stop();
  });

  test('nobody goes on with what they began to send while they still helped', async () => {
    const { ask, stop } = serve();
    await visit('anna');
    await visit('ben');
    const cleo = await visit('cleo');
    await pick('anna', 'ben');
    const { body, finish } = sendSlowly({ player: 'cleo', stays: true });
    const answered = ask('ben', 'POST', `camps/${code}/kept-out`, body);
    await Bun.sleep(100);
    expect(await team.dropCampModerator(people.anna, await placeOf('anna'), 'ben')).toBe(true);
    finish();
    expect((await answered).status).toBe(404);
    expect(cleo.seen.closed).toBeNull();
    await stop();
  });

  test('looking after the game picks nobody for a camp', async () => {
    await visit('anna');
    await visit('ben');
    await visit('staff');
    const { ask, stop } = serve();
    expect((await ask('staff', 'POST', `camps/${code}/camp-moderators`, { player: 'ben' })).status).toBe(404);
    expect((await ask('staff', 'GET', `camps/${code}/history`)).status).toBe(404);
    await stop();
  });

  test('changes are kept with what it was before, together with those right after them', async () => {
    const anna = await visit('anna');
    const ben = await visit('ben');
    await pick('anna', 'ben');
    await camps.own(people.anna, { ...details, name: 'Rainy' }, [
      { type: 'weather', change: 'rain' },
      { type: 'season', change: 'fall' },
    ]);
    anna.does({ type: 'details', details: { ...details, name: 'Rainy corner' } });
    ben.does({ type: 'details', details: { ...details, name: 'Sunny corner' } });
    ben.does({ type: 'details', details: { ...details, name: 'Rainy corner' } });
    ben.does({ type: 'season', change: 'winter' });
    const { events, more } = await read();
    expect(more).toBe(false);
    expect(events.length).toBe(3);
    expect(events[0]).toMatchObject({ by: { name: 'ben' }, whom: null });
    expect(events[0]?.edits).toContainEqual(expect.objectContaining({ what: 'season', after: 'winter' }));
    expect(events[1]).toMatchObject({ action: 'edit', by: { name: 'anna' } });
    expect(events[1]?.edits).toContainEqual({ what: 'name', before: 'Cozy corner', after: 'Rainy' });
    expect(events[1]?.edits).toContainEqual({ what: 'name', before: 'Rainy', after: 'Rainy corner' });
    expect(events[1]?.edits).toContainEqual(expect.objectContaining({ what: 'weather', after: 'rain' }));

    // Those who are gone have no name anymore, and what is long ago is forgotten
    await sql`DELETE FROM accounts WHERE id = ${people.ben}`;
    expect((await read()).events).toMatchObject([
      { by: { name: 'Someone', look: null } },
      { by: { name: 'anna' } },
      { action: 'pick-camp-moderator', whom: { name: 'Someone', look: null, isGuest: false } },
    ]);
    await sql`UPDATE camp_history SET created_at = now() - interval '91 days' WHERE action = 'pick-camp-moderator'`;
    await team.history.clean();
    expect((await read()).events.length).toBe(2);
  });

  test('nothing vanishes from the history by changing it back', async () => {
    const ben = await visit('ben');
    await visit('anna');
    await pick('anna', 'ben');
    const call = (name: string) => ben.does({ type: 'details', details: { ...details, name } });
    call('Something rude');
    call('Cozy corner');
    const [back] = (await read()).events;
    expect(back?.edits).toEqual([
      { what: 'name', before: 'Cozy corner', after: 'Something rude' },
      { what: 'name', before: 'Something rude', after: 'Cozy corner' },
    ]);
    // Nor with a lot of changes, which are no endless entry
    const names = Array.from({ length: 60 }, (_, n) => `Corner ${n}`);
    for (const after of names)
      void team.history.add((await placeOf('anna')).id, {
        action: 'edit',
        by: people.ben,
        edits: [{ what: 'name', before: '', after }],
      });
    const { events } = await read();
    expect(events.length).toBe(5);
    const listed = events.toReversed().flatMap(({ edits }) => edits.map(({ after }) => after));
    expect(listed).toEqual(['Something rude', 'Cozy corner', ...names]);
  });

  test('everyone gets what is stored about them, and only what they could see', async () => {
    await visit('anna');
    await visit('ben');
    await visit('dan');
    await pick('anna', 'ben');
    await sendOut('ben', 'dan', true);
    await team.read(await placeOf('anna'), null);
    // As it's downloaded
    const read = async (who: Who) =>
      (await Response.json(await dataOf(sql, people[who])).json()) as Record<string, unknown>;
    const [annas, bens, dans] = [await read('anna'), await read('ben'), await read('dan')];
    expect(annas).toMatchObject({
      campModeratorsOfYourCamp: [{ name: 'ben' }],
      campModeratorOf: [],
      campHistory: [
        { action: 'pick-camp-moderator', by: 'anna', about: 'ben' },
        { action: 'keep-out', by: 'ben', about: 'dan' },
      ],
    });
    expect(bens).toMatchObject({ campModeratorOf: [{ camp: 'Cozy corner' }], asGameModerator: [] });
    expect(bens['campHistory']).toMatchObject([
      { action: 'pick-camp-moderator', by: null },
      { action: 'keep-out', by: 'ben' },
    ]);
    expect(dans['campHistory']).toMatchObject([{ action: 'keep-out', camp: 'Cozy corner', by: null, about: 'dan' }]);
  });

  test('a long history comes in parts', async () => {
    const { id } = await placeOf('anna');
    for (let n = 0; n < 120; n++) {
      const about = { account: null, name: `${n}`, look: null };
      await team.history.add(id, { action: 'send-out', by: people.anna, about });
    }
    const names: (string | undefined)[] = [];
    let part = await read();
    for (;;) {
      names.push(...part.events.map(({ whom }) => whom?.name));
      if (!part.more) break;
      part = await read(part.events.at(-1)?.id);
    }
    expect(names).toEqual(Array.from({ length: 120 }, (_, n) => `${119 - n}`));
  });

  test('over the website, everyone gets only as far as they may', async () => {
    const { ask, stop } = serve();
    const statuses = async (path: string) => {
      const all = [];
      for (const who of [null, 'dan', 'ben', 'anna'] as const)
        all.push((await ask(who, 'GET', `camps/${path}`)).status);
      return all;
    };
    await visit('anna');
    await visit('ben');
    await visit('dan');
    const picks = (who: Who, at: string, player: string, origin?: string) =>
      ask(who, 'POST', `camps/${at}/camp-moderators`, { player }, origin);
    expect((await picks('ben', 'mine', 'ben')).status).toBe(404);
    expect((await picks('ben', code, 'ben')).status).toBe(404);
    expect((await picks('anna', 'mine', 'ben', 'http://elsewhere.test')).status).toBe(403);
    expect((await picks('anna', 'mine', 'ben')).body).toEqual({ result: 'done' });

    for (const path of ['camp-moderators', 'kept-out', 'history'])
      expect(await statuses(`${code.toLowerCase()}/${path}`)).toEqual([401, 404, 200, 200]);
    expect(await statuses('mine/history')).toEqual([401, 404, 404, 200]);
    expect(await statuses(`${code}/history?before=1`)).toEqual([401, 404, 400, 400]);

    expect((await picks('ben', code, 'dan')).body).toEqual({ result: 'gone' });
    const out = await ask('ben', 'POST', `camps/${code}/kept-out`, { player: 'dan', stays: true });
    expect(out.body).toEqual({ result: 'done' });
    // As older games ask, which only know of one's own
    const { keptOut } = (await ask('anna', 'GET', 'camps/mine/kept-out')).body as { keptOut: { id: string }[] };
    expect(keptOut).toMatchObject([{ name: 'dan', isGuest: false }]);
    expect((await ask('anna', 'DELETE', `camps/mine/kept-out/${keptOut[0]?.id}`)).status).toBe(200);

    const listed = (await ask('ben', 'GET', `camps/${code}/camp-moderators`)).body;
    const [helper] = (listed as { campModerators: { id: string }[] }).campModerators;
    expect(Object.keys(helper ?? {}).toSorted()).toEqual(['id', 'look', 'name']);
    expect((await ask('ben', 'DELETE', `camps/${code}/camp-moderators/${helper?.id}`)).status).toBe(400);
    expect((await ask('ben', 'DELETE', `camps/${code}/camp-moderators/me`)).status).toBe(200);
    expect((await ask('ben', 'GET', `camps/${code}/history`)).status).toBe(404);
    await stop();
  });
});
