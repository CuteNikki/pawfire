// bun tools/compare/run-program.ts <server> <old server> [--pictures]: starts the program itself and signs in with it, in a browser
// nobody sees that takes the place of the player's own (tests/scenes/sign_in.gd). The first server needs accounts and a made-up
// Discord that signs everyone in, the second is one that can't sign in programs. With --pictures it draws, on a screen that isn't
// there, into build/shots/sign-in.
import {
  chmodSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { chromium } from 'playwright';

import { GODOT } from '../godot';
import { ROOT } from './write';

const [server, old] = process.argv.slice(2);
const draws = process.argv.includes('--pictures');
const pictures = `${ROOT}/build/shots/sign-in`;
mkdirSync(pictures, { recursive: true });
const folder = mkdtempSync(`${tmpdir()}/pawfire-program-`);
const opened = `${folder}/opened`;
// What the program opens pages with
writeFileSync(`${folder}/xdg-open`, `#!/bin/sh\necho "$SAYS $1" >> ${opened}\n`);
chmodSync(`${folder}/xdg-open`, 0o755);

const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--mute-audio'] });
const page = await browser.newPage();
// Signed in already, as most are who have played there. SAYS=fresh is somebody who isn't.
await page.goto(`${server}/api/auth/discord`);
let isOver = false;
async function answerPages() {
  for (let seen = 0; !isOver; await Bun.sleep(100)) {
    const all = existsSync(opened) ? readFileSync(opened, 'utf8').trim().split('\n') : [];
    for (; seen < all.length; seen++) {
      const [says, address] = all[seen]!.split(' ') as [string, string];
      console.log(`  opened ${address.replace(/[A-Z]{4}-[A-Z]{4}/, '(code)')}, says ${says}`);
      if (says === 'nothing') continue;
      if (says === 'fresh') await page.context().clearCookies();
      await page.goto(address);
      if (draws) await page.screenshot({ path: `${pictures}/page-${says}.png` });
      if (says !== 'fresh') await page.click(`button[value=${says}]`);
      await page.waitForURL(/\/link\/(done|declined)$/, { timeout: 10_000 }).catch(() => {});
      console.log(`  ends at ${page.url().replace(/grant=.*/, 'grant=…')}`);
      console.log(`  ${await page.textContent('h1')}`);
    }
  }
}
const answering = answerPages();

async function run(...more: string[]) {
  const args = [
    '--path',
    ROOT,
    '--audio-driver',
    'Dummy',
    '--resolution',
    '1280x800',
    ...(draws ? [] : ['--headless']),
    '--',
    '--scene=res://tests/scenes/sign_in.tscn',
    `--server=${server}`,
    `--old=${old}`,
    `--pictures=${pictures}`,
    ...more,
  ];
  const command = draws
    ? [
        'dbus-run-session',
        'kwin_wayland',
        '--virtual',
        '--no-lockscreen',
        '--no-global-shortcuts',
        '--width',
        '1280',
        '--height',
        '800',
        '--socket',
        'pawfire-test',
        '--exit-with-session',
        `${folder}/start`,
      ]
    : [GODOT, ...args];
  writeFileSync(
    `${folder}/start`,
    `#!/bin/sh\nexec ${GODOT} --display-driver wayland ${args.map((one) => `'${one}'`).join(' ')}\n`,
  );
  chmodSync(`${folder}/start`, 0o755);
  const program = Bun.spawn(command, {
    // With a folder of its own, for nothing of whoever plays on this computer to be touched
    env: {
      ...process.env,
      PATH: `${folder}:${process.env.PATH}`,
      XDG_DATA_HOME: `${folder}/data`,
      XDG_CONFIG_HOME: `${folder}/config`,
      XDG_CACHE_HOME: `${folder}/cache`,
    },
    stdout: 'pipe',
    stderr: 'pipe',
  });
  // Also the screen, and whatever has started for that: all that know the folder of this run
  const end = () => {
    for (const id of readdirSync('/proc').filter((name) => /^\d+$/.test(name))) {
      try {
        if (readFileSync(`/proc/${id}/environ`, 'utf8').includes(`XDG_DATA_HOME=${folder}/`)) process.kill(Number(id));
      } catch {
        // Gone, or someone else's
      }
    }
  };
  const stop = setTimeout(end, 180_000);
  const errors = new Response(program.stderr).text();
  let rest = '';
  let worked = false;
  for await (const bytes of program.stdout) {
    const lines = (rest + new TextDecoder().decode(bytes)).split('\n');
    rest = lines.pop()!;
    for (const line of lines) {
      if (/right:|WRONG:|^PROGRAM|SCRIPT ERROR/.test(line)) console.log(line);
      worked ||= line === 'PROGRAM worked';
      // The screen that isn't there stays otherwise
      if (draws && line.startsWith('PROGRAM')) setTimeout(end, 1000);
    }
  }
  clearTimeout(stop);
  await program.exited;
  if (!worked)
    console.log(
      (await errors)
        .split('\n')
        .filter((line) => !/livekit|dynamic_library|gdextension/i.test(line))
        .slice(0, 25)
        .join('\n'),
    );
  return worked;
}
const worked = (await run()) && (await run('--again'));
isOver = true;
await answering;
await browser.close();
rmSync(folder, { recursive: true });
process.exit(worked ? 0 : 1);
