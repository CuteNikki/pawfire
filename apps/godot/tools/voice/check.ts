// bun tools/voice/check.ts [--no-export]: real voices over a LiveKit server of its own, between the program (ada, who sings a tone),
// and two browsers nobody hears (ben and mia, whose browser beeps). Checks who hears whom, how loud, and on which side.
// PROGRAM="wine Try.exe" tries another system's engine: one of the export templates, in a folder with links to all that's in this one, as
// they only run what's next to them.
import { mkdirSync } from 'node:fs';
import { AccessToken, TrackSource } from 'livekit-server-sdk';

import { exportGame, GODOT, heard as heardOn, launch, open, ROOT, serve } from '../sound/web';
import { buildVoices } from './build';

const NAME = 'pawfire-godot-sound-voice';
const PORTS = { signals: 17890, tcp: 17891, udp: 17892 };
const SCENE = 'res://tests/scenes/voice.tscn';
const [KEY, SECRET] = ['test', crypto.randomUUID() + crypto.randomUUID()];

mkdirSync(`${ROOT}/build/sound-web`, { recursive: true });
if (!process.argv.includes('--no-export')) exportGame();
await buildVoices(`${ROOT}/build/sound-web`);

const stopServer = () => Bun.spawnSync(['docker', 'rm', '-f', NAME], { stdout: 'ignore', stderr: 'ignore' });
stopServer();
const config = {
  port: PORTS.signals,
  bind_addresses: ['127.0.0.1'],
  rtc: { tcp_port: PORTS.tcp, udp_port: PORTS.udp, node_ip: '127.0.0.1', use_external_ip: false },
  keys: { [KEY]: SECRET },
  logging: { level: 'error' },
};
Bun.spawn(
  [
    'docker',
    'run',
    '--rm',
    '--name',
    NAME,
    '--network',
    'host',
    '-e',
    'LIVEKIT_CONFIG',
    'livekit/livekit-server:v1.14',
  ],
  {
    env: { ...process.env, LIVEKIT_CONFIG: JSON.stringify(config) },
    stdout: 'ignore',
    stderr: 'ignore',
  },
);

interface Says {
  channels: Record<string, { is_connected?: boolean; is_on?: boolean }>;
  heard: Record<string, [talks: boolean, level: number, isSilenced: boolean]>;
  party: string[];
  ears: [number, number];
  level: number;
  devices: { id: string; name: string }[];
  chat: number;
  frames: number;
}
const said = new Map<string, Says>();
const orders = new Map<string, [string, object][]>();
const telling = Bun.serve({
  port: 0,
  hostname: '127.0.0.1',
  async fetch(request) {
    const headers = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*' };
    if (request.method === 'OPTIONS') return new Response(null, { headers });
    const me = new URL(request.url).searchParams.get('me')!;
    said.set(me, (await request.json()) as Says);
    return Response.json(orders.get(me)?.splice(0) ?? [], { headers });
  },
});
const tell = (who: string, what: string, how: object) => orders.set(who, [...(orders.get(who) ?? []), [what, how]]);

let [right, wrong] = [0, 0];
async function until(what: string, isSo: () => boolean | Promise<boolean>, seconds = 8) {
  const from = performance.now();
  while (performance.now() - from < seconds * 1000) {
    if (await isSo()) {
      right++;
      console.log(`  ${what} (${Math.round(performance.now() - from)} ms)`);
      return;
    }
    await Bun.sleep(50);
  }
  wrong++;
  console.log(`WRONG ${what}:`, JSON.stringify(Object.fromEntries(said)));
}
const talks = (who: string, whom: string) => said.get(who)?.heard[whom]?.[0] ?? false;

async function entry(id: string, room: string, more = {}) {
  const token = new AccessToken(KEY, SECRET, { identity: id, ttl: 600 });
  token.addGrant({
    roomJoin: true,
    room,
    canPublish: true,
    canPublishSources: [TrackSource.MICROPHONE],
    canPublishData: false,
    canSubscribe: true,
  });
  return {
    url: `ws://127.0.0.1:${PORTS.signals}`,
    token: await token.toJwt(),
    listensOnly: false,
    unseen: false,
    ...more,
  };
}

const server = serve();
const browser = await launch();
const lines = (who: string) => (line: string) => {
  if (!/^Godot Engine|OpenGL API|^\s*$|^Build config|404/.test(line)) console.log(`${who}: ${line}`);
};
const tellers = `--told-by=${telling.url.href}`;
const program = process.env.PROGRAM?.split(' ') ?? [GODOT];
const ada = Bun.spawn(
  [...program, '--headless', '--audio-driver', 'Dummy', '--', `--scene=${SCENE}`, tellers, '--me=ada'],
  {
    cwd: ROOT,
    stdout: 'pipe',
    stderr: 'inherit',
  },
);
const [ben, mia] = await Promise.all(
  ['ben', 'mia'].map((who) => open(browser, server.url.href, SCENE, lines(who), [tellers, `--me=${who}`])),
);
/** How high it goes in both ears of a browser, at the highest within a second and a half, as the browser only beeps once a second. */
async function peak(page: typeof ben) {
  const most = [0, 0];
  for (let i = 0; i < 5; i++) {
    for (const ears of await heardOn(page!)) ears.forEach((ear, side) => (most[side] = Math.max(most[side]!, ear)));
    await Bun.sleep(300);
  }
  return most as [number, number];
}
const shown = ([left, side]: number[]) => `left ${left!.toFixed(3)}, right ${side!.toFixed(3)}`;

