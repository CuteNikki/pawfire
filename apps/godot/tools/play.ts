// bun tools/play.ts steps.ts [--no-export] [--release] [--cold]: plays the whole game in a browser nobody sees, on a Pawfire
// server of its own that is started here on a free port, in an empty folder, and stopped again. `steps.ts` has
// `export default async ({ open, sleep, address }) => {}`: `open(name?, options)` opens the game for one more player, and gives
// back Playwright's page with `shot(name)`, which saves build/shots/<name>.png. With `init` as an option, that script runs in the
// page before anything else does. --cold leaves out the shaders that are compiled beforehand.
import { mkdirSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { resolve } from 'node:path';
import { bots } from './bots';
import { buildShaders } from './shaders/build';
import { chromium, type Page } from '../../pawfire/branding/src/node_modules/playwright-core';

const ROOT = resolve(import.meta.dir, '..');
const PAWFIRE = resolve(ROOT, '../pawfire');
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const OUT = `${ROOT}/build/play-web`;
const steps = process.argv.slice(2).find((one) => !one.startsWith('--'));
mkdirSync(OUT, { recursive: true });
mkdirSync(`${ROOT}/build/shots`, { recursive: true });
if (!process.argv.includes('--no-export')) {
  const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, process.argv.includes('--release') ? '--export-release' : '--export-debug', 'Web', `${OUT}/index.html`]);
  const problems = `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line));
  Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--script', 'tools/sound/pack.gd', '--', `${OUT}/sounds.pck`]);
  if (problems.length) console.log([...new Set(problems)].slice(0, 40).join('\n'));
}
// The shaders that are compiled beforehand, unless --cold wants to see what it's like without them
await buildShaders(OUT);
if (process.argv.includes('--cold')) rmSync(`${OUT}/shaders.bin`, { force: true });
const free = Bun.serve({ port: 0, fetch: () => new Response() });
const port = free.port!;
await free.stop(true);
const folder = mkdtempSync(`${tmpdir()}/pawfire-play-`);
const server = Bun.spawn(['bun', `${PAWFIRE}/apps/server/src/index.ts`], {
  cwd: folder,
  // Without the settings for developing, which have accounts and a database
  env: { PATH: process.env.PATH, HOME: process.env.HOME, PORT: String(port), HOST: '127.0.0.1', GAME_FILES: OUT },
  stdout: 'ignore',
  stderr: 'inherit',
});
const address = `http://127.0.0.1:${port}`;
for (let i = 0; i < 100 && !(await fetch(address).catch(() => null))?.ok; i++) await Bun.sleep(50);
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio', '--disable-features=LocalNetworkAccessChecks'] });

async function open(name = '', { width = 1280, height = 720, args = [] as string[], init = '', ...others } = {}) {
  const context = await browser.newContext({ viewport: { width, height }, ...others });
  const page: Page = await context.newPage();
  const said: string[] = [];
  if (init) await page.addInitScript(init);
  if (args.length)
    await page.route(`${address}/`, async (route) => {
      const text = await (await route.fetch()).text();
      await route.fulfill({ body: text.replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`), contentType: 'text/html' });
    });
  const seen = new Set<string>();
  page.on('console', (message) => {
    const text = message.text();
    said.push(text);
    if (/^Godot Engine|OpenGL API|^\s*$|^Build config/.test(text) || seen.has(text)) return;
    seen.add(text);
    if (seen.size < 60) console.log(`${name}: ${text}`);
  });
  page.on('pageerror', (error) => console.log(`${name} page:`, error.message));
  await page.goto(`${address}/`);
  return Object.assign(page, {
    said,
    async shot(to: string) {
      await page.screenshot({ path: `${ROOT}/build/shots/${to}.png` });
      console.log(`${ROOT}/build/shots/${to}.png`);
    },
    async until(what: RegExp, seconds = 60) {
      for (let i = 0; i < seconds * 10; i++) {
        if (said.some((one) => what.test(one))) return true;
        await Bun.sleep(100);
      }
      console.log(`${name}: never said ${what}`);
      return false;
    },
  });
}
try {
  const { default: play } = await import(resolve(steps!));
  await play({ open, sleep: Bun.sleep, address, bots: (count: number) => bots(address, count) });
} finally {
  await browser.close();
  server.kill();
  rmSync(folder, { recursive: true });
}
process.exit();
