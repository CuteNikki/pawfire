import { expect, test } from 'bun:test';

import {
  Land,
  openSky,
  parseClientEvent,
  randomLook,
  type CampAbout,
  type CampDetails,
  type LandSeed,
} from '@campfire/shared';

import { Camp } from './camp';
import type { CampStore } from './camp-store';
import { Camps } from './camps';
import { Islands } from './islands';

/** How long an island takes here, in ms, and how often the server looks whose turn it is. */
const TAKES = 350;
const TICK = 50;
const details: CampDetails = {
  name: 'Cozy corner',
  isPublic: true,
  accountsOnly: false,
  voice: true,
  size: 4,
  tags: [],
  island: 'huge',
  seed: 1,
};
const about: CampAbout = { ...details, code: 'BCDFGH' };
const withSeed = (seed: number) => ({ ...details, seed });

function begin() {
  const clock = { now: 0 };
  const islands = new Islands(() => clock.now);
  const made: number[] = [];
  const open = () => {
    const camp = new Camp(undefined, undefined, undefined, about, { account: 'anna' });
    let { seed } = camp.about;
    camp.onEdit = () => {
      if (camp.about.seed === seed) return;
      made.push((seed = camp.about.seed));
      clock.now += TAKES;
    };
    return camp;
  };
  /** As if the owner had picked it at the camp or in the menu. */
  const pick = (camp: Camp, details: CampDetails) => islands.pick(camp, details, (rest) => camp.change(rest, []));
  const pass = (ms: number) => {
    for (const end = clock.now + ms; clock.now < end; clock.now += TICK) islands.goOn();
  };
  return { islands, made, open, pick, pass, clock };
}

test('whoever picks many islands at once gets the last one, and the server goes on meanwhile', () => {
  const { islands, made, open, pick, pass, clock } = begin();
  const camp = open();
  for (let seed = 2; seed <= 41; seed++) pick(camp, withSeed(seed));
  expect(made).toEqual([2]);
  expect(clock.now).toBe(TAKES);
  expect(islands.wantedAt(camp)).toEqual({ island: 'huge', seed: 41 });
  pass(2000);
  expect(made).toEqual([2, 41]);
  expect(islands.wantedAt(camp)).toBeNull();
});

test('someone who never stops takes only a part of the time', () => {
  const { made, open, pick, clock } = begin();
  const camp = open();
  const minute = 60_000;
  for (let seed = 2; clock.now < minute; seed++, clock.now += TICK) pick(camp, withSeed(seed));
  // Those at once, and then one every three seconds
  expect(made.length).toBeLessThanOrEqual(5 + minute / 3000);
  // Many of them at once don't take more than a third
  const camps = Array.from({ length: 30 }, open);
  const before = made.length;
  for (const end = clock.now + minute; clock.now < end; clock.now += TICK)
    for (const one of camps) pick(one, withSeed(clock.now + 1));
  expect((made.length - before) * TAKES).toBeLessThanOrEqual(minute / 3 + TAKES);
});

test('an island every few seconds is there right away, for as long as someone likes', () => {
  const { made, open, pick, pass } = begin();
  const camp = open();
  for (let seed = 2; seed <= 100; seed++) {
    pick(camp, withSeed(seed));
    expect(made.at(-1)).toBe(seed);
    pass(3000 - TAKES);
  }
});

test('whoever goes back to the island they are on stays there', () => {
  const { made, open, pick, pass } = begin();
  const camp = open();
  pick(camp, withSeed(2));
  pick(camp, withSeed(3));
  pick(camp, withSeed(2));
  pass(10_000);
  expect(made).toEqual([2]);
});

