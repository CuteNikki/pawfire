// bun tools/discord/join.ts WEB: whether "Join the camp" at Discord really leads there, with a server, a Discord and players of its own.
// Ada plays with the program at a camp of hers, and Discord hears of its button. Whoever presses that ends up at the camp: in the
// browser, or in their program if that's open. WEB is a folder with the game for browsers, from `exportGame` in tools/export.ts.
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { resolve } from 'node:path';
import { chromium } from 'playwright';

import { PAWFIRE, ROOT } from '../compare/write';
import { GODOT } from '../godot';

const WEB = resolve(process.argv[2] ?? `${ROOT}/build/play-web`);
const { DISPLAY: _, WAYLAND_DISPLAY: __, ...env } = process.env;
const folder = mkdtempSync(`${tmpdir()}/pawfire-join-`);

const free = Bun.serve({ port: 0, hostname: '127.0.0.1', fetch: () => new Response() });
const origin = `http://127.0.0.1:${free.port}`;
await free.stop(true);
/** Signs in whoever `next` says. */
let next = '';
const discord = Bun.serve({
  port: 0,
  hostname: '127.0.0.1',
  routes: {
    '/oauth2/authorize': ({ url }) => {
      const { searchParams } = new URL(url);
      return Response.redirect(`${searchParams.get('redirect_uri')}?code=${next}&state=${searchParams.get('state')}`);
    },
    '/api/oauth2/token': async (request) =>
      Response.json({ access_token: (await request.formData()).get('code'), token_type: 'Bearer' }),
    '/api/users/@me': (request) => {
      const id = request.headers.get('Authorization')!.replace('Bearer ', '');
      return Response.json({ id, username: `discord-${id}` });
    },
  },
});
const server = Bun.spawn(
  ['bun', '--preload', `${ROOT}/tools/compare/in-memory-stores.ts`, `${PAWFIRE}/apps/server/src/index.ts`],
  {
    cwd: folder,
    env: {
      PATH: env.PATH,
      HOME: env.HOME,
      PORT: new URL(origin).port,
      HOST: '127.0.0.1',
      GAME_FILES: WEB,
      // Nothing is there, and nothing ever asks
      DATABASE_URL: 'postgres://nobody@127.0.0.1:1/nothing',
      DISCORD_CLIENT_ID: 'app',
      DISCORD_CLIENT_SECRET: 'secret',
      DISCORD_URL: discord.url.origin,
      PUBLIC_URL: origin,
    },
    stdout: 'ignore',
    stderr: 'inherit',
  },
);

let wrong = 0;
async function until(what: string, isSo: () => boolean | Promise<boolean>, seconds = 30) {
  const from = performance.now();
  let is = await isSo();
  while (!is && performance.now() - from < seconds * 1000) {
    await Bun.sleep(100);
    is = await isSo();
  }
  if (!is) wrong++;
  console.log(`  ${is ? '' : 'WRONG: '}${what} (${Math.round(performance.now() - from)} ms)`);
}
await until('the server', () =>
  fetch(`${origin}/health`).then(
    ({ ok }) => ok,
    () => false,
  ),
);

const browser = await chromium.launch({
  channel: 'chrome',
  headless: true,
  args: ['--mute-audio', '--use-angle=vulkan', '--enable-features=Vulkan', '--ignore-gpu-blocklist'],
});
const { randomLook } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);

