import { SQL } from 'bun';
import { afterAll, beforeAll, describe, expect, test } from 'bun:test';

import { randomLook } from '@campfire/shared';

import { Camp } from './camp';
import { CampKeeper } from './camp-keeper';
import { openDatabase } from './database';

/** These need a database of their own, which they empty: see the README. */
const url = Bun.env['TEST_DATABASE_URL'];

describe.skipIf(!url)('camp keeper', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, accounts, camps, migrations`;
  });
  afterAll(async () => {
    await Promise.all([database.close(), sql.close()]);
  });

  function open() {
    const camp = new Camp();
    camp.join('anna', { type: 'join', name: 'anna', look: randomLook() }, () => {});
    return { camp, keeper: new CampKeeper(camp, database, 'test') };
  }

  test('nothing is saved until someone changes the camp', async () => {
    const { keeper } = open();
    await keeper.update();
    expect((await sql`SELECT * FROM camps`).length).toBe(0);
  });

  test('a camp is the same after a restart, unless it was changed before that was known', async () => {
    const first = open();
    await first.keeper.update();
    first.camp.handle('anna', { type: 'weather', change: 'snow' });
    first.camp.handle('anna', { type: 'time', moves: false });
    await first.keeper.update();

    const second = open();
    await second.keeper.update();
    expect(second.camp.state).toMatchObject({ weather: { picked: 'snow' }, time: { moves: false } });
    expect(second.camp.state.time.hour).toBe(first.camp.state.time.hour);

    const third = open();
    third.camp.handle('anna', { type: 'weather', change: 'rain' });
    await third.keeper.update();
    expect(third.camp.state).toMatchObject({ weather: { picked: 'rain' }, time: { moves: true } });
    const fourth = open();
    await fourth.keeper.update();
    expect(fourth.camp.state).toMatchObject({ weather: { picked: 'rain' }, time: { moves: true } });
  });
});

test('a camp stays open without its database', async () => {
  const camp = new Camp();
  const failed = { get: () => Promise.reject(new Error('gone')), close: () => Promise.resolve() };
  const { error } = console;
  console.error = () => {};
  await new CampKeeper(camp, failed, 'test').update();
  console.error = error;
  expect(camp.size).toBe(0);
});
