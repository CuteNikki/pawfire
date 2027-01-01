// bun tools/test.ts [NAMES...] [--jobs=N] [--part=1/4]: runs the game's tests without a window, several next to each other, and ends with exit
// code 1 if one of them failed. Without names it's all of them, or one part, for several
// computers to share the work. What each has said is in build/tests.
import { mkdirSync, readdirSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';

import { GODOT } from './godot';

const ROOT = new URL('..', import.meta.url).pathname;
const LOGS = `${ROOT}build/tests`;
/** How long a test may take, in milliseconds, before it counts as stuck. */
const LONGEST = 500_000;
/** Those that need a server, and what starts one for them. */
const ON_A_SERVER: Record<string, string> = { session: 'run-session', accounts: 'run-accounts' };
/** These take longest, so they go first, and nothing has to wait for them in the end. */
const SLOW = ['ways', 'ring', 'resting_spots', 'typing', 'cape', 'passing', 'switches', 'headroom', 'arms'];
/** Finds out how busy the computer is, so nothing else may run next to it. */
const ALONE = ['computer'];
/** One writes down what is said to a server, for another one to read, and the other goes along with `accounts`. */
const PART_OF_ANOTHER = ['messages', 'steam_accounts'];

/** What they compare with was written down in this time zone, and computers elsewhere have another one. */
process.env.TZ = 'Europe/Berlin';

const options = process.argv.slice(2);
const names = options.filter((one) => !one.startsWith('--'));
const [part = 1, parts = 1] = (options.find((one) => one.startsWith('--part='))?.slice('--part='.length) ?? '')
  .split('/')
  .filter(Boolean)
  .map(Number);
const jobs =
  Number(options.find((one) => one.startsWith('--jobs='))?.slice('--jobs='.length)) ||
  Math.ceil(availableParallelism() / 2);

/** What can be started by itself: the others in the folder are parts that tests share. */
async function findTests() {
  const found: string[] = [];
  for (const file of readdirSync(`${ROOT}tests`)
    .filter((one) => one.endsWith('.gd'))
    .toSorted()) {
    const code = await Bun.file(`${ROOT}tests/${file}`).text();
    const isAbstract = code.startsWith('@abstract');
    if (!isAbstract && /^extends (SceneTree|"res:\/\/tests\/)/m.test(code)) found.push(file.slice(0, -'.gd'.length));
  }
  const rank = (name: string) => (SLOW.includes(name) ? SLOW.indexOf(name) : SLOW.length);
  return found.filter((name) => !PART_OF_ANOTHER.includes(name)).toSorted((a, b) => rank(a) - rank(b));
}

async function run(name: string) {
  const script = ON_A_SERVER[name];
  const command = script
    ? ['bun', `tools/compare/${script}.ts`]
    : [GODOT, '--headless', '--audio-driver', 'Dummy', '--path', '.', '--script', `tests/${name}.gd`];
  const began = performance.now();
  const log = Bun.file(`${LOGS}/${name}.log`);
  // Otherwise the end of a longer log from before stays in it
  await Bun.write(log, '');
  // Settings and characters of whoever plays on this computer are left alone
  const env = { ...process.env, GODOT, XDG_DATA_HOME: `${tmpdir()}/pawfire-tests/${name}` };
  const code = await Bun.spawn(command, { cwd: ROOT, env, stdin: 'ignore', stdout: log, stderr: log, timeout: LONGEST })
    .exited;
  const said = (await log.text()).split('\n').filter((line) => / right, |wrong:|SCRIPT ERROR/.test(line));
  const seconds = Math.round((performance.now() - began) / 1000);
  console.log(`${code === 0 ? 'ok    ' : 'FAILED'} ${name} (${seconds} s) ${said.at(-1)?.trim().slice(0, 140) ?? ''}`);
  return code === 0;
}

const known = await findTests();
const unknown = names.filter((name) => !known.includes(name));
if (unknown.length > 0) throw new Error(`No such test: ${unknown.join(', ')}`);

mkdirSync(LOGS, { recursive: true });
// What the server's rules say, for the tests to compare with
const written = await Bun.spawn(['bun', 'tools/compare/all.ts'], { cwd: ROOT, stdout: 'inherit', stderr: 'inherit' })
  .exited;
if (written !== 0) throw new Error('tools/compare/all.ts failed');

const picked = names.length > 0 ? names : known.filter((_, i) => i % parts === part - 1);
const failed: string[] = [];
async function runAll(tests: string[], atOnce: number) {
  const waiting = [...tests];
  const work = async () => {
    for (let name = waiting.shift(); name; name = waiting.shift()) if (!(await run(name))) failed.push(name);
  };
  await Promise.all(Array.from({ length: atOnce }, work));
}
await runAll(
  picked.filter((name) => !ALONE.includes(name)),
  jobs,
);
await runAll(
  picked.filter((name) => ALONE.includes(name)),
  1,
);
console.log(
  failed.length > 0
    ? `${failed.length} of ${picked.length} failed: ${failed.toSorted().join(', ')}`
    : `All ${picked.length} are right`,
);
process.exit(failed.length > 0 ? 1 : 0);