/** Someone with an account and a browser, who can have the program open as well. Without a name, they have never played. */
async function player(id: string, name = '') {
  next = id;
  const context = await browser.newContext({ viewport: { width: 1000, height: 640 } });
  await context.request.get(`${origin}/api/auth/discord`);
  const ask = async (method: string, path: string, data?: unknown) =>
    (
      await context.request.fetch(origin + path, {
        method,
        headers: { Origin: origin },
        ...(data !== undefined && { data }),
      })
    ).json();
  if (name) {
    const { revision } = await ask('GET', '/api/account');
    await ask('PUT', '/api/account', {
      revision,
      save: { name, look: randomLook(), kept: [], catches: {} },
      looks: 99,
    });
  }
  const { cookies } = await context.storageState();
  const home = `${folder}/${id}`;
  const programs: Bun.Subprocess[] = [];
  const log = `${home}/discord.log`;
  function program() {
    const saved = `${home}/data/pawfire-from-source/saved`;
    mkdirSync(saved, { recursive: true });
    writeFileSync(
      `${saved}/cookies.json`,
      JSON.stringify({ [origin]: Object.fromEntries(cookies.map((one) => [one.name, one.value])) }),
    );
    writeFileSync(log, '');
    const socket = `${home}/discord`;
    programs.push(Bun.spawn(['bun', `${import.meta.dir}/fake.mjs`, socket, log], { env }));
    programs.push(
      Bun.spawn(
        [
          GODOT,
          '--headless',
          '--audio-driver',
          'Dummy',
          '--path',
          ROOT,
          'res://game/main.tscn',
          '--',
          `--server=${origin}`,
          `--discord=${socket}`,
        ],
        {
          env: {
            ...env,
            XDG_DATA_HOME: `${home}/data`,
            XDG_CONFIG_HOME: `${home}/config`,
            XDG_CACHE_HOME: `${home}/cache`,
          },
          stdout: Bun.file(`${home}/out.log`),
          stderr: Bun.file(`${home}/err.log`),
        },
      ),
    );
  }
  /** What their Discord shows by now. */
  const shown = () => {
    const lines = existsSync(log)
      ? readFileSync(log, 'utf8')
          .split('\n')
          .slice(0, -1)
          .map((line) => JSON.parse(line))
      : [];
    return lines.filter(({ kind, about }) => kind === 1 && about?.args).at(-1)?.about.args.activity as
      { details?: string; state?: string; party?: { size: number[] }; buttons?: { url: string }[] } | undefined;
  };
  const close = () => programs.forEach((one) => one.kill('SIGKILL'));
  return { ask, context, program, shown, close, home, name };
}
type Player = Awaited<ReturnType<typeof player>>;
/** Presses the button at Discord, and then the first key on the game's page if it leads there. */
async function press(who: Player, url: string, picture: string) {
  const page = await who.context.newPage();
  await page.goto(url);
  if (new URL(page.url()).pathname === '/') {
    // The game waits for that, once it's ready
    for (let i = 0; i < 60 && (await page.locator('#loading').isVisible()); i++) {
      await page.mouse.click(500, 300);
      await Bun.sleep(1000);
    }
    await Bun.sleep(6000);
  }
  await page.screenshot({ path: `${folder}/${picture}.png` });
  return page;
}

const all: Player[] = [];
async function end() {
  for (const one of all) one.close();
  await browser.close();
  server.kill();
  await Promise.all([server.exited, discord.stop(true)]);
}
process.on('uncaughtException', (error) => {
  console.error(error);
  void end().then(() => process.exit(1));
});
const ada = await player('100', 'Ada');
const bee = await player('200');
const cat = await player('300', 'Cat');
all.push(ada, bee, cat);
const details = {
  name: 'Cozy corner',
  isPublic: true,
  accountsOnly: false,
  voice: false,
  size: 8,
  tags: [],
  island: 'small',
  seed: 3,
};
const made = await ada.ask('POST', '/api/camps', { details, changes: [] });
console.log(made.code ? 'A camp is there' : `WRONG: no camp: ${JSON.stringify(made)}`);

// Ada gets there with the link, as everyone does
ada.program();
await until("Ada's program is open", () => ada.shown() !== undefined, 60);
await Bun.sleep(3000);
const way = await press(ada, `${origin}/join?camp=${made.code}`, 'ada-page');
console.log(`  the page says: ${await way.textContent('h1', { timeout: 1000 }).catch(() => 'nothing')}`);
await until("Ada's program is at the camp", () => ada.shown()?.details === 'Cozy corner');
await until('and says what they do', () => ada.shown()?.state === 'Around the campfire');
const url = ada.shown()?.buttons?.[0]?.url ?? origin;
console.log(`The button leads to ${url.replace(origin, '').replace(made.code, '(code)')}`);

// The first time in a browser: who they are comes first
const first = await press(bee, url, 'bee-new');
await first.close();

// Someone who has played before, in the browser
const before = ada.shown()?.party?.size[0];
const cats = await press(cat, url, 'cat-browser');
await until(
  'someone who has played before is right there in the browser',
  () => (ada.shown()?.party?.size[0] ?? 0) === (before ?? 0) + 1,
  60,
);
await cats.screenshot({ path: `${folder}/cat-browser.png` });
await cats.close();

// And to everyone's camp, from the camp
await press(ada, `${origin}/join`, 'ada-everyone');
await until("Ada goes to everyone's camp from there", () => ada.shown()?.details === "Everyone's camp");
await press(ada, url, 'ada-back');
await until('and back', () => ada.shown()?.details === 'Cozy corner');

const errors = readFileSync(`${ada.home}/err.log`, 'utf8')
  .split('\n')
  .filter((line) => /^(SCRIPT )?ERROR/.test(line));
console.log(
  wrong ? `${wrong} wrong` : 'All right',
  `with ${errors.length} errors in the log`,
  [...new Set(errors)].slice(0, 5),
  `Pictures: ${folder}`,
);
await end();
if (process.argv.includes('--tidy')) rmSync(folder, { recursive: true });
process.exit(wrong ? 1 : 0);