test('only the island waits, and nothing else that changes meanwhile is lost', () => {
  const { islands, made, open, pick, pass } = begin();
  const camp = open();
  pick(camp, withSeed(2));
  // At once, although the island isn't there yet
  pick(camp, { ...withSeed(3), size: 8 });
  expect(camp.about).toMatchObject({ seed: 2, size: 8 });
  // The menu at the camp still says 2 with everything, and the owner's own menu says 3 already
  pick(camp, { ...withSeed(2), size: 8, name: 'Foxes' });
  expect(islands.wantedAt(camp)).toEqual({ island: 'huge', seed: 3 });
  pick(camp, { ...withSeed(3), size: 8, name: 'Foxes', tags: ['chill'] });
  expect(islands.wantedAt(camp)).toEqual({ island: 'huge', seed: 3 });
  // As when a camp moderator does it
  camp.change({ ...camp.about, name: 'Otters' }, []);
  pass(10_000);
  expect(made).toEqual([2, 3]);
  expect(camp.about).toEqual({ ...about, seed: 3, size: 8, name: 'Otters', tags: ['chill'] });
});

test('while an island is made elsewhere, everything goes on, and only the last one that was picked is made after it', async () => {
  const clock = { now: 0 };
  const orders: { seed: number; done: (land: Land | null) => void }[] = [];
  const islands = new Islands(
    () => clock.now,
    ({ seed }) => new Promise((done) => void orders.push({ seed, done })),
  );
  const camp = new Camp(undefined, undefined, undefined, { ...about, island: 'small' }, { account: 'anna' });
  camp.prepare(new Land({ size: 'small', seed: 1 }));
  camp.join('anna', { type: 'join', name: 'Anna', look: randomLook(), camp: 'BCDFGH', browser: null }, () => {});
  const pick = (seed: number, where = camp) =>
    islands.pick(where, { ...details, island: 'small', seed }, (rest) => where.change(rest, []));
  /** The next one is there. */
  const finish = async (land: Land | null) => {
    orders.at(-1)?.done(land);
    await Bun.sleep(0);
    islands.goOn();
  };

  for (let seed = 2; seed <= 9; seed++) pick(seed);
  expect([camp.about.seed, orders.map(({ seed }) => seed)]).toEqual([1, [2]]);
  expect(islands.wantedAt(camp)).toMatchObject({ seed: 9 });
  const second = new Land({ size: 'small', seed: 2 });
  await finish(second);
  expect(camp.about.seed).toBe(2);
  expect(camp.land).toBe(second);
  expect(orders.map(({ seed }) => seed)).toEqual([2, 9]);
  // They stay after all
  pick(2);
  await finish(new Land({ size: 'small', seed: 9 }));
  expect([camp.about.seed, islands.wantedAt(camp)]).toEqual([2, null]);
  // Without one, it's made here
  pick(3);
  await finish(null);
  expect([camp.about.seed, camp.land.seed]).toEqual([3, 3]);

  // Whoever never stops doesn't keep the others waiting
  const other = new Camp(undefined, undefined, undefined, { ...about, island: 'small' }, { account: 'ben' });
  other.prepare(new Land({ size: 'small', seed: 1 }));
  other.join('ben', { type: 'join', name: 'Ben', look: randomLook(), camp: 'BCDFGH', browser: null }, () => {});
  pick(4);
  pick(50, other);
  pick(5);
  await finish(new Land({ size: 'small', seed: 4 }));
  expect(orders.slice(-2).map(({ seed }) => seed)).toEqual([4, 50]);
}, 15_000);

/** Anna's camp, which Ben helps with. */
async function openAnnas() {
  const clock = { now: 0 };
  const stored = { id: 'id', owner: 'anna', campModerators: ['ben'], about, sky: openSky(0, new Date()) };
  const store = {
    byOwner: async (account: string) => (account === 'anna' ? stored : null),
    byCode: async () => stored,
    save: async () => {},
    everyones: async () => null,
    saveEveryones: async () => {},
  } as unknown as CampStore;
  const orders: number[] = [];
  const make = async (seed: LandSeed) => {
    orders.push(seed.seed);
    return new Land(seed);
  };
  const camps = new Camps(store, true, () => clock.now, make);
  const camp = await camps.find('BCDFGH');
  if (!camp) throw new Error('There is no camp');
  return { clock, camps, camp, orders };
}

