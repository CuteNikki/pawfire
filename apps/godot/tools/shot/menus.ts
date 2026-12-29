// bun tools/shot/menus.ts home,settings [--sizes=1280x720,402x874] [--themes=light,dark] [--no-export] [--only=godot|pawfire]
// The same pages of the interface of both games, next to each other as build/shots/ui/<page>-<size>-<theme>.png (left Pawfire,
// right Godot). How to get to a page of Pawfire is below, tests/scenes/ui.gd has those of Godot, with the same example data.
import { existsSync, mkdirSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { chromium, type Browser, type BrowserContext, type Page } from '../../../pawfire/branding/src/node_modules/playwright-core';
import { PAGES, prepare } from './menu-pages';

const ROOT = `${import.meta.dir}/../..`;
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const WEB = `${ROOT}/build/ui-web`;
const OUT = `${ROOT}/build/shots/ui`;
const option = (name: string, usual: string) =>
  (process.argv.find((one) => one.startsWith(`--${name}=`))?.slice(name.length + 3) ?? usual).split(',');
const names = (process.argv[2] ?? 'home').split(',');
const sizes = option('sizes', '1280x720');
const themes = option('themes', 'light');
const [only] = option('only', '');
mkdirSync(WEB, { recursive: true });
mkdirSync(OUT, { recursive: true });

/** Phones have more pixels than the page, and fingers. */
const isPhone = (width: number, height: number) => Math.min(width, height) < 500;
const screenOf = (size: string) => {
  const [width = 1280, height = 720] = size.split('x').map(Number);
  const phone = isPhone(width, height);
  return { viewport: { width, height }, deviceScaleFactor: phone ? 2 : 1, hasTouch: phone, isMobile: phone };
};

async function pawfire(browser: Browser) {
  const free = Bun.serve({ port: 0, fetch: () => new Response() });
  const port = free.port;
  await free.stop(true);
  // In an empty folder, or it would read the settings for developing, with accounts and a database
  const server = Bun.spawn(['bun', `${ROOT}/../pawfire/apps/server/src/index.ts`], {
    cwd: mkdtempSync(`${tmpdir()}/pawfire-shot-`),
    env: { PATH: process.env.PATH, HOME: process.env.HOME, PORT: String(port), HOST: '127.0.0.1', GAME_FILES: `${ROOT}/../pawfire-godot/build/reference` },
    stdout: 'ignore',
    stderr: 'inherit',
  });
  await Bun.sleep(1500);
  try {
    for (const size of sizes)
      for (const theme of themes) {
        for (const name of names) {
          const context = await browser.newContext(screenOf(size));
          await prepare(context, name, theme);
          const page = await context.newPage();
          page.on('pageerror', (error) => console.log('pawfire:', error.message));
          await page.goto(`http://127.0.0.1:${port}/`);
          await page.waitForFunction(() => 'game' in window);
          try {
            await PAGES[name.split(':')[0]!]?.(page, name.split(':').slice(1));
          } catch (error) {
            console.log(`${name}:`, String(error).split('\n')[0]);
          }
          await page.addStyleTag({ content: 'canvas.game-canvas, .game-canvas canvas, .game-canvas { visibility: hidden !important } main { background: #8fb08a }' });
          await page.waitForTimeout(400);
          await page.screenshot({ path: `${OUT}/${file(name, size, theme)}-pawfire.png` });
          await context.close();
        }
      }
  } finally {
    server.kill();
  }
}

const file = (name: string, size: string, theme: string) => `${name.replaceAll(':', '-')}-${size}-${theme}`;

async function godot(browser: Browser) {
  if (!process.argv.includes('--no-export')) {
    const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--export-debug', 'Web with tests', `${WEB}/index.html`]);
    const problems = `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line) && !/livekit|dynamic library/.test(line));
    if (problems.length) console.log(problems.join('\n'));
  }
  const server = Bun.serve({
    port: 0,
    hostname: '127.0.0.1',
    async fetch(request) {
      const { pathname } = new URL(request.url);
      const found = Bun.file(`${WEB}${pathname === '/' ? '/index.html' : pathname}`);
      return (await found.exists()) ? new Response(found) : new Response(null, { status: 404 });
    },
  });
  for (const size of sizes)
    for (const theme of themes) {
      const context: BrowserContext = await browser.newContext(screenOf(size));
      for (const name of names) {
        const page: Page = await context.newPage();
        const args = ['--', '--scene=res://tests/scenes/ui.tscn', `--page=${name}`, `--theme=${theme}`];
        await page.route('**/index.html', async (route) => {
          const text = await (await route.fetch()).text();
          await route.fulfill({ body: text.replace('"args":[]', `"args":${JSON.stringify(args)}`), contentType: 'text/html' });
        });
        let isReady = false;
        page.on('console', (message) => {
          const text = message.text();
          if (text.startsWith('SHOT')) isReady = true;
          else if (!/^Godot Engine|OpenGL API|^\s*$|^Build config|404|GPU stall/.test(text)) console.log(text);
        });
        page.on('pageerror', (error) => console.log('page:', error.message));
        await page.goto(`${server.url}index.html`);
        for (let i = 0; i < 250 && !isReady; i++) await Bun.sleep(100);
        if (!isReady) console.log(`${name} never said SHOT`);
        await page.screenshot({ path: `${OUT}/${file(name, size, theme)}-godot.png` });
        await page.close();
      }
      await context.close();
    }
  await server.stop(true);
}

const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist'] });
if (only !== 'godot') await pawfire(browser);
if (only !== 'pawfire') await godot(browser);
for (const size of sizes)
  for (const theme of themes)
    for (const name of names) {
      const start = `${OUT}/${file(name, size, theme)}`;
      if (!existsSync(`${start}-pawfire.png`) || !existsSync(`${start}-godot.png`)) continue;
      const [width = 0, height = 0] = size.split('x').map(Number);
      const sheet = await browser.newPage({ viewport: { width: width * 2 + 4, height }, deviceScaleFactor: isPhone(width, height) ? 2 : 1 });
      const data = async (path: string) => `data:image/png;base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;
      await sheet.setContent(`<body style="margin:0;display:flex;gap:4px;background:red"><img width=${width} src="${await data(`${start}-pawfire.png`)}"><img width=${width} src="${await data(`${start}-godot.png`)}">`);
      await sheet.screenshot({ path: `${start}.png` });
      await sheet.close();
      console.log(`${start}.png`.replace(`${ROOT}/`, ''));
    }
await browser.close();
process.exit();
