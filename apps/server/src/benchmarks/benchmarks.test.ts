import { SQL, type BunRequest } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'bun:test';

import type { Role } from '@campfire/shared';

import type { Visitors } from '../accounts/routes';
import { openDatabase } from '../database';
import { BenchmarkStore } from './benchmark-store';
import { benchmarkRoutes, parseBenchmark } from './routes';

const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
const REPORT = '# Pawfire benchmark (Godot), 2026-12-29 12:35 UTC\nBuild 1325\n- It runs smoothly.\n';
const pack = (text: string) => JSON.stringify({ report: Buffer.from(Bun.gzipSync(text)).toString('base64') });

describe('what is sent as a benchmark', () => {
  test('is one', () => expect(parseBenchmark(pack(REPORT))).toBe(REPORT));
  test.each([
    ['nothing', ''],
    ['something else', '{"report":5}'],
    ['not packed', JSON.stringify({ report: REPORT })],
    ['another text', pack('Hello')],
    ['with a sign that the database cannot keep', pack(`${REPORT}\0`)],
    ['small, but huge once it is unpacked', pack(REPORT + ' '.repeat(5_000_000))],
    ['huge', JSON.stringify({ report: 'A'.repeat(70_000) })],
  ])('is nothing if it is %s', (_, sent) => expect(parseBenchmark(sent)).toBeNull());
});

describe.skipIf(!url)('shared benchmarks', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  const store = new BenchmarkStore(database);
  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, benchmarks, accounts, migrations`;
    await database.get();
  });
  beforeEach(async () => {
    await sql`DELETE FROM benchmarks`;
  });
  afterAll(async () => {
    await Promise.all([database.close(), sql.close()]);
  });

  let role: Role | null = null;
  const visitors = {
    origin: ORIGIN,
    visitorOf: async () => ({ id: 'someone', discordId: 'someone', role }),
  } as unknown as Visitors;
  const ask = async (
    method: 'GET' | 'POST' | 'DELETE',
    id = '',
    body?: string,
    { origin = ORIGIN, address = null as string | null, routes = benchmarkRoutes(store, visitors) } = {},
  ) => {
    const handler = routes[id ? '/api/benchmarks/:id' : '/api/benchmarks']![method]!;
    const request = new Request(`${ORIGIN}/api/benchmarks/${id}`, {
      method,
      headers: { Origin: origin },
      ...(body !== undefined && { body }),
    });
    const found = await handler(Object.assign(request, { params: { id } }) as unknown as BunRequest, {
      requestIP: () => (address === null ? null : { address }),
    });
    return { status: found.status, body: await found.json() };
  };

  test('everyone can share one, and only developers read and delete it', async () => {
    role = null;
    expect((await ask('POST', '', pack(REPORT))).status).toBe(200);
    expect((await ask('POST', '', pack(REPORT), { origin: 'http://other.test' })).status).toBe(403);
    expect((await ask('POST', '', '{}')).status).toBe(400);
    const [there] = await store.list();
    for (const other of [null, 'moderator'] as const) {
      role = other;
      expect((await ask('GET')).status).toBe(404);
      expect((await ask('GET', there!.id)).status).toBe(404);
      expect((await ask('DELETE', there!.id)).status).toBe(404);
    }
    role = 'developer';
    expect((await ask('GET')).body).toEqual({ benchmarks: [{ id: there!.id, at: there!.at, start: REPORT }] });
    expect((await ask('GET', there!.id)).body).toEqual({ report: REPORT });
    expect((await ask('GET', 'nonsense')).status).toBe(404);
    expect((await ask('DELETE', there!.id)).status).toBe(200);
    expect((await ask('GET', there!.id)).status).toBe(404);
  });

  test('nobody uses up what everyone else can share', async () => {
    const routes = benchmarkRoutes(store, visitors);
    const share = async (address: string | null) => (await ask('POST', '', pack(REPORT), { address, routes })).status;
    const shareMany = async (many: number, address: string | null) => {
      const all: number[] = [];
      for (let i = 0; i < many; i++) all.push(await share(address));
      return all.filter((status) => status === 200).length;
    };
    expect(await shareMany(40, '203.0.113.5')).toBe(5);
    expect(await share('203.0.113.6')).toBe(200);
    // All addresses of a home count as one
    expect((await shareMany(4, '2001:db8:1:2::1')) + (await shareMany(4, '2001:db8:1:2::2'))).toBe(5);
    // There's still an end to it, with 11 shared so far
    expect(await shareMany(40, null)).toBe(19);
    expect(await share('203.0.113.7')).toBe(429);
  });

  test('old ones go, and there are never too many', async () => {
    await sql`INSERT INTO benchmarks (id, report, created_at) VALUES (${Bun.randomUUIDv7()}, 'old', now() - interval '91 days')`;
    await sql`
      INSERT INTO benchmarks (id, report, created_at)
      SELECT gen_random_uuid(), 'one of many', now() - interval '1 day' FROM generate_series(1, 210)`;
    await store.add(REPORT);
    const all = await store.list();
    expect(all).toHaveLength(200);
    expect(all[0]!.start).toBe(REPORT);
    expect(all.some(({ start }) => start === 'old')).toBe(false);
  });
});
