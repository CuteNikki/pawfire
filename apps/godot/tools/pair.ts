// bun tools/pair.ts steps.ts [--no-export] [--release]: opens Pawfire and the Godot version next to each other, both as the same
// player at everyone's camp, for `steps.ts` to do the same in both. It has `export default async ({ both, theirs, mine, sleep }) => {}`:
//   await both.at({ x: 3, z: 3, yaw: 0 })                  puts the player there
//   await both.camera([1, 2, 6], [0, 1, 0], 50)            holds the camera there, and lets go of it without anything
//   await both.set({ season: 'fall', time: 'night' })      changes settings, with the names Pawfire has for them
//   await both.look({ species: 'fox', hat: 'beanie' })       what the player looks like, on top of `LOOK` of shot/spec.ts
//   await both.cast([{ x: 0, z: 3, yaw: 0, look: { species: 'fox' }, emote: 'wave', seconds: 0.8 }])     more characters, each in
//                                                          one moment and standing still in it: see tests/cast.gd
//   await both.compare()                                   the joints of those in numbers: tells what isn't the same
//   await both.bare()                                      without anything of the interface
//   await both.settle()                                    has the light, the weather and the season be there at once
//   await both.press('KeyE') / down / up / click(x, y) / move(x, y) / wheel(x, y) / type('hi')
//   await both.shot('name')                                build/shots/name.png: left Pawfire, right Godot
// `theirs` and `mine` are the pages of Playwright, for what isn't the same in both. In `theirs`, `window.game` is the whole game.
// Another size or a phone: `export const options = { width: 390, height: 844, isPhone: true, dark: true, settings: { season: 'fall' }, look: {}, joins: false, together: true, roams: true }`.
// `together` has both at one camp, to see each other. The server lets both go as far as they like at once.
// `together` has both at one camp, to see each other. `roams` lets the player be anywhere at once, but for the server they stay behind.
import { mkdirSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { resolve } from 'node:path';
import { buildShaders } from './shaders/build';
import { cast, compareCast, numbersOf, type Person } from './cast';
import { complete, LOOK } from './shot/spec';
import { chromium, type Page } from '../../pawfire/branding/src/node_modules/playwright-core';

const ROOT = resolve(`${import.meta.dir}/..`);
const PAWFIRE = `${ROOT}/../pawfire`;
const OUT = `${ROOT}/build/pair-web`;
const SHOTS = `${ROOT}/build/shots`;
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const [steps] = process.argv.slice(2);
mkdirSync(OUT, { recursive: true });
mkdirSync(SHOTS, { recursive: true });
if (!process.argv.includes('--no-export')) {
  const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, process.argv.includes('--release') ? '--export-release' : '--export-debug', 'Web', `${OUT}/index.html`]);
  Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--script', 'tools/sound/pack.gd', '--', `${OUT}/sounds.pck`]);
  const problems = `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line) && !/leaked/i.test(line));
  if (problems.length) console.log([...new Set(problems)].slice(0, 20).join('\n'));
}
await buildShaders(OUT);

const { default: play, options = {} } = await import(resolve(steps!));
const { width = 1000, height = 700, isPhone = false, dark = false, settings = {}, look = {}, joins = true, together = false, roams = false } = options;
const snake = (name: string) => name.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`);
const forGodot = (all: Record<string, unknown>) => Object.fromEntries(Object.entries(all).map(([name, value]) => [snake(name), value]));

