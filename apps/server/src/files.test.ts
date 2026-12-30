import { afterAll, beforeAll, expect, test } from 'bun:test';
import { mkdtemp, rm } from 'node:fs/promises';
import { connect } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { openFiles } from './files';

const LARGE = 30_000_000;
let above: string;
let server: Bun.Server<undefined>;
beforeAll(async () => {
  above = await mkdtemp(join(tmpdir(), 'pawfire-files-'));
  const folder = join(above, 'dist');
  await Bun.write(join(above, 'secret.txt'), 'secret');
  await Bun.write(join(folder, 'index.html'), '<p>game</p>');
  await Bun.write(join(folder, '.builds.json'), '[]');
  await Bun.write(join(folder, 'assets/index-abc.js'), 'plain');
  await Bun.write(join(folder, 'assets/index-abc.js.gz'), Bun.gzipSync('squeezed'));
  // More than fits into what the system keeps for a connection
  await Bun.write(join(folder, 'assets/sounds.pck'), new Uint8Array(LARGE));
  const files = await openFiles(folder);
  server = Bun.serve({
    port: 0,
    // Bun only looks every 4 s
    idleTimeout: 4,
    fetch: (request, self) => files(request, self) ?? new Response('Not found', { status: 404 }),
  });
});
afterAll(async () => {
  await server.stop();
  await rm(above, { recursive: true });
});
const get = (path: string, encoding = 'identity', method = 'GET') =>
  fetch(new URL(path, server.url), { method, headers: { 'Accept-Encoding': encoding } });

test('hands out the page and what belongs to it', async () => {
  const page = await get('/?camp=abc');
  expect([page.status, await page.text(), page.headers.get('Cache-Control')]).toEqual([200, '<p>game</p>', 'no-store']);
  expect(page.headers.get('Content-Type')).toStartWith('text/html');
  const script = await get('/assets/index-abc.js');
  expect([await script.text(), script.headers.get('Cache-Control')]).toEqual([
    'plain',
    'public, max-age=31536000, immutable',
  ]);
  expect(script.headers.get('Content-Type')).toStartWith('text/javascript');
});

test('takes the compressed copy for browsers that can read it', async () => {
  const script = await get('/assets/index-abc.js', 'gzip, br');
  expect([script.headers.get('Content-Encoding'), await script.text()]).toEqual(['gzip', 'squeezed']);
  expect(script.headers.get('Content-Type')).toStartWith('text/javascript');
});

test('has nothing else', async () => {
  for (const path of [
    '/nothing.js',
    '/.builds.json',
    '/assets',
    '/assets/',
    '/../secret.txt',
    '/%2e%2e/secret.txt',
    '/..%2fsecret.txt',
  ])
    expect((await get(path)).status).toBe(404);
  expect((await get('/', 'identity', 'POST')).status).toBe(404);
});

test('waits for whoever takes nothing of a download for a while, but not for a connection that is not used', async () => {
  const began = performance.now();
  /** Reads a file, but not for a while in the middle of it. Then the connection stays open until the server closes it. */
  const read = async (path: string, pause: number) => {
    const socket = connect(Number(server.port), server.hostname);
    socket.write(`GET ${path} HTTP/1.1\r\nHost: game.test\r\n\r\n`);
    let size = 0;
    socket.on('data', ({ length }) => {
      if (!size && pause) {
        socket.pause();
        setTimeout(() => socket.resume(), pause);
      }
      size += length;
      if (size > LARGE) socket.end();
    });
    await new Promise((closed) => socket.on('close', closed).on('error', () => {}));
    return { size, after: performance.now() - began };
  };
  const [large, small] = await Promise.all([read('/assets/sounds.pck', 12_000), read('/', 0)]);
  expect(large.size).toBeGreaterThan(LARGE);
  expect(small.after).toBeLessThan(11_000);
}, 30_000);
