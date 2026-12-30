// bun tools/compare/run-session.ts: two sessions in one Godot without a window play together on a server of their own, which is
// started here, on a free port and in an empty folder, and stopped again. See tests/session.gd. Then everything a session can
// say is read by the server's own parser.
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';

import { GODOT } from '../godot';
import { PAWFIRE, ROOT, shared } from './write';

const free = Bun.serve({ port: 0, fetch: () => new Response() });
const port = free.port!;
await free.stop(true);
// Without the settings for developing, which have accounts and a database
const folder = mkdtempSync(`${tmpdir()}/pawfire-session-`);
const startServer = () =>
  Bun.spawn(['bun', `${PAWFIRE}/apps/server/src/index.ts`], {
    cwd: folder,
    env: { PATH: process.env.PATH, HOME: process.env.HOME, PORT: String(port), HOST: '127.0.0.1' },
    stdout: 'ignore',
    stderr: 'inherit',
  });

const { Land, landOf, EVERYONES_CAMP, isReachable, hasFish, tablesOn, seatAt } = shared;
const land = new Land(landOf(EVERYONES_CAMP));
const standing = (x: number, z: number) => {
  const y = land.floorHeight(x, z);
  return !land.isBlocked(x, z) && land.terrainHeight(x, z) > 0.3 && isReachable(land, x, y, z) ? { x, y, z } : null;
};
/** The first good spot in circles around one. */
function around(
  x: number,
  z: number,
  from: number,
  to: number,
  isGood: (spot: { x: number; z: number }) => boolean = () => true,
) {
  for (let far = from; far <= to; far += 0.25) {
    for (let turn = 0; turn < 48; turn++) {
      const spot = standing(
        x + Math.sin((turn / 48) * Math.PI * 2) * far,
        z + Math.cos((turn / 48) * Math.PI * 2) * far,
      );
      if (spot && isGood(spot)) return spot;
    }
  }
  throw new Error('Nowhere to stand');
}
const fishAt = ({ x, z }: { x: number; z: number }) => {
  for (let turn = 0; turn < 16; turn++) {
    const at = { x: x + Math.sin((turn / 16) * Math.PI * 2) * 5, z: z + Math.cos((turn / 16) * Math.PI * 2) * 5 };
    if (hasFish(land, at)) return at;
  }
  return null;
};
const tables = tablesOn(land.props);
const table = tables.findIndex((one) => shared.firstGame(one) === 'ticTacToe');
const seats = ([0, 1] as const).map((seat) => {
  const { x, z } = seatAt(tables[table]!, seat);
  return around(x, z, 0.3, 2);
});
const [fire, small] = land.fires;
const shore = around(0, 0, 30, 140, (spot) => fishAt(spot) !== null);
const byFire = around(fire!.x, fire!.z, 1.4, 1.95);
const spots = {
  table,
  seats,
  shore,
  fish: fishAt(shore),
  byFire,
  beside: around(byFire.x, byFire.z, 1, 1.5, ({ x, z }) => Math.hypot(x - fire!.x, z - fire!.z) < 1.95),
  small: around(small!.x, small!.z, 1.4, 3),
};

async function run(test: string, listen: (line: string) => void = () => {}) {
  const godot = Bun.spawn(
    [
      GODOT,
      '--headless',
      '--path',
      ROOT,
      '--script',
      `tests/${test}.gd`,
      '--',
      `--server=http://127.0.0.1:${port}`,
      `--spots=${JSON.stringify(spots)}`,
    ],
    { stdout: 'pipe', stderr: 'pipe' },
  );
  const read = async (stream: ReadableStream<Uint8Array>) => {
    let rest = '';
    for await (const part of stream.pipeThrough(new TextDecoderStream() as any) as any) {
      const lines = (rest + part).split('\n');
      rest = lines.pop() ?? '';
      for (const line of lines) {
        if (/livekit|dynamic_library|gdextension|^\s*$|^Godot Engine/.test(line)) continue;
        console.log(line);
        listen(line);
      }
    }
  };
  await Promise.all([read(godot.stdout), read(godot.stderr)]);
  return godot.exited;
}

let server = startServer();
let code = 1;
try {
  for (let tries = 0; tries < 50; tries++) {
    if (
      await fetch(`http://127.0.0.1:${port}/health`).then(
        (response) => response.ok,
        () => false,
      )
    )
      break;
    await Bun.sleep(100);
  }
  code = await run('session', (line) => {
    // The game asks for that, to see what it does without a server
    if (line !== 'RESTART THE SERVER') return;
    server.kill();
    void server.exited.then(() => Bun.sleep(700)).then(() => (server = startServer()));
  });
} finally {
  server.kill();
  await server.exited;
  rmSync(folder, { recursive: true });
}

code ||= await run('messages');
const said: any[] = await Bun.file(`${ROOT}/build/compare/messages.json`).json();
for (const event of said) {
  const read = shared.parseClientEvent(JSON.stringify(event));
  const missing = read && Object.keys(event).filter((key) => (read as any)[key] === undefined);
  if (read && !missing?.length) continue;
  console.log('The server does not understand', JSON.stringify(event), 'and reads', JSON.stringify(read));
  code = 1;
}
console.log(`${said.length} messages read by the server's own parser`);
process.exit(code);
