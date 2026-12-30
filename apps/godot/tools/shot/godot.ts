// bun tools/shot/godot.ts '{"name":"fire","camera":[0,3,8],"at":[0,1,0],"time":"evening"}' [res://scene.tscn]: how the game looks
// from there, as build/shots/<name>.png. --no-export takes what was exported last.
import { mkdirSync } from 'node:fs';
import { chromium } from '../../../../branding/src/node_modules/playwright-core';
import { complete, read, ROOT } from './spec';

const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const OUT = `${ROOT}/build/shot-web`;
const scene = process.argv.find((one) => one.startsWith('res://'));
mkdirSync(OUT, { recursive: true });
mkdirSync(`${ROOT}/build/shots`, { recursive: true });
if (!process.argv.includes('--no-export')) {
  const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--export-debug', 'Web with tests', `${OUT}/index.html`]);
  const problems = `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line));
  if (problems.length) console.log(problems.join('\n'));
}
const server = Bun.serve({
  port: 0,
  hostname: '127.0.0.1',
  async fetch(request) {
    const { pathname } = new URL(request.url);
    const file = Bun.file(`${OUT}${pathname === '/' ? '/index.html' : pathname}`);
    if (!(await file.exists())) return new Response(null, { status: 404 });
    return new Response(file);
  },
});
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist'] });
for (const given of await read()) {
  const spec = complete(given);
  const page = await browser.newPage({ viewport: { width: spec.width, height: spec.height } });
  const args = ['--', `--shot=${JSON.stringify(spec)}`, ...(scene ? [`--scene=${scene}`] : [])];
  await page.route('**/index.html', async (route) => {
    const text = await (await route.fetch()).text();
    await route.fulfill({ body: text.replace('"args":[]', `"args":${JSON.stringify(args)}`), contentType: 'text/html' });
  });
  let isReady = false;
  let isBroken = false;
  page.on('console', (message) => {
    const text = message.text();
    if (text.startsWith('SHOT')) isReady = true;
    else if (!/^Godot Engine|OpenGL API|^\s*$|^Build config|404/.test(text)) console.log(text);
  });
  page.on('pageerror', (error) => {
    isBroken = true;
    console.log('page:', error.message);
  });
  await page.goto(`${server.url}index.html`);
  for (let i = 0; i < 300 && !isReady && !isBroken; i++) await Bun.sleep(100);
  if (!isReady) console.log('It never said SHOT: see game/shot.gd');
  const path = `${ROOT}/build/shots/${given.name}.png`;
  // Only the game itself takes this away, not the scenes for tests
  await page.addStyleTag({ content: '#loading { display: none }' });
  await page.screenshot({ path });
  await page.close();
  console.log(path);
}
await browser.close();
await server.stop(true);
process.exit();
