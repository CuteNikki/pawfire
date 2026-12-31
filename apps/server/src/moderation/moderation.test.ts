import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, spyOn, test } from 'bun:test';

import {
  CLOSE_AGAIN,
  CLOSE_BANNED,
  CLOSE_BLOCKED,
  CLOSE_KICKED,
  randomLook,
  type CampDetails,
  type MeasureAsked,
  type Role,
  type ServerEvent,
} from '@campfire/shared';

import type { Visitor } from '../accounts/accounts';
import { Camp } from '../camps/camp';
import { CampHistory } from '../camps/camp-history';
import { CampStore } from '../camps/camp-store';
import { Camps } from '../camps/camps';
import { Team } from '../camps/team';
import { openDatabase } from '../database';
import { KEPT, MOST_KEPT, MOST_OF_ACCOUNT, MOST_OF_ADDRESS } from './kept';
import { Doors } from './kept-out';
import { Moderation, type Person } from './moderation';
import { ModerationStore } from './moderation-store';
import { moderationRoutes } from './routes';
import { sendSlowly } from './slowly';

/** These need a database of their own, which they empty: see docs/development.md. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const HOUR = 60 * 60_000;
const details: CampDetails = {
  name: 'Cozy corner',
  isPublic: true,
  accountsOnly: false,
  voice: true,
  size: 4,
  tags: [],
  island: 'medium',
  seed: 3,
};

describe.skipIf(!url)('moderation', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  const people = {
    dev: Bun.randomUUIDv7(),
    mod: Bun.randomUUIDv7(),
    anna: Bun.randomUUIDv7(),
    ben: Bun.randomUUIDv7(),
  };
  type Who = keyof typeof people;
  const roles: Partial<Record<Who, Role>> = { dev: 'developer', mod: 'moderator' };
  const clock = { now: 0 };
  let store: ModerationStore;
  let moderation: Moderation;
  let hub: Camp;
  let annas: Camp;

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
  });
  const start = async () => {
    store = new ModerationStore(database);
    moderation = new Moderation(store, new Set(['discord dev']), () => clock.now);
    moderation.goOn();
    // It loads the bans by itself
    await store.bans();
    await Bun.sleep(20);
  };
  beforeEach(async () => {
    // What the last test did may still be written down
    await Bun.sleep(100);
    await sql`DELETE FROM accounts`;
    await sql`DELETE FROM measures`;
    await sql`DELETE FROM reports`;
    await sql`DELETE FROM staff_actions`;
    for (const [name, id] of Object.entries(people))
      await sql`
        INSERT INTO accounts (id, discord_id, save, is_moderator)
        VALUES (${id}, ${`discord ${name}`}, ${JSON.stringify({ name, look: randomLook() })}::text::jsonb, ${name === 'mod'})`;
    clock.now = Date.now();
    hub = new Camp(undefined, undefined, undefined, undefined, 'nobody');
    annas = new Camp(undefined, undefined, undefined, { ...details, code: 'BCDFGH' }, { account: people.anna });
    await start();
  });
  afterAll(async () => {
    await Promise.all([database.close(), sql.close()]);
  });

  /** Those who look after a camp, with a server that has just started. */
  const teamOf = () => {
    const camps = new Camps(new CampStore(database), true, () => clock.now);
    return { camps, team: new Team(camps, new CampStore(database), new CampHistory(database), moderation) };
  };
  const visitorOf = (who: Who): Visitor => ({
    id: people[who],
    discordId: `discord ${who}`,
    steamId: null,
    role: roles[who] ?? null,
  });
  const person = (who: Who | 'guest', more: Partial<Person> = {}): Person => ({
    player: crypto.randomUUID(),
    visitor: who === 'guest' ? null : visitorOf(who),
    name: who,
    look: randomLook(),
    browser: null,
    address: null,
    ...more,
  });
  /** Someone at a camp, by an id that is their name. */
  function visit(who: Who | 'guest', camp = hub, more: Partial<Person> = {}) {
    const heard: ServerEvent[] = [];
    const seen: { closed: number | null } = { closed: null };
    const player = more.player ?? who;
    const send = (event: ServerEvent) => void heard.push(structuredClone(event));
    const one = person(who, { player, ...more });
    camp.join(player, { type: 'join', name: who, look: one.look, camp: null, browser: null }, send);
    const close = (code: number) => {
      seen.closed = code;
      moderation.leave(player);
      camp.leave(player);
    };
    moderation.enter({ ...one, camp, send, close });
    return { heard, seen, types: () => heard.splice(0).map(({ type }) => type) };
  }
  const letsIn = (one: Person) => moderation.letsIn(one, () => {});
  const asked = (measure: MeasureAsked['measure'], hours: MeasureAsked['hours'] = null): MeasureAsked => ({
    measure,
    hours,
    reason: 'insults',
    note: 'not nice',
  });
  const act = (by: Who, player: string, ...what: Parameters<typeof asked>) =>
    moderation.measure(visitorOf(by), asked(...what), { player });

  test('a ban keeps someone out, also after deleting their account and as a guest', async () => {
    visit('mod');
    const ben = visit('ben', hub, { browser: 'bens', address: '1.2.3.4' });
    expect(await act('mod', 'ben', 'game', 24)).toBe('done');
    expect(ben.seen.closed).toBe(CLOSE_BANNED);
    expect(ben.heard.at(-1)).toMatchObject({
      type: 'measure',
      measure: 'game',
      note: 'not nice',
      until: clock.now + 24 * HOUR,
    });
    expect(letsIn(person('ben'))).toBe(false);
    expect(letsIn(person('ben', { visitor: { ...visitorOf('ben'), id: Bun.randomUUIDv7() } }))).toBe(false);
    expect(letsIn(person('guest', { browser: 'bens' }))).toBe(false);
    expect(letsIn(person('guest', { browser: 'other', address: '1.2.3.4' }))).toBe(false);
    // Whoever tries from another browser is known by that one from then on
    expect(letsIn(person('guest', { browser: 'other', address: '1.2.3.5' }))).toBe(false);
    expect(letsIn(person('guest', { browser: 'new', address: '1.2.3.6' }))).toBe(true);
    // Someone else with an account may live there too
    expect(letsIn(person('anna', { address: '1.2.3.4' }))).toBe(true);
    expect(letsIn(person('dev', { browser: 'bens' }))).toBe(true);

    // The server starts again
    await start();
    expect(letsIn(person('ben'))).toBe(false);
    clock.now += 25 * HOUR;
    moderation.goOn();
    expect(letsIn(person('ben'))).toBe(true);
  });

  test('a banned guest is known by their browser, and their address is never written down', async () => {
    visit('mod');
    visit('guest', hub, { browser: 'guests', address: '1.2.3.4' });
    expect(await act('mod', 'guest', 'voice')).toBe('guest');
    expect(await act('mod', 'guest', 'game')).toBe('done');
    await start();
    expect(letsIn(person('guest', { browser: 'guests' }))).toBe(false);
    expect(letsIn(person('guest', { browser: 'other', address: '1.2.3.4' }))).toBe(true);
    // Until they try again from there
    expect(letsIn(person('guest', { browser: 'guests', address: '1.2.3.4' }))).toBe(false);
    expect(letsIn(person('guest', { browser: 'other', address: '1.2.3.4' }))).toBe(false);
    const [row] = await sql`SELECT * FROM measures`;
    expect(JSON.stringify(row)).not.toContain('1.2.3.4');
  });

  test('a hateful word costs an hour by itself, each time, which game moderators see and can end', async () => {
    const ben = visit('ben');
    moderation.silence('ben', 'what a word');
    // Before anything else is looked at
    expect(moderation.mayWrite('ben')).toBe(false);
    const until = clock.now + HOUR;
    const bar = { reason: 'other' as const, note: "a word that isn't allowed here", until };
    expect(ben.heard.slice(-2)).toEqual([
      { type: 'measure', measure: 'chat', lifted: false, ...bar },
      { type: 'bars', bars: { chat: bar } },
    ]);
    expect(ben.seen.closed).toBeNull();
    await Bun.sleep(50);
    // The server starts again
    await start();
    visit('ben');
    expect(moderation.mayWrite('ben')).toBe(false);
    const [first] = (await moderation.answer(visitorOf('mod'))).measures;
    expect(first).toMatchObject({
      measure: 'chat',
      name: 'ben',
      by: 'Automatic',
      isOn: true,
      tried: 'what a word',
      ...bar,
    });
    expect(await moderation.lift(visitorOf('mod'), first?.id ?? '')).toBe(true);
    expect(moderation.mayWrite('ben')).toBe(true);
    clock.now += 1;
    moderation.silence('ben', 'again');
    await Bun.sleep(50);
    const { measures } = await moderation.answer(visitorOf('mod'));
    expect(measures.map(({ tried }) => tried)).toEqual(['again', 'what a word']);
    expect(measures[0]?.until).toBe(clock.now + HOUR);
    clock.now += HOUR;
    moderation.goOn();
    expect(moderation.mayWrite('ben')).toBe(true);
  });

  test("a guest who wrote a hateful word can't write in the same browser, also from the menu, but everyone else there can", async () => {
    const heard: ServerEvent[] = [];
    const them = { browser: 'guests', address: '1.2.3.4' };
    moderation.wait({
      ...person('guest', { player: 'menu', ...them }),
      send: (event) => void heard.push(event),
      close: () => {},
    });
    visit('guest', hub, { player: 'neighbor', browser: 'neighbors', address: '1.2.3.4' });
    moderation.silence('menu', 'what a word');
    expect(heard.map(({ type }) => type)).toEqual(['bars', 'measure', 'bars']);
    expect(moderation.mayWrite('menu')).toBe(false);
    visit('guest', hub, { player: 'back', ...them });
    visit('guest', hub, { player: 'elsewhere', browser: 'guests', address: '1.2.3.5' });
    visit('guest', hub, { player: 'anew', browser: 'new', address: '1.2.3.4' });
    visit('guest', hub, { player: 'nameless', address: '1.2.3.6' });
    const mayWrite = ['back', 'elsewhere', 'anew', 'neighbor', 'nameless'].map((one) => moderation.mayWrite(one));
    expect(mayWrite).toEqual([false, false, true, true, true]);
    // Nothing tells them apart but that they are still there
    moderation.silence('nameless', 'what a word');
    expect(moderation.mayWrite('nameless')).toBe(false);
    visit('guest', hub, { player: 'also nameless', address: '1.2.3.6' });
    expect(moderation.mayWrite('also nameless')).toBe(true);
    // The same with an account, whoever is a guest there
    visit('ben', hub, { player: 'ben', browser: 'bens', address: '1.2.3.7' });
    moderation.silence('ben', 'what a word');
    visit('guest', hub, { player: 'ben as a guest', browser: 'bens', address: '1.2.3.7' });
    visit('guest', hub, { player: 'brother', browser: 'brothers', address: '1.2.3.7' });
    expect(['ben', 'ben as a guest', 'brother'].map((one) => moderation.mayWrite(one))).toEqual([false, false, true]);
    // Someone who looks after the game has seen who it is
    await act('mod', 'brother', 'chat');
    visit('guest', hub, { player: 'another', browser: 'another', address: '1.2.3.7' });
    expect(moderation.mayWrite('another')).toBe(false);
    await Bun.sleep(50);
    expect(JSON.stringify(await sql`SELECT * FROM measures`)).not.toContain('1.2.3');
  });

  test('hateful words from many windows are one line in the list, which stands for all of them', async () => {
    const windows = ['one', 'two', 'three'];
    const list = async () => {
      await Bun.sleep(50);
      return (await moderation.answer(visitorOf('mod'))).measures;
    };
    const tried = async () => (await list()).map((one) => one.tried);
    const mayWrite = () => windows.map((one) => moderation.mayWrite(one));
    for (const one of windows) visit('guest', hub, { player: one, browser: one, address: '1.2.3.4' });
    visit('guest', hub, { player: 'far', browser: 'far', address: '1.2.3.5' });
    visit('ben', hub, { address: '1.2.3.4' });
    for (const one of [...windows, 'far', 'ben']) {
      moderation.silence(one, `from ${one}`);
      clock.now += 1000;
    }
    expect(await tried()).toEqual(['from ben', 'from far', 'from one']);
    expect(mayWrite()).toEqual([false, false, false]);
    await moderation.lift(visitorOf('mod'), (await list())[2]?.id ?? '');
    expect(mayWrite()).toEqual([true, true, true]);
    expect([moderation.mayWrite('far'), moderation.mayWrite('ben')]).toEqual([false, false]);
    // After that it's a new one, for an hour each
    moderation.silence('two', 'two again');
    moderation.silence('one', 'one again');
    clock.now += HOUR / 2;
    moderation.silence('three', 'three again');
    expect((await tried())[0]).toBe('two again');
    clock.now += HOUR / 2;
    moderation.goOn();
    expect(mayWrite()).toEqual([true, true, false]);
    // Whoever looks after the game can still end that one
    const [last] = await list();
    expect(last?.tried).toBe('three again');
    await moderation.lift(visitorOf('mod'), last?.id ?? '');
    expect(mayWrite()).toEqual([true, true, true]);
    expect(await list()).toHaveLength(5);
  });

  test('whoever comes back with another browser again and again only has the last bans, and holds up nobody', async () => {
    const all = Array.from({ length: 60 }, (_, i) => `guest ${i}`);
    const there = all.map((one) => visit('guest', hub, { player: one, browser: one, address: '1.2.3.4' }));
    visit('guest', hub, { player: 'neighbor', browser: 'neighbor', address: '1.2.3.4' });
    for (const one of all) {
      moderation.silence(one, `from ${one}`);
      clock.now += 1000;
    }
    const barred = () => all.filter((one) => !moderation.mayWrite(one));
    // The first one is the one in the list, for all of them
    expect(barred()).toEqual(['guest 0', ...all.slice(-19)]);
    expect(moderation.mayWrite('neighbor')).toBe(true);
    // Whoever is still there hears that theirs is over
    expect(there[1]?.heard.at(-2)).toMatchObject({ type: 'measure', measure: 'chat', lifted: true });
    await Bun.sleep(50);
    const [listed, ...others] = (await moderation.answer(visitorOf('mod'))).measures;
    expect([listed?.tried, others]).toEqual(['from guest 0', []]);
    // As long as any other, and then another one is in the list
    clock.now += HOUR - 60_000;
    moderation.goOn();
    expect(barred()).toEqual(all.slice(-19));
    clock.now += 60_000;
    moderation.goOn();
    expect(barred()).toEqual([]);
    await Bun.sleep(50);
    expect((await moderation.answer(visitorOf('mod'))).measures).toHaveLength(2);
  });

  test('whether someone may write takes as long with many bans of others as with none', () => {
    let asked = 0;
    const busy = new Moderation(store, new Set(), () => (asked++, clock.now));
    const come = (player: string, address: string) =>
      busy.wait({ ...person('guest', { player, browser: player, address }), send: () => {}, close: () => {} });
    come('me', '1.2.3.4');
    const looks = () => {
      const before = asked;
      expect(busy.mayWrite('me')).toBe(true);
      return asked - before;
    };
    const alone = looks();
    // Nothing gets to the database here
    spyOn(store, 'add').mockResolvedValue({ discordId: null, steamId: null });
    for (let i = 0; i < 500; i++) {
      come(`${i}`, `1.2.${i}.0`);
      busy.silence(`${i}`, 'what a word');
      expect(busy.mayWrite(`${i}`)).toBe(false);
    }
    // It asks what time it is for each ban that it looks at
    expect(looks()).toBe(alone);
  });

  test('someone hears what still keeps them from writing when something else is over', async () => {
    visit('mod');
    const ben = visit('ben');
    await act('mod', 'ben', 'chat', 24);
    const [day] = (await moderation.answer(visitorOf('mod'))).measures;
    moderation.silence('ben', 'what a word');
    const until = clock.now + HOUR;
    await Bun.sleep(50);
    expect(ben.heard.at(-1)).toMatchObject({ type: 'bars', bars: { chat: { until: clock.now + 24 * HOUR } } });
    const before = ben.heard.length;
    await moderation.lift(visitorOf('mod'), day?.id ?? '');
    const bar = { reason: 'other' as const, note: "a word that isn't allowed here", until };
    expect(ben.heard.slice(before)).toEqual([{ type: 'bars', bars: { chat: bar } }]);
    // Nothing is new to them if it's the shorter one that is over
    await act('mod', 'ben', 'chat', 24);
    const again = ben.heard.length;
    clock.now += HOUR;
    moderation.goOn();
    expect(ben.heard.slice(again)).toEqual([]);
    expect(moderation.mayWrite('ben')).toBe(false);
  });

  test('whoever looks after the game can quote someone', async () => {
    for (const who of ['mod', 'dev'] as const) {
      visit(who);
      moderation.silence(who, 'what a word');
      expect(moderation.mayWrite(who)).toBe(true);
    }
    await Bun.sleep(50);
    expect(await sql`SELECT * FROM measures`).toHaveLength(0);
  });

  test('nobody does anything about those who can do as much as they can', async () => {
    visit('dev');
    visit('mod');
    visit('anna');
    expect(await act('mod', 'dev', 'game')).toBe('staff');
    expect(await act('mod', 'mod', 'kick')).toBe('staff');
    expect(await act('anna', 'mod', 'kick')).toBe('staff');
    expect(await act('anna', 'guest', 'kick')).toBe('gone');
    expect(await act('dev', 'mod', 'chat')).toBe('done');
    expect(moderation.mayWrite('mod')).toBe(false);
  });

  test('someone without a voice hears why, comes back with another pass, and talks again once it is over', async () => {
    visit('mod');
    const renewed: string[] = [];
    moderation.onVoice = (account) => renewed.push(account);
    let ben = visit('ben');
    await act('mod', 'ben', 'voice', 1);
    expect(ben.types().slice(-1)).toEqual(['measure']);
    expect(ben.seen.closed).toBe(CLOSE_AGAIN);
    expect(renewed).toEqual([people.ben]);
    // At any camp
    ben = visit('ben', annas);
    expect(ben.heard.at(-1)).toMatchObject({ type: 'bars', bars: { voice: { reason: 'insults' } } });
    expect(moderation.mayAccountTalk(people.ben)).toBe(false);
    expect(moderation.mayWrite('ben')).toBe(true);
    clock.now += HOUR;
    moderation.goOn();
    expect(ben.types().slice(-2)).toEqual(['measure', 'bars']);
    expect(ben.seen.closed).toBe(CLOSE_AGAIN);
    expect(moderation.mayTalk(person('ben'))).toBe(true);
  });

  test('whoever is in the menu can be kept from writing there, and sent away', async () => {
    visit('mod');
    const waits = (who: Who | 'guest', more: Partial<Person> = {}) => {
      const heard: ServerEvent[] = [];
      const seen: { closed: number | null } = { closed: null };
      const one = person(who, { player: `${who} waits`, ...more });
      moderation.wait({
        ...one,
        send: (event) => void heard.push(structuredClone(event)),
        close: (code) => void (seen.closed = code),
      });
      return { heard, seen };
    };
    const ben = visit('ben');
    const waiting = waits('ben');
    const anna = waits('anna');
    expect(waiting.heard).toEqual([{ type: 'bars', bars: {} }]);
    expect(moderation.mayWrite('ben waits')).toBe(true);
    await act('mod', 'ben', 'chat', 1);
    expect(moderation.mayWrite('ben waits')).toBe(false);
    expect(waiting.heard.slice(1).map(({ type }) => type)).toEqual(['measure', 'bars']);
    expect(ben.heard.at(-1)).toMatchObject({ type: 'bars', bars: { chat: { reason: 'insults' } } });
    // Whoever comes to the menu with a ban hears about it
    expect(waits('ben').heard.at(-1)).toMatchObject({ type: 'bars', bars: { chat: { reason: 'insults' } } });
    await act('mod', 'ben', 'game', 1);
    expect(anna.seen.closed).toBeNull();
    expect(anna.heard).toHaveLength(1);
    moderation.leave('ben waits');
    expect(waits('ben').seen.closed).toBe(CLOSE_BANNED);
  });

  test('a ban can end early, unless there is another one', async () => {
    visit('dev');
    visit('mod');
    const ben = visit('ben');
    await act('mod', 'ben', 'chat', 1);
    // So that it's clear which one is the last
    clock.now += 1;
    await act('dev', 'ben', 'chat');
    const ids = async () => (await store.measures()).filter(({ isOn }) => isOn).map(({ id }) => id);
    const [last = '', first = ''] = await ids();
    ben.types();
    expect(await moderation.lift(visitorOf('mod'), last)).toBe(true);
    expect(ben.types()).toEqual(['bars']);
    expect(moderation.mayWrite('ben')).toBe(false);
    expect(await moderation.lift(visitorOf('mod'), first)).toBe(true);
    expect(ben.types()).toEqual(['measure', 'bars']);
    expect(await moderation.lift(visitorOf('mod'), first)).toBe(false);
    expect(await store.measures()).toMatchObject([{ liftedBy: 'mod', isOn: false }, { liftedBy: 'mod' }]);
  });

  test('nothing pushes what everyone could read out of a report, nor what was whispered to someone', async () => {
    visit('mod');
    visit('anna');
    visit('ben');
    moderation.hear('ben', 'you smell', 'anna');
    moderation.hear('ben', 'all of you', null);
    // To another account of his, and to more of them than anyone has
    for (let i = 0; i < 30; i++) moderation.hear('ben', `${i}`, 'his other one');
    const because = { reason: 'insults', note: '' } as const;
    expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
    for (let i = 0; i < 500; i++) moderation.hear('ben', 'x', `nobody ${i}`);
    for (let i = 0; i < 20; i++) moderation.hear('ben', `${i}`, 'anna');
    expect(await moderation.report(people.mod, 'ben', because)).toBe('done');
    const { reports } = await moderation.answer(visitorOf('dev'));
    expect(reports.map(({ lines }) => lines)).toEqual([['you smell', 'all of you'], ['all of you']]);
  });

  test('warnings and kicks are kept, and kicked players may come back', async () => {
    visit('mod');
    const ben = visit('ben');
    await act('mod', 'ben', 'warn');
    expect(ben.seen.closed).toBeNull();
    clock.now += 1000;
    await act('mod', 'ben', 'kick');
    expect(ben.seen.closed).toBe(CLOSE_KICKED);
    expect(letsIn(person('ben'))).toBe(true);
    expect((await store.measures()).map(({ measure }) => measure)).toEqual(['kick', 'warn']);
    expect(await act('mod', 'ben', 'kick')).toBe('gone');
  });

  test('a report has what the reporter could read, and something can be done once they are gone', async () => {
    const mod = visit('mod');
    visit('anna');
    visit('guest', hub, { browser: 'guests' });
    const ben = visit('ben');
    moderation.hear('ben', 'hello', null);
    moderation.hear('ben', 'psst', 'guest');
    moderation.hear('ben', 'you smell', 'anna');
    mod.types();
    const because = { reason: 'insults', note: '' } as const;
    expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
    expect(await moderation.report(people.anna, 'ben', because)).toBe('often');
    expect(await moderation.report('guests', 'ben', because)).toBe('done');
    expect(await moderation.report('nobody', 'ben', because)).toBe('gone');
    expect(await moderation.report(people.ben, 'ben', because)).toBe('gone');
    expect(mod.heard.at(-1)).toMatchObject({ type: 'reports', open: 2, news: { name: 'ben', by: 'guest', look: {} } });
    expect(ben.heard.some(({ type }) => type === 'reports')).toBe(false);

    const { reports, playing, moderators } = await moderation.answer(visitorOf('mod'));
    expect(reports).toMatchObject([
      { name: 'ben', by: 'anna', lines: ['hello', 'you smell'], player: 'ben', before: 0 },
      { by: 'guest', lines: ['hello', 'psst'] },
    ]);
    expect(playing.map(({ name }) => name)).toEqual(['anna', 'ben', 'guest', 'mod']);
    expect(moderators).toEqual([]);

    moderation.leave('ben');
    const report = reports[0]?.id ?? '';
    expect(await moderation.measure(visitorOf('mod'), asked('kick'), { report })).toBe('gone');
    expect(await moderation.measure(visitorOf('mod'), asked('game'), { report })).toBe('done');
    expect(letsIn(person('ben'))).toBe(false);
    expect((await moderation.answer(visitorOf('dev'))).reports).toMatchObject([
      { by: 'guest', before: 1, player: null },
    ]);
  });

  test('a report has nothing that was written before the reporter came', async () => {
    visit('mod');
    visit('ben');
    moderation.hear('ben', 'before', null);
    moderation.leave('ben');
    hub.leave('ben');
    visit('ben', hub, { player: 'ben2' });
    moderation.hear('ben2', 'also before', null);
    visit('anna');
    moderation.hear('ben2', 'after', null);
    const because = { reason: 'insults', note: '' } as const;
    expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
    expect(await moderation.report(people.mod, 'ben', because)).toBe('done');
    const { reports } = await moderation.answer(visitorOf('dev'));
    expect(reports.map(({ lines }) => lines)).toEqual([['after'], ['before', 'also before', 'after']]);
  });

  describe('someone who left', () => {
    const because = { reason: 'insults', note: '' } as const;
    const leave = (player: string, camp = hub) => {
      moderation.leave(player);
      camp.leave(player);
    };
    const lines = async () => (await moderation.answer(visitorOf('dev'))).reports.map((report) => report.lines);

    test('can be reported by who they were and who they are now, with what they wrote before', async () => {
      visit('mod');
      visit('anna');
      visit('guest', hub, { browser: 'guests' });
      visit('ben');
      moderation.hear('ben', 'you smell', 'anna');
      moderation.hear('ben', 'all of you', null);
      leave('ben');
      expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
      visit('ben', hub, { player: 'ben2' });
      moderation.hear('ben2', 'hello', null);
      expect(await moderation.report(people.mod, 'ben', because)).toBe('done');
      expect(await moderation.report('guests', 'ben2', because)).toBe('done');
      // It's the same person
      expect(await moderation.report(people.anna, 'ben2', because)).toBe('often');
      expect(await moderation.report(people.ben, 'ben', because)).toBe('gone');
      expect(await lines()).toEqual([
        ['you smell', 'all of you'],
        ['all of you', 'hello'],
        ['all of you', 'hello'],
      ]);
      const { reports } = await moderation.answer(visitorOf('mod'));
      expect(reports.map(({ name, player }) => [name, player])).toEqual(Array(3).fill(['ben', 'ben2']));
    });

    test('is known by their browser without an account, and only by their id without one', async () => {
      visit('anna');
      visit('mod');
      visit('guest', hub, { player: 'one', browser: 'ones' });
      visit('guest', hub, { player: 'two' });
      visit('guest', hub, { player: 'three' });
      for (const player of ['one', 'two', 'three']) moderation.hear(player, `from ${player}`, null);
      for (const player of ['one', 'two', 'three']) leave(player);
      visit('guest', hub, { player: 'one again', browser: 'ones' });
      visit('guest', hub, { player: 'four' });
      expect(await moderation.report(people.anna, 'one again', because)).toBe('done');
      expect(await moderation.report(people.anna, 'two', because)).toBe('done');
      expect(await moderation.report(people.anna, 'four', because)).toBe('done');
      expect(await lines()).toEqual([['from one'], ['from two'], []]);
    });

    test('is only reported by those at the camp they were at, with what they wrote there', async () => {
      visit('anna', annas);
      visit('mod');
      visit('ben');
      moderation.hear('ben', 'at the lake', null);
      leave('ben');
      expect(await moderation.report(people.anna, 'ben', because)).toBe('gone');
      visit('ben', annas, { player: 'ben2' });
      expect(await moderation.report(people.anna, 'ben2', because)).toBe('done');
      expect(await moderation.report(people.mod, 'ben', because)).toBe('done');
      expect(await lines()).toEqual([[], ['at the lake']]);
    });

    test('is forgotten after a while, and at once with their account', async () => {
      visit('anna');
      visit('mod');
      const comeAndGo = () => {
        visit('ben');
        moderation.hear('ben', 'you smell', null);
        leave('ben');
      };
      comeAndGo();
      clock.now += KEPT - 1;
      moderation.goOn();
      expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
      clock.now += 1;
      moderation.goOn();
      expect(await moderation.report(people.mod, 'ben', because)).toBe('gone');
      comeAndGo();
      moderation.forget(people.ben);
      expect(await moderation.report(people.mod, 'ben', because)).toBe('gone');
      // They are still there when that happens
      visit('ben');
      moderation.hear('ben', 'you smell', null);
      moderation.forget(people.ben);
      leave('ben');
      expect(await moderation.report(people.mod, 'ben', because)).toBe('gone');
    });

    test('can still be reported after others wrote a lot to have it forgotten', async () => {
      visit('anna');
      visit('ben', hub, { address: 'home' });
      moderation.hear('ben', 'you smell', null);
      leave('ben');
      for (let i = 0; i < MOST_KEPT / 5; i++) {
        const one = { ...person('guest', { player: `${i}`, address: 'theirs' }), camp: annas };
        moderation.enter({ ...one, send: () => {}, close: () => {} });
        for (let line = 0; line < 10; line++) moderation.hear(one.player, 'x', 'someone');
        moderation.leave(one.player);
      }
      expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
      expect(await lines()).toEqual([['you smell']]);
    });

    test('can report what they read before they lost the connection, and nobody else can say that they were them', async () => {
      visit('mod');
      visit('anna');
      visit('guest', hub, { browser: 'guests' });
      visit('ben');
      moderation.hear('ben', 'all of you', null);
      moderation.hear('ben', 'you smell', 'anna');
      moderation.hear('ben', 'you too', 'guest');
      leave('anna');
      leave('guest');
      moderation.hear('ben', 'she is gone', null);
      visit('anna', hub, { player: 'anna2' });
      visit('guest', hub, { player: 'guest2', browser: 'guests' });
      visit('guest', hub, { player: 'someone else', browser: 'another' });
      moderation.hear('ben', 'you again', 'anna2');
      moderation.hear('ben', 'hello', null);
      for (const from of [people.anna, 'guests', 'another'])
        expect(await moderation.report(from, 'ben', because)).toBe('done');
      expect(await lines()).toEqual([
        ['all of you', 'you smell', 'you again', 'hello'],
        ['all of you', 'you too', 'hello'],
        ['hello'],
      ]);
    });

    test('can not write so much that something of their own is forgotten', async () => {
      visit('anna');
      visit('ben', hub, { address: 'home' });
      moderation.hear('ben', 'you smell', null);
      leave('ben');
      const come = (player: string, address = 'home') => {
        const one = { ...person('guest', { player, address }), camp: hub };
        moderation.enter({ ...one, send: () => {}, close: () => {} });
      };
      let written = 0;
      for (let i = 0; i < MOST_KEPT / 5; i++) {
        come(`${i}`);
        // As the server does
        for (let line = 0; line < 10 && moderation.hasRoomFor(`${i}`); line++, written++)
          moderation.hear(`${i}`, 'x', 'someone');
        if (i % 3) moderation.leave(`${i}`);
      }
      expect(written).toBeGreaterThan(4000);
      expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
      expect(await lines()).toEqual([['you smell']]);
      // Others go on, and after a while they can as well
      come('next door', 'another home');
      expect([moderation.hasRoomFor('next door'), moderation.hasRoomFor('0')]).toEqual([true, false]);
      clock.now += KEPT;
      moderation.goOn();
      expect(moderation.hasRoomFor('0')).toBe(true);
    });

    test('with an account can always write, whatever others write from the same address', async () => {
      visit('anna');
      const come = (who: Who | 'guest', player: string) => {
        moderation.enter({ ...person(who, { player, address: 'home' }), camp: hub, send: () => {}, close: () => {} });
        for (let line = 0; line < 5 && moderation.hasRoomFor(player); line++) moderation.hear(player, 'x', 'anna');
      };
      for (let i = 0; i < MOST_OF_ADDRESS / 5; i++) {
        come('guest', `${i}`);
        moderation.leave(`${i}`);
      }
      come('guest', 'a guest');
      come('ben', 'ben 0');
      expect([moderation.hasRoomFor('a guest'), moderation.hasRoomFor('ben 0')]).toEqual([false, true]);
      // Only by coming back all the time they can't anymore, and that's only up to them
      for (let i = 0; i < MOST_OF_ACCOUNT / 5; i++) {
        moderation.leave(`ben ${i}`);
        come('ben', `ben ${i + 1}`);
      }
      expect(moderation.hasRoomFor(`ben ${MOST_OF_ACCOUNT / 5}`)).toBe(false);
      come('mod', 'mod');
      expect(moderation.hasRoomFor('mod')).toBe(true);
    });

    test('hears that there is no room for what they write, but not all the time', () => {
      const [guest, ben] = [visit('guest'), visit('ben')];
      const told = () => [guest, ben].map(({ heard }) => heard.filter(({ type }) => type === 'announcement'));
      for (const player of ['guest', 'guest', 'ben']) moderation.tellFull(player);
      expect(told()).toMatchObject([
        [{ text: expect.stringContaining('your network') as string }],
        [{ text: expect.stringContaining('You wrote') as string }],
      ]);
      clock.now += 5000;
      moderation.tellFull('guest');
      expect(told().map(({ length }) => length)).toEqual([2, 1]);
    });

    test('has nothing kept that nobody else could read', async () => {
      visit('ben');
      for (let i = 0; i < 12; i++) moderation.hear('ben', 'x', null);
      visit('anna');
      moderation.hear('ben', 'you smell', null);
      leave('ben');
      expect(await moderation.report(people.anna, 'ben', because)).toBe('done');
      expect(await lines()).toEqual([['you smell']]);
    });

    test('is no different from someone who looks after the game and cannot be seen anymore', async () => {
      visit('dev');
      visit('anna');
      visit('ben');
      visit('mod');
      moderation.handle('mod', { type: 'ghost', hidden: true });
      moderation.handle('mod', { type: 'ghost', hidden: false });
      moderation.hear('mod', 'hello', null);
      moderation.handle('mod', { type: 'ghost', hidden: true });
      moderation.hear('mod', 'boo', 'ben');
      expect(await moderation.report(people.anna, 'mod', because)).toBe('done');
      expect(await moderation.report(people.ben, 'mod', because)).toBe('done');
      expect(await lines()).toEqual([['hello'], ['hello']]);
      clock.now += KEPT;
      moderation.goOn();
      leave('mod');
      expect(await moderation.report(people.dev, 'mod', because)).toBe('gone');
    });
  });

  test('that someone reported someone is not remembered longer than those who left', async () => {
    visit('anna');
    visit('ben');
    const report = () => moderation.report(people.anna, 'ben', { reason: 'insults', note: '' });
    expect([await report(), await report()]).toEqual(['done', 'often']);
    clock.now += KEPT + 1;
    moderation.goOn();
    expect(await report()).toBe('done');
  });

  test('guests at one address cannot bury the reports of others', async () => {
    const mod = visit('mod');
    visit('anna', hub, { address: '1.2.3.4' });
    for (let i = 0; i < 30; i++) visit('guest', hub, { player: `them ${i}`, browser: `them ${i}`, address: '5.6.7.8' });
    const report = (from: string, player: number) =>
      moderation.report(from, `them ${player}`, { reason: 'insults', note: '' });
    const reportsFrom = async (address: string | null, from: number) => {
      const results: string[] = [];
      for (let i = from; i < from + 7; i++) {
        visit('guest', hub, { player: `guest ${i}`, browser: `guest ${i}`, address });
        results.push(await report(`guest ${i}`, i));
      }
      return results;
    };
    const five = Array.from({ length: 5 }, () => 'done');
    expect(await reportsFrom('1.2.3.4', 0)).toEqual([...five, 'too many', 'too many']);
    expect(mod.heard.filter(({ type, ...event }) => type === 'reports' && 'news' in event && event.news)).toHaveLength(
      5,
    );
    // Whoever has an account, or is somewhere else, still can. Without an address, nobody knows who belongs together.
    expect(await report(people.anna, 0)).toBe('done');
    expect(await reportsFrom('10.0.0.2', 10)).toEqual([...five, 'done', 'done']);
    expect(await reportsFrom(null, 20)).toEqual([...five, 'done', 'done']);
    expect(await report('guest 6', 6)).toBe('too many');
    clock.now += KEPT + 1;
    moderation.goOn();
    expect(await report('guest 6', 6)).toBe('done');
  });

  test('what is over is deleted after a year, without a restart', async () => {
    visit('mod');
    visit('ben');
    await act('mod', 'ben', 'warn');
    await act('mod', 'ben', 'chat');
    await sql`UPDATE measures SET created_at = now() - interval '2 years'`;
    moderation.goOn();
    await Bun.sleep(50);
    expect((await moderation.answer(visitorOf('mod'))).measures).toHaveLength(2);
    clock.now += 24 * 60 * 60_000;
    moderation.goOn();
    await Bun.sleep(50);
    // A ban for good stays
    expect((await moderation.answer(visitorOf('mod'))).measures).toMatchObject([{ measure: 'chat' }]);
  });

  test('going to someone leads to other camps, and only those below can be brought', async () => {
    const mod = visit('mod');
    visit('dev');
    const anna = visit('anna');
    visit('ben', annas);
    moderation.handle('mod', { type: 'go-to', to: 'anna' });
    expect(mod.heard.at(-1)?.type).toBe('correct');
    moderation.handle('mod', { type: 'bring', who: 'anna' });
    expect(anna.heard.at(-1)).toMatchObject({ type: 'correct', by: 'mod' });
    const { length } = mod.heard;
    moderation.handle('mod', { type: 'bring', who: 'dev' });
    moderation.handle('anna', { type: 'go-to', to: 'mod' });
    moderation.handle('mod', { type: 'announce', text: 'hello' });
    expect(mod.heard.length).toBe(length);

    // Nobody is brought to someone they don't see, and told by whom
    moderation.handle('mod', { type: 'ghost', hidden: true });
    const before = anna.heard.length;
    moderation.handle('mod', { type: 'bring', who: 'anna' });
    expect(anna.heard.length).toBe(before);

    moderation.handle('mod', { type: 'go-to', to: 'ben' });
    expect(mod.heard.at(-1)).toMatchObject({
      type: 'follow',
      name: 'ben',
      look: {},
      camp: { code: 'BCDFGH', name: 'Cozy corner' },
    });
    const there = visit('mod', annas, { player: 'mod again' });
    moderation.arrive('mod again');
    expect(there.heard.at(-1)?.type).toBe('correct');
    moderation.handle('dev', { type: 'announce', text: 'hello' });
    expect(anna.heard.at(-1)).toEqual({ type: 'announcement', text: 'hello' });
  });

  test('a report about a voice has what they said, until a moderator is done with it', async () => {
    const kept: string[] = [];
    moderation.onVoiceReport = (report, about, from) => void kept.push(`${report} ${about.player} ${from.player}`);
    visit('anna');
    visit('ben');
    await moderation.report(people.anna, 'ben', { reason: 'spam', note: '' });
    await moderation.report(people.ben, 'anna', { reason: 'voice', note: '' });
    const read = async () => (await moderation.answer(visitorOf('mod'))).reports;
    const [spam, voice] = await read();
    expect([spam?.sound, voice?.sound]).toEqual([null, 'soon']);
    const id = voice?.id ?? '';
    expect(kept).toEqual([`${id} anna ben`]);

    await moderation.keepSound(id, new Uint8Array([1, 2, 3]));
    expect((await read())[1]?.sound).toBe('there');
    expect(await moderation.soundOf(id)).toEqual(Buffer.from([1, 2, 3]));
    await moderation.handleReport(visitorOf('mod'), id);
    expect(await moderation.soundOf(id)).toBeNull();
    // It can also come after that
    await moderation.keepSound(id, new Uint8Array([1, 2, 3]));
    expect(await moderation.soundOf(id)).toBeNull();
  });

  test('what someone said is gone after two weeks, also if nobody has looked at it', async () => {
    visit('anna');
    visit('ben');
    await moderation.report(people.ben, 'anna', { reason: 'voice', note: '' });
    const read = async () => (await moderation.answer(visitorOf('mod'))).reports[0];
    const id = (await read())?.id ?? '';
    await moderation.keepSound(id, new Uint8Array([1]));
    await sql`UPDATE reports SET created_at = now() - interval '13 days'`;
    await sql`UPDATE report_sounds SET created_at = now() - interval '13 days'`;
    await store.clean();
    expect((await read())?.sound).toBe('there');
    await sql`UPDATE report_sounds SET created_at = now() - interval '15 days'`;
    await store.clean();
    expect((await read())?.sound).toBe('nothing');
    expect(await moderation.soundOf(id)).toBeNull();
  });

  test('someone looks into a report without being seen, and only listens if it is about a voice', async () => {
    const given: string[] = [];
    moderation.onUnseen = (player) => void given.push(`${player} ${moderation.listens(player)}`);
    const mod = visit('mod');
    const anna = visit('anna', annas);
    visit('ben', annas);
    await moderation.report(people.anna, 'ben', { reason: 'voice', note: '' });
    await moderation.report(people.ben, 'anna', { reason: 'spam', note: '' });
    const { reports } = await moderation.answer(visitorOf('mod'));
    const about = (name: string) => reports.find((one) => one.name === name)?.id ?? '';
    expect(await moderation.lookInto('anna', about('ben'))).toBe(false);
    expect(await moderation.lookInto('mod', crypto.randomUUID())).toBe(false);
    expect([hub.isHidden('mod'), moderation.listens('mod')]).toEqual([false, false]);

    mod.heard.length = anna.heard.length = 0;
    expect(await moderation.lookInto('mod', about('ben'))).toBe(true);
    expect(hub.isHidden('mod')).toBe(true);
    expect(mod.heard).toMatchObject([
      { type: 'ghost', hidden: true },
      { type: 'follow', camp: { code: 'BCDFGH' } },
    ]);
    // They get there as their game takes them, still hidden
    hub.leave('mod');
    moderation.leave('mod');
    const there = visit('mod', annas, { player: 'mod there' });
    annas.setRole('mod there', 'moderator');
    annas.haunt('mod there', { hidden: true });
    moderation.arrive('mod there');
    expect(there.heard.at(-1)?.type).toBe('correct');
    expect(moderation.listens('mod there')).toBe(true);
    expect(moderation.listens('anna')).toBe(false);

    // Showing themselves ends it, and so do another report, going to someone else and the report being done
    const look = () => moderation.lookInto('mod there', about('ben'));
    moderation.handle('mod there', { type: 'ghost', hidden: false });
    expect(moderation.listens('mod there')).toBe(false);
    await look();
    expect(await moderation.lookInto('mod there', about('anna'))).toBe(true);
    expect([annas.isHidden('mod there'), moderation.listens('mod there')]).toEqual([true, false]);
    await look();
    moderation.handle('mod there', { type: 'go-to', to: 'anna' });
    expect(moderation.listens('mod there')).toBe(false);
    await look();
    given.length = 0;
    await moderation.handleReport(visitorOf('mod'), about('ben'));
    expect(given).toEqual(['mod there false']);
    // Nor once it's over
    expect(await look()).toBe(false);
  });

  test('developers pick game moderators by name, who can start right away', async () => {
    const dev = visit('dev');
    const mod = visit('mod');
    const anna = visit('anna');
    visit('guest');
    const pick = (by: Who, player: string, name: string) => moderation.pickGameModerator(visitorOf(by), player, name);
    expect(await pick('dev', 'guest', 'guest')).toBe('guest');
    expect(await pick('dev', 'nobody', 'nobody')).toBe('gone');
    for (const name of ['', ' ', 'ann', 'ben']) expect(await pick('dev', 'anna', name)).toBe('name');
    for (const who of ['mod', 'anna', 'ben'] as const) expect(await pick(who, 'anna', 'anna')).toBe('forbidden');
    expect(await store.isGameModerator({ discordId: 'discord anna', steamId: null })).toBe(false);

    expect(await pick('dev', 'anna', ' Anna ')).toBe('done');
    expect(anna.heard.slice(-2)).toMatchObject([
      { type: 'role', role: 'moderator', mayChange: false, isNew: true },
      { type: 'reports' },
    ]);
    // Everyone else who looks after the game hears of it
    for (const { heard } of [dev, mod])
      expect(heard.at(-1)).toMatchObject({ type: 'game-moderator', on: true, name: 'anna', by: 'dev' });
    const { moderators, playing } = await moderation.answer(visitorOf('dev'));
    expect(moderators.map(({ name }) => name)).toEqual(['mod', 'anna']);
    // Two of them may have the same name, the same look and be at the same camp
    const [{ at }] = (await sql`SELECT created_at AS at FROM accounts WHERE id = ${people.anna}`) as [{ at: Date }];
    expect(playing.find(({ name }) => name === 'anna')?.since).toBe(at.getTime());
    expect(playing.find(({ name }) => name === 'guest')).not.toHaveProperty('since');
    const forMods = (await moderation.answer(visitorOf('mod'))).playing;
    expect(forMods.some((one) => 'since' in one)).toBe(false);
    expect(await moderation.dropGameModerator(visitorOf('mod'), people.anna)).toBe(false);
    expect(await store.isGameModerator({ discordId: 'discord anna', steamId: null })).toBe(true);
    expect(
      await Promise.all((['dev', 'mod', 'anna', 'ben'] as const).map((who) => moderation.isStaff(people[who]))),
    ).toEqual([true, true, true, false]);
    expect(await moderation.dropGameModerator(visitorOf('dev'), people.anna)).toBe(true);
    expect(anna.heard.at(-1)).toMatchObject({ type: 'role', role: null });
    expect(mod.heard.at(-1)).toMatchObject({ type: 'game-moderator', on: false, name: 'anna', by: 'dev' });
    expect(await store.isGameModerator({ discordId: 'discord anna', steamId: null })).toBe(false);

    // In the menu they are nothing anymore, either
    const heard: ServerEvent[] = [];
    moderation.wait({ ...person('mod'), send: (event) => void heard.push(event), close: () => {} });
    await moderation.dropGameModerator(visitorOf('dev'), people.mod);
    await pick('dev', 'anna', 'anna');
    expect(heard.map(({ type }) => type)).toEqual(['bars']);
  });

  test('making someone what they are already is nothing to write down', async () => {
    visit('dev');
    const mod = visit('mod');
    visit('anna');
    const pick = () => moderation.pickGameModerator(visitorOf('dev'), 'anna', 'anna');
    const drop = (who: Who) => moderation.dropGameModerator(visitorOf('dev'), people[who]);
    await drop('ben');
    expect(await Promise.all([pick(), pick()])).toEqual(['done', 'done']);
    await Promise.all([drop('anna'), drop('anna')]);
    await Bun.sleep(100);
    const actions = (await moderation.history(null, '', null)).events.map(({ action }) => action);
    expect(actions).toEqual(['drop-game-moderator', 'pick-game-moderator']);
    expect(mod.heard.filter(({ type }) => type === 'game-moderator').length).toBe(2);
  });

  test('what those who look after the game do is kept, once', async () => {
    const dev = visit('dev');
    visit('mod');
    visit('anna');
    const read = async (...asked: Partial<Parameters<Moderation['history']>>) => {
      // Some of it is written down on the side
      await Bun.sleep(100);
      return moderation.history(asked[0] ?? null, asked[1] ?? '', asked[2] ?? null);
    };
    const actions = async (...asked: Parameters<typeof read>) =>
      (await read(...asked)).events.map(({ action }) => action);

    visit('ben');
    await act('mod', 'ben', 'chat', 24);
    const [ban] = (await moderation.answer(visitorOf('mod'))).measures;
    await moderation.lift(visitorOf('dev'), ban?.id ?? '');
    expect(await moderation.report(people.anna, 'ben', { reason: 'spam', note: 'Too much' })).toBe('done');
    const [report] = (await moderation.answer(visitorOf('mod'))).reports;
    expect(await actions()).toEqual(['lift', 'measure']);
    await moderation.handleReport(visitorOf('mod'), report?.id ?? '');
    moderation.handle('mod', { type: 'announce', text: 'Not for moderators' });
    moderation.handle('dev', { type: 'announce', text: 'The server restarts soon' });
    await read();
    await moderation.pickGameModerator(visitorOf('dev'), 'anna', 'anna');
    await read();
    await moderation.dropGameModerator(visitorOf('dev'), people.anna);
    const { events, next } = await read();
    expect(next).toBeNull();
    expect(events).toMatchObject([
      { action: 'drop-game-moderator', by: 'dev', whom: { name: 'anna' } },
      { action: 'pick-game-moderator', by: 'dev', whom: { name: 'anna' } },
      { action: 'announce', by: 'dev', whom: null, note: 'The server restarts soon' },
      { action: 'report', by: 'mod', whom: { name: 'ben', isGuest: false }, reason: 'spam', note: 'Too much' },
      { action: 'lift', by: 'dev', measure: 'chat', whom: { name: 'ben' } },
      { action: 'measure', by: 'mod', measure: 'chat', whom: { name: 'ben' }, reason: 'insults' },
    ]);
    expect(events[5]?.until).toBeGreaterThan(clock.now);
    // Measures and reports are only where they always were
    const [kept] = await sql`SELECT count(*)::int AS count FROM staff_actions`;
    expect(kept).toEqual({ count: 3 });

    expect(await actions('players')).toEqual(['lift', 'measure']);
    expect(await actions('reports')).toEqual(['report']);
    expect(await actions('others')).toEqual(['drop-game-moderator', 'pick-game-moderator', 'announce']);
    expect(await actions(null, 'BEN')).toEqual(['report', 'lift', 'measure']);
    expect(await actions('players', 'dev')).toEqual(['lift']);
    expect(await actions(null, '%')).toEqual([]);

    // Being unseen is one visit, however often they show themselves in between
    const hide = (hidden: boolean) => moderation.handle('dev', { type: 'ghost', hidden });
    for (const hidden of [true, true, false, true]) hide(hidden);
    expect(dev.types()).toContain('ghost');
    expect((await read('unseen')).events).toMatchObject([{ action: 'unseen', by: 'dev', camp: "Everyone's camp" }]);
    hide(false);
    clock.now += 11 * 60_000;
    moderation.goOn();
    hide(true);
    expect(await actions('unseen')).toEqual(['unseen', 'unseen']);

    // Names stay after an account is gone, as they do on the other tabs
    await sql`DELETE FROM accounts WHERE id = ${people.dev}`;
    expect((await read('others')).events[0]).toMatchObject({ by: 'dev' });
    await sql`UPDATE staff_actions SET created_at = now() - interval '366 days' WHERE action = 'announce'`;
    await store.clean();
    expect(await actions('others')).toEqual(['drop-game-moderator', 'pick-game-moderator']);
  });

  test("nothing vanishes from what was changed at everyone's camp by changing it back", async () => {
    visit('dev');
    const change = (before: string, after: string) => moderation.noteEdits('dev', [{ what: 'weather', before, after }]);
    change('clear', 'storm');
    change('storm', 'clear');
    const { events } = await moderation.history(null, '', null);
    expect(events).toMatchObject([
      {
        action: 'edit',
        by: 'dev',
        edits: [
          { what: 'weather', before: 'clear', after: 'storm' },
          { what: 'weather', before: 'storm', after: 'clear' },
        ],
      },
    ]);
  });

  test('a long history comes in parts, with nothing twice or left out', async () => {
    // Many of them at the very same time
    await sql`
      INSERT INTO staff_actions (id, action, taken_by, note, edits, created_at)
      SELECT gen_random_uuid(), 'announce', 'dev', 'Number ' || n, '[]', now() - make_interval(secs => n / 10)
      FROM generate_series(1, 120) n`;
    const seen: string[] = [];
    const sizes: number[] = [];
    for (let before: string | null = null; ;) {
      const part = await moderation.history(null, '', before);
      seen.push(...part.events.map(({ id }) => id));
      sizes.push(part.events.length);
      if (!part.next) break;
      before = part.next;
    }
    expect(sizes).toEqual([50, 50, 20]);
    expect(new Set(seen).size).toBe(120);
  });

  test('owners send others out of their camp, and keep them out', async () => {
    const { team, camps } = teamOf();
    const doors = new Doors(database, moderation, team, () => clock.now);
    await camps.create(people.anna, details, []);
    const place = await team.placeOf(people.anna, null);
    if (!place) throw new Error('She has just made it');
    const annas = place.camp;
    visit('anna', annas);
    visit('mod', annas);
    const ben = visit('ben', annas, { browser: 'bens' });
    const guest = visit('guest', annas, { browser: 'guests' });
    expect(await team.placeOf(people.ben, null)).toBeNull();
    expect(await team.placeOf(people.ben, annas.about.code)).toBeNull();
    expect(await doors.sendOut(people.anna, place, 'anna', false)).toBe('gone');
    expect(await doors.sendOut(people.anna, place, 'mod', false)).toBe('staff');
    expect(await doors.sendOut(people.anna, place, 'guest', false)).toBe('done');
    expect(guest.seen.closed).toBe(CLOSE_KICKED);
    expect(await doors.isShut(annas, person('guest', { browser: 'guests' }))).toBe(false);

    expect(await doors.sendOut(people.anna, place, 'ben', true)).toBe('done');
    expect(ben.seen.closed).toBe(CLOSE_BLOCKED);
    visit('guest', annas, { browser: 'guests' });
    expect(await doors.sendOut(people.anna, place, 'guest', true)).toBe('done');
    expect(await doors.isShut(annas, person('ben'))).toBe(true);
    expect(await doors.isShut(annas, person('guest', { browser: 'bens' }))).toBe(true);
    expect(await doors.isShut(annas, person('guest', { browser: 'guests' }))).toBe(true);
    expect(await doors.isShut(hub, person('ben'))).toBe(false);

    const list = await doors.list(place);
    expect(list).toMatchObject([
      { name: 'guest', isGuest: true },
      { name: 'ben', isGuest: false },
    ]);
    for (const { id } of list) await doors.letIn(people.anna, place, id);
    expect(await doors.list(place)).toEqual([]);
    expect(await doors.isShut(annas, person('ben'))).toBe(false);
    expect(await doors.isShut(annas, person('guest', { browser: 'guests' }))).toBe(false);
  });

  test('only those who look after the game get to see and do anything', async () => {
    const { team } = teamOf();
    const doors = new Doors(database, moderation, team);
    const without = new Set<Who>();
    const visitors = {
      origin: ORIGIN,
      visitorOf: async (request: Request) => {
        const who = request.headers.get('Who') as Who | null;
        return who && { ...visitorOf(who), role: without.has(who) ? null : visitorOf(who).role };
      },
      accountOf: async (request: Request) => people[request.headers.get('Who') as Who] ?? null,
    };
    const server = Bun.serve({ port: 0, routes: moderationRoutes(moderation, doors, team, visitors) });
    const ask = async (who: Who | null, method: string, path: string, body?: unknown, origin = ORIGIN) => {
      const response = await fetch(new URL(path, server.url), {
        method,
        headers: { Origin: origin, ...(who && { Who: who }) },
        ...(body !== undefined && { body: body instanceof ReadableStream ? body : JSON.stringify(body) }),
      });
      return response.status;
    };
    const histories = [];
    for (const who of [null, 'anna', 'mod', 'dev'] as const)
      histories.push(await ask(who, 'GET', '/api/moderation/history?kind=players&name=b'));
    expect(histories).toEqual([404, 404, 200, 200]);
    expect(await ask('mod', 'GET', '/api/moderation/history?before=yesterday')).toBe(400);
    visit('ben');
    const ban = { player: 'ben', ...asked('game') };
    const statuses = [];
    for (const who of [null, 'anna', 'mod', 'dev'] as const) statuses.push(await ask(who, 'GET', '/api/moderation'));
    expect(statuses).toEqual([404, 404, 200, 200]);
    expect(await ask('anna', 'POST', '/api/moderation/measures', ban)).toBe(404);
    expect(await ask('mod', 'POST', '/api/moderation/measures', ban, 'http://elsewhere.test')).toBe(403);
    expect(await ask('mod', 'POST', '/api/moderation/measures', { ...ban, hours: 5 })).toBe(400);
    expect(await ask('mod', 'POST', '/api/moderation/game-moderators', { player: 'ben', name: 'ben' })).toBe(403);
    // Games from before have a button for that which doesn't ask for the name, so it doesn't work anymore
    expect(await ask('dev', 'POST', '/api/moderation/moderators', { player: 'ben' })).toBe(404);
    expect(await ask('dev', 'POST', '/api/moderation/game-moderators', { player: 'ben' })).toBe(400);
    expect(await ask('mod', 'DELETE', `/api/moderation/moderators/${people.mod}`)).toBe(403);
    expect(letsIn(person('ben'))).toBe(true);
    expect(await ask('mod', 'POST', '/api/moderation/measures', ban)).toBe(200);
    expect(letsIn(person('ben'))).toBe(false);
    expect(await ask(null, 'POST', '/api/reports', { player: 'ben', reason: 'spam' })).toBe(400);

    visit('anna');
    visit('mod');
    await moderation.report(people.anna, 'mod', { reason: 'voice', note: '' });
    const report = (await moderation.answer(visitorOf('dev'))).reports[0]?.id ?? '';
    const path = `/api/moderation/reports/${report}/sound`;
    expect(await ask('mod', 'GET', path)).toBe(404);
    await moderation.keepSound(report, new Uint8Array([1]));
    const heard = [];
    for (const who of [null, 'ben', 'anna', 'mod', 'dev'] as const) heard.push(await ask(who, 'GET', path));
    expect(heard).toEqual([404, 404, 404, 200, 200]);

    // What they may count is what they are once all of it is there, not when they began to send it
    const late = [
      ['mod', '/api/moderation/measures', { player: 'anna', ...asked('chat') }],
      ['dev', '/api/moderation/game-moderators', { player: 'anna', name: 'anna' }],
    ] as const;
    for (const [who, to, said] of late) {
      without.delete(who);
      const { body, finish } = sendSlowly(said);
      const answered = ask(who, 'POST', to, body);
      await Bun.sleep(100);
      without.add(who);
      finish();
      expect(await answered).toBe(404);
    }
    expect(moderation.mayWrite('anna')).toBe(true);
    expect(await store.isGameModerator({ discordId: 'discord anna', steamId: null })).toBe(false);
    await server.stop(true);
  });
});