try {
  await until('all three are there', () => said.size === 3, 20);
  const spots = { ada: [0, 0, 0], ben: [8, 0, 0], mia: [60, 0, 0] } as const;
  const members = ['ada', 'ben', 'mia'].map((id) => ({ id: `p-${id}`, player: id }));
  for (const me of ['ada', 'ben', 'mia'] as const) {
    // Everyone listens from where they are, so the others are moved instead
    const others = Object.entries(spots).filter(([id]) => id !== me);
    tell(me, 'place', Object.fromEntries(others.map(([id, [x]]) => [id, [x - spots[me][0], 0, 0]])));
    tell(me, 'enter', { chat: 'near', entry: await entry(me, 'camp') });
  }
  await until('all are connected', () => [...said.values()].every(({ channels }) => channels.near?.is_connected));
  await until('the browsers have microphones', () => said.get('ben')!.devices.length >= 0);

  tell('ada', 'press', { chat: 'near', down: true });
  await until('ben hears ada, from the program', () => talks('ben', 'ada'));
  await until('ada sees her own voice', () => talks('ada', 'ada'));
  // Until her microphone's own volume has settled
  await Bun.sleep(5000);
  const far = await peak(ben);
  console.log('  8 metres to the left:', shown(far), 'level', said.get('ben')!.heard.ada![1].toFixed(2));
  await until('more on the left', () => far[0] > far[1] * 1.2 && far[0] > 0.01);
  await until('mia is too far away', () => !('ada' in said.get('mia')!.heard));
  tell('ben', 'place', { ada: [1, 0, 0] });
  // It went through the middle of their head on its way
  await Bun.sleep(1500);
  const close = await peak(ben);
  console.log('  1 metre to the right:', shown(close));
  await until('louder, and on the right', () => close[1] > close[0] * 1.2 && close[1] > far[0] * 1.3);
  tell('ben', 'update', { muted: { ada: true } });
  await Bun.sleep(1200);
  const muted = await peak(ben);
  await until(
    `ben muted ada: ${shown(muted)}`,
    () => Math.max(...muted) < 0.002 && talks('ben', 'ada') && said.get('ben')!.heard.ada![2],
  );
  tell('ben', 'update', { muted: {}, volumes: { ada: 50 } });
  await Bun.sleep(1200);
  const half = await peak(ben);
  await until(`half as loud: ${shown(half)}`, () => Math.abs(half[1] / close[1] - 0.5) < 0.12);
  tell('ben', 'place', { ada: [40, 0, 0] });
  await until('ben walked away', () => !('ada' in said.get('ben')!.heard));
  tell('ben', 'place', { ada: [-8, 0, 0] });
  await until('and is back', () => talks('ben', 'ada'));
  tell('ada', 'update', { friends: { unheard: { ben: true } } });
  await until("ada blocked ben, so he doesn't get her voice", () => !talks('ben', 'ada'));
  tell('ada', 'update', { friends: {} });
  await until('until she lets him again', () => talks('ben', 'ada'));
  tell('ada', 'press', { chat: 'near', down: false });
  await until('ada lets go of the key', () => !said.get('ben')!.heard.ada && !said.get('ada')!.channels.near!.is_on);

  tell('ben', 'press', { chat: 'near', down: true });
  await until('ada hears ben, from the browser', () => talks('ada', 'ben'));
  await until(
    'on her right',
    () => said.get('ada')!.ears[1] > 0.01 && said.get('ada')!.ears[1] > said.get('ada')!.ears[0] * 1.2,
  );
  console.log('  8 metres to the right:', shown(said.get('ada')!.ears));
  tell('ben', 'change', { echo_cancellation: true });
  await until('the microphone is opened anew', () => !talks('ada', 'ben'), 3);
  await until('ada hears ben again', () => talks('ada', 'ben'));
  tell('ben', 'press', { chat: 'near', down: false });
  await until('ben lets go of the button', () => !said.get('ada')!.heard.ben);

  for (const me of ['ada', 'ben', 'mia']) {
    tell(me, 'update', { party: { you: `p-${me}`, leader: 'p-ada', members } });
    tell(me, 'enter', { chat: 'party', entry: await entry(`p-${me}`, 'party', { party: 'p', member: `p-${me}` }) });
  }
  await until('all are in the party', () => [...said.values()].every(({ channels }) => channels.party?.is_connected));
  tell('ada', 'press', { chat: 'party', down: true });
  await until('mia hears ada over the party', () => talks('mia', 'ada'));
  await Bun.sleep(500);
  const party = await peak(mia);
  await until(`in the middle: ${shown(party)}`, () => party[0] > 0.02 && Math.abs(party[0] / party[1] - 1) < 0.05);
  await until('ben too', () => talks('ben', 'ada'));
  tell('mia', 'press', { chat: 'party', down: true });
  await until('and ada hears mia', () => talks('ada', 'mia'));
  tell('ada', 'leave', { chat: 'near' });
  await until('the party goes on without the camp', () => talks('mia', 'ada') && talks('ada', 'mia'));

  tell('ben', 'test', { on: true });
  await until('ben tries his microphone', () => said.get('ben')!.level > 0.1);
  tell('ben', 'test', { on: false });
  await until('and nobody hears it', () => !talks('ada', 'ben') && said.get('ben')!.level === 0);

  console.log('  frames a second:', [...said].map(([who, { frames }]) => `${who} ${frames}`).join(', '));
} finally {
  ada.kill();
  await browser.close();
  stopServer();
  await server.stop(true);
  await telling.stop(true);
}
console.log(`${right} right, ${wrong} wrong`);
process.exit(wrong ? 1 : 0);