test('the island still comes when someone changes something else twice before the answer', () => {
  const { islands, made, open, pick, pass } = begin();
  const camp = open();
  pick(camp, withSeed(2));
  pick(camp, withSeed(3));
  for (let times = 0; times < 3; times++) pick(camp, { ...withSeed(2), size: 8 });
  expect(islands.wantedAt(camp)).toEqual({ island: 'huge', seed: 3 });
  pass(10_000);
  expect(made).toEqual([2, 3]);
  expect(camp.about).toMatchObject({ seed: 3, size: 8 });
});

test("a camp's owner gets the last island they picked, from the menu and at the camp, and nobody else picks any", async () => {
  const { clock, camps, camp, orders } = await openAnnas();
  const pickAs = (account: string, seed: number) =>
    camps.changeFrom(camp, account, account, { type: 'details', details: { ...details, island: 'small', seed } });

  // Nobody is there yet, so none of these is really made
  for (let seed = 2; seed <= 6; seed++)
    expect(await camps.own('anna', withSeed(seed))).toMatchObject({ camp: { seed } });
  for (let seed = 7; seed <= 20; seed++) pickAs('anna', seed);
  // Their menu already knows, and what else they change comes right away
  const own = await camps.own('anna', null, [{ type: 'weather', change: 'snow' }]);
  expect(own).toMatchObject({ camp: { island: 'small', seed: 20 }, sky: { weather: { picked: 'snow' } } });
  expect(camp.about.seed).toBe(6);
  // It comes although the camp would have closed by then
  clock.now += 61_000;
  camps.goOn();
  camps.move();
  expect(await camps.find('BCDFGH')).toBe(camp);
  expect(camp.about).toMatchObject({ island: 'small', seed: 20 });

  // Whoever comes doesn't have to wait here for its island, nor does anyone else
  expect(camp.unmade).toEqual({ size: 'small', seed: 20 });
  await camps.ready(camp);
  expect(orders).toEqual([20]);
  expect(camp.land.seed).toBe(20);
  await camps.ready(camp);
  expect(orders).toEqual([20]);

  // Someone who helps can change its name, but not where it is
  const look = randomLook();
  camp.join('ben', { type: 'join', name: 'Ben', look, camp: 'BCDFGH', browser: null }, () => {}, 'ben');
  camps.changeFrom(camp, 'ben', 'ben', { type: 'details', details: { ...details, name: 'Our corner', seed: 100 } });
  expect(camp.about).toMatchObject({ name: 'Our corner', island: 'small', seed: 20 });
});

test('what someone changes comes with an old island when the last one waits, and that one still comes', async () => {
  const { clock, camps, camp } = await openAnnas();
  /** As the game sends it, which has seen nothing of what changed since the camp opened. */
  const send = (changes: Partial<CampDetails>) => {
    const event = parseClientEvent(
      JSON.stringify({ type: 'details', details: { ...details, ...changes, changed: Object.keys(changes) } }),
    );
    if (event?.type !== 'details') throw new Error('It is not read');
    camps.changeFrom(camp, 'anna', 'anna', event);
  };
  camp.join(
    'anna',
    { type: 'join', name: 'Anna', look: randomLook(), camp: 'BCDFGH', browser: null },
    () => {},
    'anna',
  );
  send({ island: 'small', seed: 2 });
  for (let seed = 3; seed <= 10; seed++) send({ seed });
  // Twice, as when someone clicks again before the answer
  for (const change of [{ voice: false }, { size: 8 }, { size: 8 }, { name: 'Foxes' }]) send(change);
  const [own] = await Promise.all([
    camps.own('anna', { ...details, tags: ['chill'] }, [], ['tags']),
    camps.own('anna', { ...details, isPublic: false }, [], ['isPublic']),
  ]);
  expect(own).toMatchObject({ camp: { island: 'small', seed: 10 } });
  clock.now += 30_000;
  camps.move();
  const changed: Partial<CampDetails> = { name: 'Foxes', isPublic: false, voice: false, size: 8, tags: ['chill'] };
  expect(camp.about).toEqual({ ...about, ...changed, island: 'small', seed: 10 });
});
