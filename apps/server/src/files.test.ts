import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterAll, beforeAll, expect, test } from 'bun:test';

import { openFiles } from './files';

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
  const files = await openFiles(folder);
  server = Bun.serve({ port: 0, fetch: (request) => files(request) ?? new Response('Not found', { status: 404 }) });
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
