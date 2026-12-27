// bun tools/serve.ts: a Pawfire server of its own for the test, with the game at / and the Godot version at /godot/.
// Voices go over a LiveKit of its own: signals through this server, sound straight to ports 7891 TCP and 7892 UDP.
// Phones use https on 5174, this computer http://localhost:5175. Bots walk around with /bots?n=30.
import { mkdtempSync } from 'node:fs';
import { networkInterfaces, tmpdir } from 'node:os';
import {
  createRandom,
  EVERYONES_CAMP,
  Land,
  landOf,
  randomLook,
  SEND_RATE,
} from '../../pawfire/packages/shared/src';

const HERE = `${import.meta.dir}/../build`;
const PAWFIRE = `${import.meta.dir}/../../pawfire`;
const CERTIFICATE = `${PAWFIRE}/apps/game/node_modules/.phone`;
const GAME = 3012;
const VOICE = { signals: 7890, tcp: 7891, udp: 7892, name: 'pawfire-godot-voice', key: 'test' };

// Nobody else gets the secret, which is another one each time
const secret = crypto.randomUUID() + crypto.randomUUID();
const own = Object.values(networkInterfaces())
  .flatMap((all) => all ?? [])
  .find(({ family, internal, address }) => family === 'IPv4' && !internal && address.startsWith('192.168.'))?.address;
const config = {
  port: VOICE.signals,
  bind_addresses: ['127.0.0.1'],
  rtc: { tcp_port: VOICE.tcp, udp_port: VOICE.udp, node_ip: own ?? '127.0.0.1', use_external_ip: false },
  keys: { [VOICE.key]: secret },
  logging: { level: 'warn' },
};
Bun.spawnSync(['docker', 'rm', '-f', VOICE.name], { stderr: 'ignore', stdout: 'ignore' });
// On the network of this computer, so its firewall decides who gets in
Bun.spawn(
  ['docker', 'run', '--rm', '--name', VOICE.name, '--network', 'host', '-e', 'LIVEKIT_CONFIG', 'livekit/livekit-server:v1.14'],
  { env: { ...process.env, LIVEKIT_CONFIG: JSON.stringify(config) }, stdout: 'inherit', stderr: 'inherit' },
);

// Started in an empty folder, or it would read the settings for developing, with accounts and a database
const game = Bun.spawn(['bun', `${PAWFIRE}/apps/server/src/index.ts`], {
  cwd: mkdtempSync(`${tmpdir()}/pawfire-godot-`),
  env: { PATH: process.env.PATH, HOME: process.env.HOME, PORT: String(GAME), HOST: '127.0.0.1', GAME_FILES: `${HERE}/pawfire`, LIVEKIT_URL: 'ws://voice', LIVEKIT_API_KEY: VOICE.key, LIVEKIT_API_SECRET: secret },
  stdout: 'inherit',
  stderr: 'inherit',
});
const end = () => {
  game.kill();
  Bun.spawnSync(['docker', 'rm', '-f', VOICE.name], { stderr: 'ignore', stdout: 'ignore' });
  process.exit();
};
process.on('SIGINT', end);
process.on('SIGTERM', end);

const small = new Map<string, Uint8Array<ArrayBuffer>>();
/** Pawfire's own voice code with other sounds to come out of. */
async function voice() {
  const built = await Bun.build({
    entrypoints: [`${import.meta.dir}/voice/voice.ts`],
    minify: true,
    plugins: [
      {
        name: 'pawfire',
        setup(build) {
          build.onResolve({ filter: /sound\/sounds$/ }, () => ({ path: `${import.meta.dir}/voice/sounds.ts` }));
          build.onResolve({ filter: /^livekit-client$/ }, () => ({
            path: Bun.resolveSync('livekit-client', `${PAWFIRE}/apps/game`),
          }));
        },
      },
    ],
  });
  const [file] = built.outputs;
  return new Response(file, { headers: { 'Content-Type': 'text/javascript', 'Cache-Control': 'no-cache' } });
}

async function godot(name: string) {
  const file = Bun.file(`${HERE}/web/${name || 'index.html'}`);
  if (name.includes('..') || !(await file.exists())) return new Response(null, { status: 404 });
  const key = name + file.lastModified;
  let bytes = small.get(key);
  if (!bytes) small.set(key, (bytes = Bun.gzipSync(await file.bytes())));
  return new Response(bytes, {
    headers: { 'Content-Type': file.type, 'Content-Encoding': 'gzip', 'Cache-Control': 'no-cache' },
  });
}

const land = new Land(landOf(EVERYONES_CAMP));
const NAMES = ['Maple', 'Biscuit', 'Pebble', 'Clover', 'Mochi', 'Ember', 'Willow', 'Pumpkin', 'Hazel', 'Noodle'];
const WORDS = ['Hi everyone!', 'Who wants a marshmallow?', 'Look at the lights over there', 'brb', 'haha'];

/** Someone who really connects: every third one walks around the fire, the others dance, sit or stand. */
class Bot {
  private socket = new WebSocket(`ws://127.0.0.1:${GAME}/ws`);
  private timer: ReturnType<typeof setInterval> | undefined;

