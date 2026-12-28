// What tools/serve.ts needs for accounts: a database of its own, and a Discord made up here, where whoever comes picks who they are.
// Pawfire's server only knows one address, but the test is at two of them, one for phones: `ways` says each what it wants to hear.

const PEOPLE = [
  { id: '900', name: 'Ember', about: 'Looks after the whole game' },
  { id: '901', name: 'Maple', about: 'A player' },
  { id: '902', name: 'Biscuit', about: 'A player' },
  { id: '903', name: 'Clover', about: 'A player' },
  { id: '904', name: 'Pumpkin', about: 'A player' },
];
export const DEVELOPERS = '900';
const PASSWORD = 'pawfire';
const GODOT = '/godot/';
const PICKER = '/who-are-you';
/** Cookies know no ports, so these would be the same as those of a Pawfire that's being worked on. */
const OURS = 'godot-test-';
const CAME_FROM = `${OURS}came-from-godot`;

/** Starts it, and says how to get there. What's in it stays for the next time. */
export async function openDatabase(name: string, port: number) {
  const docker = (...args: string[]) => Bun.spawnSync(['docker', ...args]);
  docker('stop', name);
  // The one from before goes away by itself, which takes a moment
  for (let tries = 0; tries < 50 && docker('container', 'inspect', name).success; tries++) await Bun.sleep(100);
  const options = { POSTGRES_USER: 'pawfire', POSTGRES_PASSWORD: PASSWORD, POSTGRES_DB: 'pawfire' };
  const { success, stderr } = docker(
    'run', '-d', '--rm', '--name', name, '-v', `${name}:/var/lib/postgresql`, '-p', `127.0.0.1:${port}:5432`,
    ...Object.entries(options).flatMap(([key, value]) => ['-e', `${key}=${value}`]), 'postgres:18-alpine',
  );
  if (!success) throw new Error(String(stderr));
  // The very first time it starts twice, and only the second one listens to more than what's inside
  for (let tries = 0; tries < 300 && !docker('exec', name, 'pg_isready', '-h', '127.0.0.1', '-U', 'pawfire').success; tries++) await Bun.sleep(100);
  return `postgres://pawfire:${PASSWORD}@127.0.0.1:${port}/pawfire`;
}

/** Whoever comes with the id of one of them is that one. */
export const openDiscord = () =>
  Bun.serve({
    port: 0,
    hostname: '127.0.0.1',
    routes: {
      '/api/oauth2/token': async (request) => Response.json({ access_token: (await request.formData()).get('code'), token_type: 'Bearer' }),
      '/api/users/@me': (request) => {
        const id = request.headers.get('Authorization')?.replace('Bearer ', '');
        const one = PEOPLE.find((person) => person.id === id);
        return one ? Response.json({ id, username: one.name }) : new Response(null, { status: 401 });
      },
    },
  });

const page = (state: string) => `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Who are you?</title>
<style>body{font:600 16px system-ui;background:#2b2030;color:#fff6ea;display:grid;place-content:center;min-height:100dvh;margin:0;gap:12px;padding:16px}h1{font-size:22px;margin:0}
a{display:block;padding:14px 18px;border-radius:12px;background:#43354a;color:inherit;text-decoration:none}a:hover{background:#b84f1e}small{display:block;font-weight:400;opacity:.75}</style>
<h1>Who are you?</h1><p style="margin:0;font-weight:400">In place of Discord, only on this test server.</p>
${PEOPLE.map(({ id, name, about }) => `<a href="/api/auth/discord/callback?${new URLSearchParams({ state, code: id })}">${name}<small>${about}</small></a>`).join('\n')}`;

const cookiesOf = (request: Request) => (request.headers.get('Cookie') ?? '').split(/;\s*/).filter(Boolean);

export function ways(server: string, publicUrl: string, discordUrl: string) {
  /** What the server gets to hear of a request that came to one of the two. */
  const headersFor = (request: Request) => {
    const headers = new Headers(request.headers);
    const { protocol, host } = new URL(request.url);
    headers.delete('Host');
    headers.set('Accept-Encoding', 'identity');
    if (headers.get('Origin') === `${protocol}//${host}`) headers.set('Origin', publicUrl);
    headers.set('Cookie', cookiesOf(request).filter((one) => one.startsWith(OURS)).map((one) => one.slice(OURS.length)).join('; '));
    return headers;
  };
  async function ask(request: Request) {
    const { pathname, search, searchParams, protocol, host } = new URL(request.url);
    if (pathname === PICKER) return new Response(page(searchParams.get('state') ?? ''), { headers: { 'Content-Type': 'text/html;charset=utf-8' } });
    const answer = await fetch(`${server}${pathname}${search}`, {
      method: request.method, headers: headersFor(request), redirect: 'manual',
      body: request.method === 'GET' || request.method === 'HEAD' ? undefined : await request.arrayBuffer(),
    });
    const headers = new Headers(answer.headers);
    headers.delete('Set-Cookie');
    for (const cookie of answer.headers.getSetCookie()) headers.append('Set-Cookie', OURS + cookie);
    if (pathname === '/api/auth/discord') {
      const isGodot = new URL(request.headers.get('Referer') ?? publicUrl).pathname.startsWith(GODOT);
      headers.append('Set-Cookie', `${CAME_FROM}=${isGodot ? 1 : 0}; Path=/; HttpOnly; SameSite=Lax`);
    }
    const to = headers.get('Location');
    if (to) {
      const next = new URL(to, publicUrl);
      const own = `${protocol}//${host}`;
      if (next.origin === new URL(discordUrl).origin) headers.set('Location', `${own}${PICKER}${next.search}`);
      else if (next.origin === publicUrl) {
        const isBack = next.pathname === '/' && cookiesOf(request).includes(`${CAME_FROM}=1`);
        headers.set('Location', `${own}${isBack ? GODOT : next.pathname}${next.search}`);
      }
    }
    return new Response(answer.body, { status: answer.status, headers });
  }
  return { ask, headersFor };
}
