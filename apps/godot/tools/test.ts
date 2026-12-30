// bun tools/test.ts [NAMES...] [--jobs=N]: runs the game's tests without a window, several next to each other, and ends with exit
// code 1 if one of them failed. Without names it's all of them, with those on a server of their own. What each has said is in build/tests.
import { mkdirSync, readdirSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';

const ROOT = new URL('..', import.meta.url).pathname;
const GODOT = process.env.GODOT ?? `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const LOGS = `${ROOT}build/tests`;
/** How long a test may take, in milliseconds, before it counts as stuck. */
const LONGEST = 500_000;
/** Those that need a server, and what starts one for them. */
const ON_A_SERVER: Record<string, string> = { session: 'run-session', accounts: 'run-accounts' };
/** Writes down what the first of the scripts below says to a server, for another one to read. */
const PART_OF_ANOTHER = ['messages'];

const options = process.argv.slice(2);
const names = options.filter((one) => !one.startsWith('--'));
const jobs = Number(options.find((one) => one.startsWith('--jobs='))?.slice('--jobs='.length)) || Math.ceil(availableParallelism() / 2);

/** What can be started by itself: the others in the folder are parts that tests share. */
async function findTests() {
  const found: string[] = [];
  for (const file of readdirSync(`${ROOT}tests`).filter((one) => one.endsWith('.gd')).toSorted()) {
    const code = await Bun.file(`${ROOT}tests/${file}`).text();
    const isAbstract = code.startsWith('@abstract');
    if (!isAbstract && /^extends (SceneTree|"res:\/\/tests\/)/m.test(code)) found.push(file.slice(0, -'.gd'.length));
  }
  return found.filter((name) => !PART_OF_ANOTHER.includes(name));
}

async function run(name: string) {
  const script = ON_A_SERVER[name];
  const command = script
    ? ['bun', `tools/compare/${script}.ts`]
    : [GODOT, '--headless', '--audio-driver', 'Dummy', '--path', '.', '--script', `tests/${name}.gd`];
  const began = performance.now();
  const log = Bun.file(`${LOGS}/${name}.log`);
  // Settings and characters of whoever plays on this computer are left alone
  const env = { ...process.env, GODOT, XDG_DATA_HOME: `${tmpdir()}/pawfire-tests/${name}` };
  const code = await Bun.spawn(command, { cwd: ROOT, env, stdin: 'ignore', stdout: log, stderr: log, timeout: LONGEST }).exited;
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
const written = await Bun.spawn(['bun', 'tools/compare/all.ts'], { cwd: ROOT, stdout: 'inherit', stderr: 'inherit' }).exited;
if (written !== 0) throw new Error('tools/compare/all.ts failed');

const waiting = names.length > 0 ? names : known;
const count = waiting.length;
const failed: string[] = [];
await Promise.all(
  Array.from({ length: jobs }, async () => {
    for (let name = waiting.shift(); name; name = waiting.shift()) if (!(await run(name))) failed.push(name);
  }),
);
console.log(failed.length > 0 ? `${failed.length} of ${count} failed: ${failed.toSorted().join(', ')}` : `All ${count} are right`);
process.exit(failed.length > 0 ? 1 : 0);