const folder = mkdtempSync(`${tmpdir()}/pawfire-pair-`);
const servers: Bun.Subprocess[] = [];
async function serve(files: string) {
  const free = Bun.serve({ port: 0, fetch: () => new Response() });
  const port = free.port!;
  await free.stop(true);
  // Without the settings for developing, which have accounts and a database
  const env = { PATH: process.env.PATH, HOME: process.env.HOME, PORT: String(port), HOST: '127.0.0.1', GAME_FILES: files };
  servers.push(Bun.spawn(['bun', '--preload', `${import.meta.dir}/pair-server.ts`, `${PAWFIRE}/apps/server/src/index.ts`], { cwd: folder, env, stdout: 'ignore', stderr: 'inherit' }));
  const address = `http://127.0.0.1:${port}`;
  for (let i = 0; i < 200 && !(await fetch(address).catch(() => null))?.ok; i++) await Bun.sleep(50);
  return address;
}
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio', '--disable-features=LocalNetworkAccessChecks'] });
// Each server has auroras in other nights
const usual = { autoQuality: false, aurora: 'off', resolution: 'most', time: 'noon', weather: 'clear', season: 'summer', ...settings };
const guest = { name: 'Shot', look: { ...LOOK, ...look }, kept: [], catches: {} };
const context = async () => {
  const made = await browser.newContext({ viewport: { width, height }, colorScheme: dark ? 'dark' : 'light', ...(isPhone && { isMobile: true, hasTouch: true, deviceScaleFactor: 2 }) });
  if (roams)
    await made.routeWebSocket(/./, (page) => {
      const server = page.connectToServer();
      server.onMessage((message) => {
        if (!/^\{"type":"correct"/.test(String(message))) page.send(message);
      });
    });
  return made;
};

async function openTheirs(address: string) {
  const page = await (await context()).newPage();
  await page.addInitScript(({ usual, look }) => {
    localStorage.setItem('campfire:settings', JSON.stringify(usual));
    localStorage.setItem('campfire:look', JSON.stringify(look));
  }, { usual, look: guest });
  page.on('pageerror', (error) => console.log('Pawfire:', error.message));
  await page.goto(address);
  await page.waitForFunction(() => 'game' in window, undefined, { timeout: 30_000 });
  await Bun.sleep(1500);
  if (joins) {
    await page.getByRole('button', { name: /Play now/ }).click();
    const name = page.getByRole('textbox').first();
    if (await name.isVisible().catch(() => false)) {
      await name.fill('Shot');
      await name.press('Enter');
    }
    await page.waitForFunction(() => (window as any).game.playing, undefined, { timeout: 20_000 });
  }
  return page;
}
async function openMine(address: string) {
  const page = await (await context()).newPage();
  const args = ['--', '--puppet', `--settings=${JSON.stringify(forGodot(usual))}`];
  // The same server can have both of them, with the files of only one
  await page.route((url) => url.origin === address && !url.pathname.startsWith('/api'), async (route) => {
    const { pathname } = new URL(route.request().url());
    const name = pathname === '/' ? 'index.html' : pathname.slice(1);
    const file = Bun.file(`${OUT}/${name}`);
    if (!(await file.exists())) return route.continue();
    if (name !== 'index.html') return route.fulfill({ path: `${OUT}/${name}`, contentType: file.type });
    return route.fulfill({ body: (await file.text()).replace('"args":[]', `"args":${JSON.stringify(args)}`), contentType: 'text/html' });
  });
  await page.addInitScript((look) => localStorage.setItem('campfire:look', JSON.stringify(look)), guest);
  let there = false;
  let plays = false;
  const seen = new Set<string>();
  page.on('console', (message) => {
    const text = message.text();
    if (/^ARRIVED/.test(text)) there = true;
    if (/^PUPPET.*"playing":true/.test(text)) plays = true;
    if (/^PUPPET/.test(text)) mineAt = JSON.parse(text.slice(7));
    if (/^Godot Engine|OpenGL API|^\s*$|^Build config|^PUPPET|^ARRIVED/.test(text) || seen.has(text) || seen.size > 40) return;
    seen.add(text);
    console.log('Godot:', text);
  });
  await page.goto(address);
  for (let i = 0; i < 600 && !there; i++) await Bun.sleep(100);
  await Bun.sleep(800);
  if (joins) await tell(page, { join: 'Shot' });
  for (let i = 0; joins && i < 100 && !plays; i++) await Bun.sleep(100).then(() => tell(page, {}));
  // Until it has heard from the server where it is
  if (joins) await Bun.sleep(700);
  return page;
}
/** Where the Godot version last said that its player is. */
let mineAt = { x: Infinity, z: Infinity };
const tell = (page: Page, what: object) => page.evaluate((text) => (window as any).puppet(text), JSON.stringify(what));

try {
  const first = await serve(`${PAWFIRE}/../pawfire-godot/build/reference`);
  const second = together ? first : await serve(`${PAWFIRE}/../pawfire-godot/build/reference`);
  const [theirs, mine] = await Promise.all([openTheirs(first), openMine(second)]);
  const pages = [theirs, mine];
  const each = async (act: (page: Page) => Promise<unknown>) => void (await Promise.all(pages.map(act)));
  const both = {
    at: async (place: { x: number; z: number; y?: number; yaw?: number }) => {
      const { me } = complete({ camera: [0, 0, 0], at: [0, 0, 0], me: { yaw: 0, ...place } });
      const isThere = (at: { x: number; z: number }) => Math.hypot(at.x - me.x, at.z - me.z) < 1;
      // The server sends those back who get too far too quickly
      for (let i = 0; i < 12; i++) {
        const [here, there] = [isThere(await theirs.evaluate(() => (window as any).game.me.pose)), isThere(mineAt)];
        if (i && here && there) break;
        if (!here) await theirs.evaluate((me) => (window as any).game.moveTo({ ...me, speed: 0, grounded: true }), me);
        if (!there) await tell(mine, { me });
        await Bun.sleep(500);
        await tell(mine, {});
        await Bun.sleep(100);
      }
    },
    camera: async (from?: number[], to?: number[], fov = 50) => {
      await theirs.evaluate(({ from, to, fov }) => {
        const { orbit } = (window as any).game;
        delete orbit.update;
        orbit.camera.fov = from ? fov : 50;
        orbit.camera.updateProjectionMatrix();
        if (!from) return;
        orbit.update = () => {
          orbit.camera.position.set(...from);
          orbit.camera.lookAt(...to);
          // Any change of the settings sets it again
          if (orbit.camera.fov === fov) return;
          orbit.camera.fov = fov;
          orbit.camera.updateProjectionMatrix();
        };
      }, { from, to, fov } as any);
      await tell(mine, { camera: from ? [from, to, fov] : null });
    },
    set: async (changes: Record<string, unknown>) => {
      await theirs.evaluate((changes) => {
        const { game } = window as any;
        game.setSettings({ ...game.settings, ...changes });
      }, changes);
      await tell(mine, { settings: forGodot(changes) });
    },
    look: async (changes: Record<string, string>) => {
      const look = { ...LOOK, ...changes };
      await theirs.evaluate((look) => (window as any).game.setLook(look), look);
      await tell(mine, { look });
    },
    bare: async () => {
      await theirs.addStyleTag({ content: 'body *:not(:has(canvas)):not(canvas) { visibility: hidden !important }' });
      // Or the server would send the player back from where it's put
      await theirs.evaluate(() => void ((window as any).game.send = () => {}));
      await tell(mine, { bare: true });
    },
    cast: async (people: Person[]) => {
      const all = people.map((one) => ({ ...one, look: { ...LOOK, ...one.look }, y: complete({ camera: [0, 0, 0], at: [0, 0, 0], me: { yaw: 0, ...one } }).me.y }));
      await theirs.evaluate(cast, all as any);
      await tell(mine, { cast: all });
    },
    compare: async (names: string[] = []) => {
      const [left, right] = [await theirs.evaluate(numbersOf), JSON.parse(await mine.evaluate(() => (window as any).told))];
      return compareCast(left, right, names);
    },
    settle: async () => {
      await theirs.evaluate(() => {
        const { weatherNow, seasonNow, sky } = (window as any).game;
        weatherNow.started = seasonNow.started = sky.daylight.started = false;
      });
      await tell(mine, { settle: true });
    },
    press: (key: string) => each((page) => page.keyboard.press(key)),
    down: (key: string) => each((page) => page.keyboard.down(key)),
    up: (key: string) => each((page) => page.keyboard.up(key)),
    type: (text: string) => each((page) => page.keyboard.type(text, { delay: 30 })),
    click: (x: number, y: number) => each((page) => (isPhone ? page.touchscreen.tap(x, y) : page.mouse.click(x, y))),
    move: (x: number, y: number) => each((page) => page.mouse.move(x, y)),
    wheel: (x: number, y: number) => each((page) => page.mouse.wheel(x, y)),
    shot: async (name: string) => {
      const [left, right] = (await Promise.all(pages.map((page) => page.screenshot()))) as [Buffer, Buffer];
      await Bun.write(`${SHOTS}/${name}-theirs.png`, left);
      await Bun.write(`${SHOTS}/${name}-mine.png`, right);
      const sheet = await browser.newPage({ viewport: { width: width * 2 + 10, height } });
      const image = (bytes: Buffer) => `<img width="${width}" src="data:image/png;base64,${bytes.toString('base64')}">`;
      await sheet.setContent(`<body style="margin:0;display:flex;gap:10px;background:red">${image(left)}${image(right)}`);
      await sheet.screenshot({ path: `${SHOTS}/${name}.png` });
      await sheet.close();
      console.log(`${SHOTS}/${name}.png`);
    },
  };
  await play({ both, theirs, mine, tell: (what: object) => tell(mine, what), sleep: Bun.sleep });
} finally {
  await browser.close();
  for (const server of servers) server.kill();
  rmSync(folder, { recursive: true, force: true });
}
process.exit();
