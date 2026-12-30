// bun tools/discord/check.ts: whether the player's Discord hears where they are, over a real socket. It's a made-up one, never the
// real one. For Windows, whose pipes are something else, under Wine: PROGRAM="wine Try.exe" NODE="wine node.exe" with the debug export
// template and Node for Windows, in a folder with links to all that's in this one, as the template only runs what's next to it.
import { readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';

const isWindows = process.env.PROGRAM?.startsWith('wine') ?? false;
const program = process.env.PROGRAM?.split(' ') ?? [
  `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`,
];
const node = process.env.NODE?.split(' ') ?? ['bun'];
const name = `pawfire-try-${process.pid}`;
const address = isWindows ? name : `${tmpdir()}/${name}`;
const { DISPLAY: _, WAYLAND_DISPLAY: __, ...env } = process.env;

interface Came {
  kind: number | string;
  about?: {
    client_id?: string;
    args?: { activity: { details?: string; party?: { size: number[] }; buttons?: unknown[] } };
  };
}
function discord() {
  // Node has no output under Wine, so it's a file. There, Z: has all of this computer.
  const log = `${tmpdir()}/${name}.log`;
  writeFileSync(log, '');
  const came = () =>
    readFileSync(log, 'utf8')
      .split('\n')
      .slice(0, -1)
      .map((line) => JSON.parse(line) as Came);
  const run = Bun.spawn(
    [
      ...node,
      `${import.meta.dir}/fake.mjs`,
      isWindows ? `\\\\?\\pipe\\${address}` : address,
      isWindows ? `Z:${log}` : log,
    ],
    { env, stdin: 'ignore', stdout: 'ignore', stderr: 'ignore' },
  );
  const close = async () => {
    run.kill('SIGKILL');
    await run.exited;
    if (!isWindows) rmSync(address, { force: true });
    rmSync(log, { force: true });
  };
  const told = () => came().flatMap(({ kind, about }) => (kind === 1 && about?.args ? [about.args.activity] : []));
  return { came, told, close };
}

let wrong = 0;
async function until(what: string, isSo: () => boolean, seconds = 20) {
  const from = performance.now();
  while (!isSo() && performance.now() - from < seconds * 1000) await Bun.sleep(50);
  if (!isSo()) wrong++;
  console.log(`  ${isSo() ? '' : 'WRONG: '}${what} (${Math.round(performance.now() - from)} ms)`);
}

const game = Bun.spawn(
  [
    ...program,
    '--headless',
    '--audio-driver',
    'Dummy',
    '--',
    '--scene=res://tests/scenes/discord_player.tscn',
    `--discord=${address}`,
  ],
  { env, stdin: 'ignore', stdout: 'pipe', stderr: 'pipe' },
);
// Long enough for the game to have looked for it once
await Bun.sleep(isWindows ? 8000 : 3000);
let one = discord();
await until('Discord starts after the game, and nobody has taken its place', () =>
  one.came().some(({ kind }) => kind === 'listens'),
);
await until('the game finds it', () => one.came().some(({ about }) => Boolean(about?.client_id)));
await until('the camp', () =>
  one.told().some(({ details, buttons }) => details === "Everyone's camp" && buttons?.length === 1),
);
const first = one.told()[0]?.party?.size[0] ?? 0;
await until('someone comes', () => (one.told().at(-1)?.party?.size[0] ?? 0) > first);
await one.close();
one = discord();
await until(
  'Discord was started again, and hears all of it',
  () => one.told().some(({ details }) => details === "Everyone's camp"),
  25,
);
game.kill();
await until('the game ends', () => one.came().some(({ kind }) => kind === 'gone'));
await one.close();
const errors = `${await new Response(game.stdout).text()}${await new Response(game.stderr).text()}`
  .split('\n')
  .filter((line) => /^(SCRIPT )?ERROR/.test(line));
console.log(
  wrong ? `${wrong} wrong` : 'All right',
  `with ${errors.length} errors in the log`,
  [...new Set(errors)].slice(0, 4),
);
process.exit(wrong ? 1 : 0);