  constructor(i: number) {
    const say = (event: object) => this.socket.readyState === WebSocket.OPEN && this.socket.send(JSON.stringify(event));
    const away = 3.2 + Math.sqrt(i) * 1.1;
    const start = i * 2.4;
    const placeAt = (seconds: number) => {
      const walks = i % 3 === 0;
      const speed = walks ? 2.2 + (i % 4) * 0.4 : 0;
      const turn = start + (seconds * speed) / away;
      const [x, z] = [Math.cos(turn) * away, Math.sin(turn) * away];
      const yaw = walks ? Math.atan2(-Math.sin(turn), Math.cos(turn)) : Math.atan2(-x, -z);
      return { x, y: land.floorHeight(x, z), z, yaw, speed, grounded: true };
    };
    this.socket.onopen = () => {
      const look = randomLook(createRandom(i + 1));
      say({ type: 'join', name: `${NAMES[i % NAMES.length]} ${i + 1}`, look, camp: null, browser: null, at: placeAt(0) });
      const from = performance.now();
      const move = () => say({ type: 'move', pose: placeAt((performance.now() - from) / 1000) });
      move();
      if (i % 3 === 1) say({ type: 'emote', emote: 'dance', seed: i });
      if (i % 6 === 2) say({ type: 'emote', emote: 'sit' });
      this.timer = setInterval(() => {
        if (i % 3 === 0) move();
        if (Math.random() < 0.02 / SEND_RATE) say({ type: 'chat', text: WORDS[Math.floor(Math.random() * WORDS.length)] });
      }, 1000 / SEND_RATE);
    };
    this.socket.onclose = () => clearInterval(this.timer);
  }

  leave() {
    clearInterval(this.timer);
    this.socket.close();
  }
}
const bots: Bot[] = [];
function setBots(count: number) {
  while (bots.length > count) bots.pop()?.leave();
  while (bots.length < count) bots.push(new Bot(bots.length));
}

interface Link {
  up: WebSocket;
  waiting: (string | Buffer)[];
  /** Where voices are reached from that page. */
  voice: string;
}

/** Hands on what goes both ways between a page and the game's server. */
const websocket: Bun.WebSocketHandler<Link> = {
  open(socket) {
    const { up, waiting, voice } = socket.data;
    up.onopen = () => waiting.splice(0).forEach((message) => up.send(message));
    up.onmessage = ({ data }) => 
      void socket.send(typeof data === 'string' ? data.replace('"url":"ws://voice"', `"url":"${voice}"`) : (data as ArrayBuffer));
    up.onclose = ({ code, reason }) => socket.close(code >= 4000 ? code : 1011, reason);
  },
  message({ data: { up, waiting } }, message) {
    if (up.readyState === WebSocket.OPEN) up.send(message);
    else waiting.push(message);
  },
  close({ data: { up } }) {
    up.close();
  },
};

async function fetchFor(request: Request, self: Bun.Server<Link>) {
  const { pathname, search, searchParams, protocol, host } = new URL(request.url);
  const isVoice = pathname.startsWith('/rtc');
  if (pathname === '/ws' || (isVoice && request.headers.get('Upgrade') === 'websocket')) {
    // Browsers say who they are in the address, the program in a header
    const Authorization = request.headers.get('Authorization');
    const up = new WebSocket(`ws://127.0.0.1:${isVoice ? VOICE.signals : GAME}${pathname}${search}`, {
      headers: Authorization ? { Authorization } : {},
    });
    up.binaryType = 'arraybuffer';
    if (self.upgrade(request, { data: { up, waiting: [], voice: `${protocol === 'https:' ? 'wss' : 'ws'}://${host}` } })) return;
    up.close();
    return new Response(null, { status: 400 });
  }
  if (pathname === '/bots') {
    setBots(Math.min(98, Math.max(0, Number(searchParams.get('n')) || 0)));
    return new Response(String(bots.length));
  }
  if (pathname === '/godot') return Response.redirect('/godot/');
  if (pathname === '/godot/voice.js') return voice();
  if (pathname.startsWith('/godot/')) return godot(pathname.slice('/godot/'.length));
  const from = await fetch(`http://127.0.0.1:${isVoice ? VOICE.signals : GAME}${pathname}${search}`, {
    headers: { 'Accept-Encoding': 'identity', Authorization: request.headers.get('Authorization') ?? '' },
  });
  return new Response(from.body, { status: from.status, headers: from.headers });
}

const tls = { key: Bun.file(`${CERTIFICATE}/key.pem`), cert: Bun.file(`${CERTIFICATE}/cert.pem`) };
Bun.serve<Link>({ port: 5174, hostname: '0.0.0.0', tls, fetch: fetchFor, websocket });
Bun.serve<Link>({ port: 5175, hostname: 'localhost', fetch: fetchFor, websocket });
console.log('Pawfire at http://localhost:5175/, Godot at http://localhost:5175/godot/, phones on https port 5174');
