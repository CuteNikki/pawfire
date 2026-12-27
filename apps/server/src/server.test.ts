import { SQL } from 'bun';
import { afterAll, beforeAll, beforeEach, describe, expect, test } from 'bun:test';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { randomLook, type ClientEvent, type ServerEvent } from '@campfire/shared';

import { openDatabase } from './database';

/** This needs a database of its own, which it empties: see the README. */
const url = Bun.env['TEST_DATABASE_URL'];
const ORIGIN = 'http://game.test';
/** How long to wait for something that comes, in ms, and for what shouldn't. */
const PATIENCE = 5000;
const MOMENT = 200;

/** With headers, which only Bun's own has. */
const Connection = WebSocket as unknown as new (url: string, options: Bun.WebSocketOptions) => WebSocket;

/** The whole server, for what only happens where all of it is put together. */
describe.skipIf(!url)('the server', () => {
  const database = openDatabase(url ?? '');
  const sql = new SQL(url ?? '');
  let folder: string;
  let server: Bun.Subprocess<'ignore', 'pipe', 'inherit'>;
  let address: string;

  beforeAll(async () => {
    await sql`DROP TABLE IF EXISTS sessions, camp_moderators, camp_history, staff_actions, camps, friends, blocks, mutes, kept_out, measures, report_sounds, reports, accounts, migrations`;
    await database.get();
    // Where nobody keeps any settings
    folder = await mkdtemp(join(tmpdir(), 'server-'));
    server = Bun.spawn([process.execPath, join(import.meta.dir, 'index.ts')], {
      cwd: folder,
      env: {
        PATH: Bun.env['PATH'],
        DATABASE_URL: url,
        PORT: '0',
        PUBLIC_URL: ORIGIN,
        DISCORD_CLIENT_ID: 'app',
        DISCORD_CLIENT_SECRET: 'secret',
        DEVELOPERS: 'dev',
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
  });
  afterAll(async () => {
    server.kill();
    await Promise.all([server.exited, database.close(), sql.close(), rm(folder, { recursive: true })]);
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
    return { id, name };
  }
  type Someone = Awaited<ReturnType<typeof person>>;
  const headersOf = (who: Someone | null) => ({ Origin: ORIGIN, ...(who && { Cookie: `session=${who.id}` }) });
  async function ask(who: Someone | null, method: string, path: string, body?: unknown) {
    const response = await fetch(new URL(`/api/${path}`, address), {
      method,
      headers: headersOf(who),
      ...(body !== undefined && { body: JSON.stringify(body) }),
    });
    return { status: response.status, body: (await response.json()) as unknown };
  }
  /** Opens a connection, which isn't at a camp until it joins one. */
  async function connect(who: Someone) {
    const socket = new Connection(new URL('/ws', address).href, { headers: headersOf(who) });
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
      does({ type: 'join', name: who.name, look: randomLook(), camp, browser: null, ...(hidden && { hidden }) });
      await until(() => get('welcome').length > 0);
      return get('welcome')[0]?.you ?? '';
    };
    return { seen, does, get, join, close: () => socket.close() };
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
});
