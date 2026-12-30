// bun tools/shot/menus.ts home,settings [--sizes=1280x720,402x874] [--themes=light,dark] [--scroll=200] [--no-export]
// Pages of the interface as build/shots/ui/<page>-<size>-<theme>.png. tests/scenes/ui.gd has them all, with example data.
// With --scroll the wheel turns so many pixels first, in the middle or at --at=x,y.
import { mkdirSync } from 'node:fs';
import { chromium, type Browser, type BrowserContext, type Page } from 'playwright';

import { GODOT } from '../godot';

const ROOT = `${import.meta.dir}/../..`;
const WEB = `${ROOT}/build/ui-web`;
const OUT = `${ROOT}/build/shots/ui`;
const option = (name: string, usual: string) =>
  (process.argv.find((one) => one.startsWith(`--${name}=`))?.slice(name.length + 3) ?? usual).split(',');
const names = (process.argv[2] ?? 'home').split(',');
const sizes = option('sizes', '1280x720');
const themes = option('themes', 'light');
const scroll = Number(option('scroll', '0')[0]);
const at = option('at', '').map(Number);
mkdirSync(WEB, { recursive: true });
mkdirSync(OUT, { recursive: true });

/** Phones have more pixels than the page, and fingers. */
const isPhone = (width: number, height: number) => Math.min(width, height) < 500;
const screenOf = (size: string) => {
  const [width = 1280, height = 720] = size.split('x').map(Number);
  const phone = isPhone(width, height);
  return { viewport: { width, height }, deviceScaleFactor: phone ? 2 : 1, hasTouch: phone, isMobile: phone };
};

const file = (name: string, size: string, theme: string) => `${name.replaceAll(/[:/]/g, '-')}-${size}-${theme}`;

async function godot(browser: Browser) {
  if (!process.argv.includes('--no-export')) {
    const { stdout, stderr } = Bun.spawnSync([
      GODOT,
      '--headless',
      '--path',
      ROOT,
      '--export-debug',
      'Web with tests',
      `${WEB}/index.html`,
    ]);
    const problems = `${stdout}${stderr}`
      .split('\n')
      .filter((line) => /error|fail/i.test(line) && !/livekit|dynamic library/.test(line));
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
          await route.fulfill({
            body: text.replace('"args":[]', `"args":${JSON.stringify(args)}`),
            contentType: 'text/html',
          });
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
        // Only the game itself takes this away, not the scenes for tests
        await page.addStyleTag({ content: '#loading { display: none }' });
        if (scroll) {
          const [width = 0, height = 0] = size.split('x').map(Number);
          await page.mouse.move(at[0] || width / 2, at[1] || height / 2);
          await page.mouse.wheel(0, scroll);
          await Bun.sleep(600);
        }
        await page.screenshot({ path: `${OUT}/${file(name, size, theme)}.png` });
        console.log(`build/shots/ui/${file(name, size, theme)}.png`);
        await page.close();
      }
      await context.close();
    }
  await server.stop(true);
}

const browser = await chromium.launch({
  channel: 'chrome',
  headless: true,
  args: ['--enable-gpu', '--ignore-gpu-blocklist'],
});
await godot(browser);
await browser.close();
process.exit();
