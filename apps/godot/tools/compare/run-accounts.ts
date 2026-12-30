// bun tools/compare/run-accounts.ts: like run-session.ts, but on a server with accounts, for friends, parties, camps of one's own
// and moderation, see tests/accounts.gd. There is no database: in-memory-stores.ts takes its place. Signing in goes to a
// Discord made up here, where whoever comes is who their code says.
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';

import { GODOT } from '../godot';
import { PAWFIRE, ROOT } from './write';

const free = Bun.serve({ port: 0, hostname: '127.0.0.1', fetch: () => new Response() });
const port = free.port!;
await free.stop(true);
const discord = Bun.serve({
  port: 0,
  hostname: '127.0.0.1',
  routes: {
    '/api/oauth2/token': async (request) =>
      Response.json({ access_token: (await request.formData()).get('code'), token_type: 'Bearer' }),
    '/api/users/@me': (request) => {
      const id = request.headers.get('Authorization')!.replace('Bearer ', '');
      return Response.json({ id, username: `discord-${id}` });
    },
  },
});
const folder = mkdtempSync(`${tmpdir()}/pawfire-accounts-`);
const origin = `http://127.0.0.1:${port}`;
const server = Bun.spawn(
  ['bun', '--preload', `${import.meta.dir}/in-memory-stores.ts`, `${PAWFIRE}/apps/server/src/index.ts`],
  {
    cwd: folder,
    env: {
      PATH: process.env.PATH,
      HOME: process.env.HOME,
      PORT: String(port),
      HOST: '127.0.0.1',
      // Nothing is there, and nothing ever asks
      DATABASE_URL: 'postgres://nobody@127.0.0.1:1/nothing',
      DISCORD_CLIENT_ID: 'app',
      DISCORD_CLIENT_SECRET: 'secret',
      DISCORD_URL: discord.url.origin,
      PUBLIC_URL: origin,
      DEVELOPERS: '900',
    },
    stdout: 'ignore',
    stderr: 'inherit',
  },
);
let code = 1;
try {
  for (let tries = 0; tries < 50; tries++) {
    if (
      await fetch(`${origin}/health`).then(
        (response) => response.ok,
        () => false,
      )
    )
      break;
    await Bun.sleep(100);
  }
  const godot = Bun.spawn(
    [GODOT, '--headless', '--path', ROOT, '--script', 'tests/accounts.gd', '--', `--server=${origin}`],
    { stdout: 'pipe', stderr: 'pipe' },
  );
  for (const text of await Promise.all([new Response(godot.stdout).text(), new Response(godot.stderr).text()])) {
    for (const line of text.split('\n'))
      if (!/livekit|dynamic_library|gdextension|^\s*$|^Godot Engine/.test(line)) console.log(line);
  }
  code = await godot.exited;
} finally {
  server.kill();
  await Promise.all([server.exited, discord.stop(true)]);
  rmSync(folder, { recursive: true });
}
process.exit(code);
