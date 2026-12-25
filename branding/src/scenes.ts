// Takes pictures of the game for the website: bun scenes.ts <port> <scene...>, while `bun run dev` runs.
// Every scene gets a server of its own on that port, so nobody's game is disturbed. Several can run at once on
// different ports.
import { rm } from 'node:fs/promises';
import { chromium, type Page } from 'playwright';

import { PRESETS } from '../../apps/game/src/game/presets';
import {
  beside,
  CAMPFIRE,
  EVERYONES_CAMP,
  Land,
  landOf,
  parseSavedLook,
  SPECIES,
  type ClientEvent,
  type Emote,
  type Food,
  type LandSeed,
  type Point,
  type Pose,
  type ServerEvent,
  type Species,
  type Touch,
} from '../../packages/shared/src';

declare global {
  interface Window {
    /** The game itself, which is only there while developing. */
    // oxlint-disable-next-line typescript/no-explicit-any
    game: any;
    keep: (i: number, url: string) => Promise<void>;
  }
}

const WEB = 'http://localhost:5173';
/** Into the website, or into a folder of your own with `PICTURES=/some/folder/` to try something. */
const OUT = process.env['PICTURES'] ?? new URL('../../apps/web/public/pictures/', import.meta.url).pathname;
const { atan2, cos, PI, sin } = Math;

const [port = '3380', ...wanted] = process.argv.slice(2);
const browser = await chromium.launch({
  channel: 'chrome',
  args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan', '--ignore-gpu-blocklist'],
});

/** An island with room around the fire, and woods behind it. */
const SEED = 42;
/** Closer than this to where planks end counts as next to them, in metres. */
const EDGE = 0.01;
/** Where a scene takes place: everything in it is placed as if it looked along +z from there. */
interface Stage extends Point {
  rotation: number;
}
let land: Land;
let fire: Stage;
/** Right at the end of the dock, looking out to the sea. */
let dock: Stage;
/** Closes the camp that's open. */
let close = () => {};
process.on('exit', () => close());
/** Opens a camp on the island made out of a seed, or on the big one. */
async function open(seed: number | null = SEED) {
  land = new Land(seed === null ? landOf(EVERYONES_CAMP) : { size: 'medium', seed });
  fire = { ...CAMPFIRE, rotation: land.heading };
  const [planks] = land.decks.filter(({ kind }) => kind === 'dock');
  if (planks) dock = { ...beside(planks, planks.rotation, planks.length - EDGE), rotation: planks.rotation };
  const server = Bun.spawn(['bun', new URL('scene-server.ts', import.meta.url).pathname], {
    env: { ...process.env, PORT: port, SEED: seed === null ? '' : String(seed) },
    stdout: 'ignore',
  });
  close = () => server.kill();
  while (!(await fetch(`http://localhost:${port}/api/camps`).catch(() => null))) await Bun.sleep(100);
}

const preset = (species: Species, name: string) => {
  const found = PRESETS[species].find((one) => one.name === name);
  const look = parseSavedLook(found?.look);
  if (!look) throw new Error(`No ${species} called ${name}`);
  return look;
};
type Look = ReturnType<typeof preset>;
const pose = (stage: Stage, x: number, z: number, yaw: number): Pose => {
  const at = beside(stage, stage.rotation, z, x);
  return { ...at, y: land.floorHeight(at.x, at.z), yaw: yaw + stage.rotation, speed: 0, grounded: true };
};
const facing = (x: number, z: number, to: Point) => atan2(to.x - x, to.z - z);

/** Someone at the camp, played by this script. */
function guest(name: string, look: Look, at: Pose) {
  const socket = new WebSocket(`ws://localhost:${port}/ws`);
  const send = (event: ClientEvent) => socket.send(JSON.stringify(event));
  const { promise, resolve } = Promise.withResolvers<string>();
  socket.onopen = () => send({ type: 'join', name, look, camp: null, browser: null, at });
  socket.onmessage = ({ data }) => {
    if (typeof data !== 'string') return;
    const event = JSON.parse(data) as ServerEvent;
    if (event.type === 'welcome') resolve(event.you);
  };
  return { send, id: promise, leave: () => socket.close() };
}

/** The finest the game can look like. */
const SETTINGS = { resolution: 'extra', shadowDistance: 'far', lamps: '12' };
/** Only the script's own server, whichever the page asks for. */
async function visit(options: Parameters<typeof browser.newContext>[0], at: Pose, name: string, look?: Look) {
  const page = await (await browser.newContext(options)).newPage();
  page.on('pageerror', (error) => console.log('page error', error.message));
  await page.addInitScript(
    ([port, at, settings, save]) => {
      localStorage.setItem('campfire:seen-controls', 'yes');
      localStorage.setItem('campfire:settings', JSON.stringify(settings));
      localStorage.setItem('campfire:look', JSON.stringify(save));
      const Real = WebSocket;
      window.WebSocket = class extends Real {
        constructor(url: string | URL, protocols?: string | string[]) {
          super(String(url).endsWith('/ws') ? `ws://localhost:${port}/ws` : url, protocols);
        }
        override send(data: string) {
          super.send(data.includes('"type":"join"') ? JSON.stringify({ ...JSON.parse(data), at }) : data);
        }
      };
    },
    [port, at, SETTINGS, { name, look, kept: [], catches: {} }] as const,
  );
  await page.goto(WEB);
  const play = page.locator('[role=toolbar] button:has-text("Play")').first();
  // The game shows what goes with whatever it was started with
  await (options?.hasTouch ? play.tap() : play.click());
  await page.waitForFunction('window.game?.playing');
  return page;
}
/** Pictures get three times as sharp as the page is large, and are made smaller again. */
const photographer = (at: Pose, width = 1200, height = 675) =>
  visit({ viewport: { width, height }, deviceScaleFactor: 2 }, at, 'Camera');
async function say(page: Page, ...commands: string[]) {
  for (const command of commands) {
    await page.keyboard.press('Enter');
    await page.keyboard.type(command);
    await page.keyboard.press('Enter');
    await page.waitForTimeout(500);
  }
}

type Spot = [x: number, y: number, z: number];
type View = {
  stage: Stage;
  /** Heights are above the floor where the stage is. */
  from: Spot;
  to: Spot;
  fov?: number;
  /** Whatever is closer to the camera than this isn't in the picture. */
  near?: number;
};
/** Where a spot of a scene is in the world. */
const inWorld = ({ stage, from, to }: View) => {
  const floor = land.floorHeight(stage.x, stage.z);
  const spot = ([x, y, z]: Spot): Spot => {
    const at = beside(stage, stage.rotation, z, x);
    return [at.x, y + floor, at.z];
  };
  return { from: spot(from), to: spot(to) };
};
/** Runs ffmpeg, and says what went wrong if something did. */
const convert = (...args: string[]) => {
  // One of its encoders talks a lot otherwise
  const env = { ...process.env, SVT_LOG: '1' };
  const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', ...args], { env });
  if (stderr.length) console.log(stderr.toString());
};
const bytesOf = (url: string) => Buffer.from(url.split(',')[1] ?? '', 'base64');
/** Where pictures go before they are what the website needs. */
const DRAFTS = `${process.env['TMPDIR'] ?? '/tmp'}/pawfire-scenes-${port}`;
/** What it takes for flat colors and thin lines to stay clean. */
const QUALITY = '92';
const toWebp = (from: string, name: string, width: number) =>
  convert('-i', from, '-vf', `scale=${width}:-2:flags=lanczos`, '-quality', QUALITY, `${OUT}${name}.webp`);

/**
 * Puts the game's camera where a scene is seen from, and takes away whoever holds it. From then on everyone behaves for
 * it: who isn't in the picture hardly moves, and those who hug show their faces. Waits until all guests are there.
 */
async function aim(page: Page, guests: number, view: View) {
  await page.evaluate(
    ({ from, to, fov, near }) => {
      const { game } = window;
      const { me, orbit, world } = game;
      const { camera } = orbit;
      // From behind whoever looks at it
      orbit.yaw = Math.atan2(from[0] - to[0], from[2] - to[2]);
      orbit.update = () => {
        Object.assign(camera, { fov, near });
        camera.updateProjectionMatrix();
        camera.position.set(...from);
        camera.lookAt(...to);
        camera.updateMatrixWorld();
      };
      const { clearView } = game;
      game.clearView = (eyes: unknown) => {
        clearView.call(game, eyes);
        me.cat.root.visible = false;
      };
      // Rain and snow fall around whoever holds the camera otherwise
      const { precipitation } = game;
      const { update: fall } = precipitation;
      precipitation.update = (seconds: number, weather: unknown) =>
        fall.call(precipitation, seconds, weather, camera.position);
      // Nothing has to be see-through for them to be seen: that's for what is between the camera and here
      const { island } = world;
      const { update } = island;
      island.update = (...now: unknown[]) => {
        update.apply(island, now);
        island.air.sight.value.set(0, 0, -1);
      };
    },
    { ...inWorld(view), fov: view.fov ?? 38, near: view.near ?? 0.1 },
  );
  await page.waitForFunction((count) => window.game.others.size >= count, guests);
}
/** One picture of what the camera sees, with everyone's eyes open and smiling unless they do something else. */
async function shoot(page: Page, name: string, width: number, smiling = true) {
  const url = await page.evaluate((smiling) => {
    const { game } = window;
    game.renderer.setAnimationLoop(null);
    game.frame();
    if (smiling) for (const { cat } of game.others.values()) cat.paint.setFace('open', 'smile');
    game.renderer.render(game.scene, game.orbit.camera);
    return game.renderer.domElement.toDataURL('image/png') as string;
  }, smiling);
  await Bun.write(`${DRAFTS}/${name}.png`, bytesOf(url));
  toWebp(`${DRAFTS}/${name}.png`, name, width);
  console.log(name);
}
const FPS = 30;
/** How many pictures the end of a film takes to turn into its beginning. */
const SEAM = 12;
/** The same for the sea under northern lights, which moves a lot, but softly. */
const SOFT_SEAM = 50;
/** How much longer than needed is filmed, in seconds, to find two moments that look the same. */
const SPARE = 7;
/**
 * Between which pictures, so many apart, a film can repeat without anyone noticing: where they, and those before them, are
 * most alike.
 */
function findLoop(folder: string, length: number, seam: number) {
  const [width, height] = [96, 60];
  const small = Bun.spawnSync(
    ['ffmpeg', '-loglevel', 'error', '-i', `${folder}/%d.jpg`, '-vf', `scale=${width}:${height}`].concat([
      '-f',
      'rawvideo',
      '-pix_fmt',
      'gray',
      '-',
    ]),
  ).stdout;
  const size = width * height;
  const count = small.length / size;
  const apart = (one: number, other: number) => {
    let sum = 0;
    for (let i = 0; i < size; i++) sum += ((small[one * size + i] ?? 0) - (small[other * size + i] ?? 0)) ** 2;
    return sum / size;
  };
  let best = { start: seam, end: count, apart: Infinity };
  for (let start = seam; start + length <= count; start++) {
    const end = start + length;
    let sum = 0;
    for (let back = 1; back <= seam && sum < best.apart; back += 3) sum += apart(start - back, end - back);
    if (sum < best.apart) best = { start, end, apart: sum };
  }
  return best;
}
/** Half the size for browsers that can read it, and one that all of them can. What `input` calls `film` is what they show. */
function encode(name: string, input: string[]) {
  const colors = ['-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-color_range', 'tv'];
  const picture = ['-map', '[film]', ...colors, '-movflags', '+faststart', '-an'];
  convert(...input, ...picture, '-c:v', 'libsvtav1', '-crf', '33', '-preset', '4', `${OUT}${name}.av1.mp4`);
  convert(...input, ...picture, '-c:v', 'libx264', '-crf', '22', '-preset', 'slow', `${OUT}${name}.mp4`);
}

/** Something on a stick, by how many seconds it has been over the fire, and whether it still is. */
interface Cooked {
  food: Food;
  age: number;
  isOver: boolean;
}
/** What a guest does at a moment of a film, in seconds: an emote, a few steps, or what the server would tell. */
type Cue = { at: number; id: string } & (
  | { emote: Emote; to?: string }
  | { from: Pose; to: Pose; seconds: number }
  | { event: Exclude<ServerEvent, { type: 'snack' }> }
  | { how: Extract<ServerEvent, { type: 'snack' }>['how']; cooked: Cooked | null; other?: string }
);
interface Film {
  width: number;
  /** How many pictures its end takes to turn into its beginning. */
  seam?: number;
  spare?: number;
  cues?: Cue[];
  /** Whose food stays as it is, so that it looks the same in the end, and how many seconds it has been over the fire. */
  still?: Record<string, number>;
}
/**
 * Some seconds of the game going on, as a film without sound that repeats without a jump. The game's clock waits for every
 * picture, so it's smooth however long they take.
 */
async function film(
  page: Page,
  name: string,
  seconds: number,
  { width, seam = SEAM, spare = SPARE, cues = [], still = {} }: Film,
) {
  const folder = `${DRAFTS}/${name}`;
  const loop = Math.round(seconds * FPS);
  await page.exposeFunction('keep', (i: number, url: string) => Bun.write(`${folder}/${i}.jpg`, bytesOf(url)));
  await page.evaluate(
    async ({ count, loop, step, cues, still }) => {
      const { game, keep } = window;
      game.renderer.setAnimationLoop(null);
      // The server's clock doesn't wait, so what it says from now on would only confuse
      const tell = game.handle.bind(game);
      game.handle = () => {};
      // One that is there at the end and not at the beginning would disappear
      const { creatures } = game.world;
      for (const { mesh } of creatures.flocks) creatures.root.remove(mesh);
      // What drifts by never comes back in time, so the sky goes back and forth instead, once for every round
      const { sky } = game;
      const { update, hour } = sky;
      Object.defineProperty(sky, 'hour', { get: () => hour, set() {} });
      sky.update = (_: number, ...rest: unknown[]) => update.call(sky, 0, ...rest);
      const clocks = [sky.clouds.time, sky.dome.material.uniforms.time];
      clocks.push(sky.lights.root.children[0].material.uniforms.auroraTime);
      const starts = clocks.map(({ value }) => value);
      const reach = (loop * step) / 1000 / 4;
      let now = performance.now();
      performance.now = () => now;
      for (let i = 0; i < count; i++) {
        now += step;
        const swing = Math.sin((i / loop) * Math.PI * 2) * reach;
        clocks.forEach((clock, k) => (clock.value = starts[k] + swing));
        for (const cue of cues) {
          const passed = (i * step) / 1000 - cue.at;
          const { motion } = game.others.get(cue.id);
          if (!('from' in cue)) {
            if (passed < 0 || passed >= step / 1000) continue;
            const { id } = cue;
            if ('emote' in cue)
              game.others
                .get(id)
                .playLater({ id, emote: cue.emote, to: cue.to, dance: { seed: 0, since: game.now } }, now);
            else if ('event' in cue) tell(cue.event, now);
            else {
              const { how, cooked, other } = cue;
              const since = game.now - (cooked?.age ?? 0) * 1000;
              const snack = cooked && { food: cooked.food, since, taken: cooked.isOver ? null : game.now };
              tell({ type: 'snack', id, snack, how, other }, now);
            }
          } else if (passed >= 0 && passed < cue.seconds + step / 1000) {
            const { from, to, seconds } = cue;
            const part = Math.min(1, passed / seconds);
            const mix = (a: number, b: number) => a + (b - a) * part;
            const speed = part < 1 ? Math.hypot(to.x - from.x, to.z - from.z) / seconds : 0;
            const [x, y, z, yaw] = [mix(from.x, to.x), mix(from.y, to.y), mix(from.z, to.z), mix(from.yaw, to.yaw)];
            motion.add(game.now, { x, y, z, yaw, speed, grounded: true });
          }
        }
        for (const [id, age] of Object.entries(still)) {
          const { snack } = game.others.get(id).skewer;
          if (snack) snack.since = game.now - age * 1000;
        }
        game.frame();
        await keep(i, game.renderer.domElement.toDataURL('image/jpeg', 0.97));
      }
    },
    { count: Math.round((seconds + spare) * FPS), loop, step: 1000 / FPS, cues, still },
  );
  const { start, end, apart } = findLoop(folder, loop, seam);
  const blend = `duration=${seam / FPS}:offset=${(end - start - seam) / FPS}`;
  const seamless = [
    // Colors the way every browser expects them in a film
    `scale=${width}:-2:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv420p,split[a][b]`,
    `[a]trim=start_frame=${start}:end_frame=${end},setpts=PTS-STARTPTS[rest]`,
    `[b]trim=start_frame=${start - seam}:end_frame=${start},setpts=PTS-STARTPTS[first]`,
    `[rest][first]xfade=${blend},format=yuv420p[film]`,
  ];
  encode(name, ['-framerate', String(FPS), '-i', `${folder}/%d.jpg`, '-filter_complex', seamless.join(';')]);
  // What's there before it plays is where it begins
  toWebp(`${folder}/${start}.jpg`, name, width);
  // Hundreds of large pictures
  await rm(folder, { recursive: true });
  console.log(name, `${((end - start) / FPS).toFixed(1)} s, ${apart.toFixed(1)} apart`);
}

/** What the website's first screen looks like in each season, on light pages and on dark ones. */
const OPENINGS = {
  spring: {
    day: ['/season spring', '/weather clear', '/time 9:30'],
    night: ['/season spring', '/weather clear', '/time 20:40'],
  },
  summer: {
    day: ['/season summer', '/weather clear', '/time 18:50'],
    night: ['/season summer', '/weather clear', '/time 23:00'],
  },
  fall: {
    day: ['/season fall', '/weather clear', '/time 17:50'],
    night: ['/season fall', '/weather clear', '/time 20:15'],
  },
  winter: {
    day: ['/season winter', '/weather clear', '/time 8:00'],
    night: ['/season winter', '/weather aurora'],
  },
};
type Season = keyof typeof OPENINGS;
type Time = keyof (typeof OPENINGS)[Season];
/** The same place on a wide screen and on a phone. */
const FRAMES = {
  wide: { size: [1280, 800], view: { from: [0, 0.75, 6.7], to: [0, 2.38, 0], fov: 46, width: 2560 } },
  tall: { size: [480, 960], view: { from: [0, 0.95, 6.9], to: [0, 3.1, 0], fov: 72, width: 1080, near: 2.2 } },
} satisfies Record<string, { size: [number, number]; view: Omit<View, 'stage'> & { width: number } }>;
/** Films everyone at the fire, with room in the sky for the headline. */
async function opening(season: Season, time: Time, frame: keyof typeof FRAMES) {
  await open();
  const { size, view } = FRAMES[frame];
  const seats = [-1.42, -0.86, -0.34, 0.34, 0.86, 1.42];
  const guests = FRIENDS.map((look, i) => {
    const turn = PI + (seats[i] ?? 0);
    const [x, z] = [sin(turn) * 2.05, cos(turn) * 2.05];
    return guest(`Friend ${i}`, look, pose(fire, x, z, turn + PI - (seats[i] ?? 0) * 0.42));
  });
  const page = await photographer(pose(fire, 9, 12, 0), ...size);
  await aim(page, guests.length, { ...view, stage: fire });
  const isAurora = season === 'winter' && time === 'night';
  // Some nights have one of their own
  if (!isAurora)
    await page.evaluate(() => Object.defineProperty(window.game.sky, 'aurora', { get: () => 'none', set() {} }));
  await say(page, ...OPENINGS[season][time]);
  for (const { send } of guests) send({ type: 'emote', emote: 'sit' });
  await page.waitForTimeout(6500);
  await film(page, `hero-${season}-${time}-${frame}`, 8, { width: view.width });
}
const FRIENDS = [
  preset('dog', 'Golden'),
  preset('otter', 'River otter'),
  preset('raccoon', 'Raccoon'),
  preset('bunny', 'Cottontail'),
  preset('redPanda', 'Red panda'),
  preset('cat', 'Rose'),
];

/**
 * How islands are flown around: for how many seconds each, how many pictures one takes to turn into the next, how far
 * around, and from how high up as an angle.
 */
const FLIGHT = { seconds: 3.5, seam: 15, turns: { from: -0.15, by: 0.3 }, up: 1, fov: 48 };
/** How much of the picture's width each one takes, larger ones more of it, and from where it's seen, for it to lie across. */
const ISLANDS: { island: LandSeed; share: number; turn: number }[] = [
  { island: { size: 'small', seed: 3 }, share: 0.5, turn: 0 },
  { island: { size: 'medium', seed: 5 }, share: 0.66, turn: 0 },
  { island: { size: 'large', seed: 7 }, share: 0.8, turn: PI / 2 },
  { island: { size: 'huge', seed: 153 }, share: 0.9, turn: 0 },
];
/** The middle of an island with everything around it, and how far it reaches from there, in metres. */
function extentOf(island: LandSeed) {
  const land = new Land(island);
  const dry: Point[] = [];
  for (let x = -land.half; x < land.half; x += 3)
    for (let z = -land.half; z < land.half; z += 3) if (land.terrainHeight(x, z) > 0) dry.push({ x, z });
  const middle = (of: (spot: Point) => number) => (Math.max(...dry.map(of)) + Math.min(...dry.map(of))) / 2;
  const at = { x: middle(({ x }) => x), z: middle(({ z }) => z) };
  return { ...at, reach: Math.max(...dry.map(({ x, z }) => Math.hypot(x - at.x, z - at.z))) };
}

const SCENES: Record<string, () => Promise<void>> = {
  /** The website's first screen, each on a server of its own as well: `hero-spring-day-wide` */
  ...Object.fromEntries(
    (Object.keys(OPENINGS) as Season[]).flatMap((season) =>
      (['day', 'night'] as const).flatMap((time) =>
        (Object.keys(FRAMES) as (keyof typeof FRAMES)[]).map((frame) => [
          `hero-${season}-${time}-${frame}`,
          () => opening(season, time, frame),
        ]),
      ),
    ),
  ),
  async fishing() {
    await open();
    const z = -0.35;
    const looks = [preset('axolotl', 'Snorkeler'), preset('cat', 'Fisher'), preset('mouse', 'Cheese')];
    const guests = looks.map((look, i) => guest(`Fisher ${i}`, look, pose(dock, -1.05 + i * 1.05, z, (i - 1) * 0.12)));
    const page = await photographer(pose(dock, 0, -14, 0));
    await say(page, '/season summer', '/weather clear', '/time 19:10');
    await aim(page, guests.length, { stage: dock, from: [-3, 0.8, z + 4.5], to: [0.45, 0.66, z], fov: 37 });
    guests[0]?.send({ type: 'cast', at: beside(dock, dock.rotation, z + 4, -0.9) });
    guests[1]?.send({ type: 'cast', at: beside(dock, dock.rotation, z + 4.4, 1.4) });
    guests[2]?.send({ type: 'emote', emote: 'sit' });
    const [id] = await Promise.all(guests.map((one) => one.id));
    if (!id) return;
    await page.waitForTimeout(5200);
    const caught = { kind: 'perch', size: 28, style: 7 } as const;
    // Throws it back, for the film to start over
    const cues: Cue[] = [
      { at: 2, id, event: { type: 'bite', id } },
      { at: 2.7, id, event: { type: 'catch', id, catch: caught } },
      { at: 6.6, id, event: { type: 'release', id, at: beside(dock, dock.rotation, z + 3.2, -0.8) } },
      { at: 8, id, event: { type: 'fishing', id, at: beside(dock, dock.rotation, z + 4, -0.9) } },
    ];
    await film(page, 'fishing', 11, { width: 2160, spare: 1.5, cues });
  },
  async dancing() {
    await open();
    const looks = [
      preset('fox', 'Red fox'),
      preset('sheep', 'Cloud'),
      preset('monkey', 'Hula'),
      preset('bear', 'Panda'),
      preset('deer', 'Fawn'),
    ];
    const guests = looks.map((look, i) =>
      guest(`Dancer ${i}`, look, pose(fire, -1.9 + i * 0.95, 5.6 - Math.abs(i - 2) * 0.3, 0)),
    );
    const page = await photographer(pose(fire, 9, 14, 0));
    await say(page, '/season spring', '/weather clear', '/time 10:30');
    await aim(page, guests.length, { stage: fire, from: [0.5, 0.95, 9.4], to: [0, 0.72, 5], fov: 40 });
    for (const { send } of guests) send({ type: 'emote', emote: 'dance', seed: 22 });
    await page.waitForTimeout(2300);
    await film(page, 'dancing', 5, { width: 2160 });
  },
  /** They hug, take a step back, and one gets a pat on the head. */
  async hug() {
    await open();
    const [x, z] = [3.4, 4.4];
    // Half towards each other, and half towards the camera
    const yaws = [0.22, -0.75] as const;
    const apart = [pose(fire, x - 0.43, z, yaws[0]), pose(fire, x + 0.43, z, yaws[1])] as const;
    const close = [pose(fire, x - 0.19, z, yaws[0]), pose(fire, x + 0.19, z, yaws[1])] as const;
    // Only while they hug, when their heads turn to the camera
    const hugging = [pose(fire, x - 0.19, z, PI / 2), pose(fire, x + 0.19, z, -PI / 2)] as const;
    const guests = [
      guest('One', preset('bunny', 'Lilac'), apart[0]),
      guest('Two', preset('bear', 'Teddy'), apart[1]),
    ] as const;
    const page = await photographer(pose(fire, 12, 14, 0));
    await say(page, '/season fall', '/weather clear', '/time 17:50');
    await aim(page, guests.length, { stage: fire, from: [x + 0.5, 0.85, z + 3], to: [x, 0.62, z], fov: 34 });
    const [one, two] = await Promise.all([guests[0].id, guests[1].id]);
    await page.waitForTimeout(1500);
    const ids = [one, two] as const;
    const both = (at: number, seconds: number, from: typeof apart, to: typeof apart) =>
      ([0, 1] as const).map((i): Cue => ({ at, id: ids[i], from: from[i], to: to[i], seconds }));
    const cues: Cue[] = [
      ...both(1.1, 0.45, apart, close),
      { at: 1.6, id: one, emote: 'hug', to: two },
      { at: 1.6, id: two, emote: 'hug', to: one },
      ...both(1.75, 0.3, close, hugging),
      ...both(5.45, 0.3, hugging, close),
      ...both(5.85, 0.45, close, apart),
      { at: 6.5, id: one, emote: 'pat', to: two },
    ];
    await film(page, 'hug', 9.2, { width: 1800, spare: 1.8, cues });
  },
  async cooking() {
    await open(null);
    // Those who hand something over sit closer together, where both of their faces can be seen past the fire
    const cooks: [look: Look, food: Food | null, turn: number, age: number][] = [
      [preset('raccoon', 'Camper'), 'marshmallow', -1.6, 0],
      [preset('redPanda', 'Red panda'), null, -2.2, 0],
      [preset('cat', 'Calico'), 'sausage', 2.6, 13],
      [preset('bunny', 'Cottontail'), 'corn', 1.75, 14],
    ];
    const guests = cooks.map(([look, , turn], i) =>
      guest(`Cook ${i}`, look, pose(fire, sin(turn) * 1.9, cos(turn) * 1.9, turn + PI)),
    );
    const page = await photographer(pose(fire, 9, 14, 0));
    await say(page, '/season fall', '/weather clear', '/time 18:30');
    await aim(page, guests.length, { stage: fire, from: [1.28, 1.9, 2.5], to: [-1.1, 0.5, -0.65] });
    for (const { send } of guests) send({ type: 'emote', emote: 'sit' });
    await page.waitForTimeout(800);
    for (const [i, [, food]] of cooks.entries()) if (food) guests[i]?.send({ type: 'cook', food });
    const ids = await Promise.all(guests.map(({ id }) => id));
    const [giver, taker] = ids;
    if (!giver || !taker) return;
    await page.waitForTimeout(1500);
    // The next one is as far in the end as this one is now
    const [length, next] = [13, 6.4];
    const age = length - next;
    const golden = { food: 'marshmallow', age: age + 1.6, isOver: false } as const;
    const cues: Cue[] = [
      { at: 0, id: giver, how: 'cook', cooked: { ...golden, age, isOver: true } },
      { at: 1.6, id: giver, how: 'take', cooked: golden },
      { at: 2.7, id: giver, how: 'give', cooked: null, other: taker },
      { at: 2.7, id: taker, how: 'get', cooked: golden, other: giver },
      { at: 4.3, id: taker, how: 'eat', cooked: null },
      { at: next, id: giver, how: 'cook', cooked: { ...golden, age: 0, isOver: true } },
    ];
    const still = Object.fromEntries(cooks.flatMap(([, , , age], i) => (age && ids[i] ? [[ids[i], age]] : [])));
    await film(page, 'cooking', length, { width: 2160, spare: 1.2, cues, still });
  },
  /** Many of them around the fire of the big island. */
  async crowd() {
    await open(null);
    const kinds = Object.keys(PRESETS) as Species[];
    const ring = (radius: number, from: number, count: number, emoteOf: (i: number) => Exclude<Emote, Touch>) =>
      Array.from({ length: count }, (_, i) => ({
        radius,
        turn: from + (2 * (PI - from) * i) / (count - 1),
        emote: emoteOf(i),
      }));
    const spots = [
      ...ring(3.3, 1.2, 9, () => 'sit'),
      ...ring(5.2, 1.5, 13, (i) => (i % 3 ? 'dance' : 'cheer')),
      ...ring(7.6, 1.9, 11, (i) => (i % 2 ? 'wave' : 'dance')),
    ]
      .map(({ radius, turn, emote }) => ({ at: pose(fire, sin(turn) * radius, cos(turn) * radius, turn + PI), emote }))
      .filter(({ at }) => !land.isBlocked(at.x, at.z));
    const page = await photographer(pose(fire, 9, 24, 0), 1600, 800);
    await say(page, '/season summer', '/weather clear', '/time 18:30');
    const guests = spots.map(({ at, emote }, i) => {
      const looks = PRESETS[kinds[(i * 5) % kinds.length] ?? 'cat'];
      const look = parseSavedLook(looks[(i * 7 + Math.floor(i / kinds.length)) % looks.length]?.look);
      return { emote, ...guest(`Guest ${i}`, look ?? preset('cat', 'Rose'), at) };
    });
    await aim(page, guests.length, { stage: fire, from: [0, 2.3, 9.5], to: [0, 1.5, 0], fov: 37 });
    await page.waitForTimeout(4000);
    for (const { send, emote } of guests) send({ type: 'emote', emote, seed: emote === 'dance' ? 22 : undefined });
    await page.waitForTimeout(1200);
    await shoot(page, 'crowd', 3200, false);
  },
  async christmas() {
    await open();
    // Wherever this island has room for it, seen from the fire
    const { x, z } = land.winter.tree;
    const tree: Stage = { x, z, rotation: atan2(fire.x - x, fire.z - z) };
    const spots = [
      [-1.35, 1.75],
      [-0.45, 2.15],
      [1.25, 1.8],
    ] as const;
    const looks = [preset('deer', "Santa's helper"), preset('redPanda', 'Cookie'), preset('sheep', 'Snowed in')];
    const camera = { x: 0.2, z: 5.4 };
    const guests = looks.map((look, i) => {
      const [dx, dz] = spots[i] ?? [0, 0];
      return guest(`Carol ${i}`, look, pose(tree, dx, dz, facing(dx, dz, camera)));
    });
    const page = await photographer(pose(fire, 9, 12, 0), 900, 900);
    await say(page, '/season christmas', '/weather snow', '/time 21:00');
    await aim(page, guests.length, { stage: tree, from: [camera.x, 1.3, camera.z], to: [0, 1.55, 0], fov: 52 });
    guests[0]?.send({ type: 'light', on: true });
    const [deer, panda, sheep] = await Promise.all(guests.map(({ id }) => id));
    if (!deer || !panda || !sheep) return;
    await page.waitForTimeout(3500);
    const cues: Cue[] = [
      { at: 1.6, id: sheep, emote: 'wave' },
      { at: 3.4, id: panda, emote: 'cheer' },
      { at: 5.6, id: deer, emote: 'wave' },
    ];
    await film(page, 'christmas', 9, { width: 1440, spare: 2, cues });
  },
  /** Two on the dock, looking at the northern lights. */
  async dock() {
    await open();
    const z = -0.3;
    const guests = [
      guest('One', preset('fox', 'Red fox'), pose(dock, -0.42, z, 0.12)),
      guest('Two', preset('cat', 'Rose'), pose(dock, 0.42, z, -0.12)),
    ];
    const page = await photographer(pose(dock, 0, -14, 0), 1280, 512);
    await aim(page, guests.length, { stage: dock, from: [0, 1.05, z - 4.6], to: [0, 1.35, z], fov: 36 });
    await say(page, '/season summer', '/weather aurora');
    for (const { send } of guests) send({ type: 'emote', emote: 'sit' });
    guests[1]?.send({ type: 'light', on: true });
    await page.waitForTimeout(5500);
    await film(page, 'dock', 8, { width: 2560, seam: SOFT_SEAM });
  },
  /** What a phone shows, with its buttons. */
  async phone() {
    await open();
    const guests = [
      guest('Mochi', preset('cat', 'Calico'), pose(fire, -0.7, 2.6, 0.3)),
      guest('Biscuit', preset('raccoon', 'Camper'), pose(fire, 0.9, 2.3, -0.3)),
    ];
    await Promise.all(guests.map(({ id }) => id));
    guests[0]?.send({ type: 'season', change: 'summer' });
    guests[0]?.send({ type: 'weather', change: 'clear' });
    guests[0]?.send({ type: 'time', hour: 18.6 });
    await Bun.sleep(300);
    const page = await visit(
      { viewport: { width: 740, height: 360 }, hasTouch: true, isMobile: true, deviceScaleFactor: 3 },
      pose(fire, 0.1, 4.4, PI),
      'You',
      preset('fox', 'Little Red'),
    );
    await page.waitForTimeout(4500);
    guests[1]?.send({ type: 'emote', emote: 'wave' });
    guests[0]?.send({ type: 'chat', text: 'come sit with us!' });
    await page.waitForTimeout(700);
    await page.screenshot({ path: `${DRAFTS}/phone.png` });
    toWebp(`${DRAFTS}/phone.png`, 'phone', 2220);
    console.log('phone');
  },
  /** Islands of every size from high above, one after the other. */
  async islands() {
    await open(null);
    const page = await photographer(pose(fire, 9, 24, 0), 1080, 810);
    await say(page, '/season summer', '/weather clear', '/time 10:30');
    const folder = `${DRAFTS}/islands`;
    const [count, seam] = [FLIGHT.seconds * FPS, FLIGHT.seam];
    await page.exposeFunction('keep', (i: number, url: string) => Bun.write(`${folder}/${i}.jpg`, bytesOf(url)));
    for (const [k, { island, share, turn }] of ISLANDS.entries()) {
      const { reach, ...middle } = extentOf(island);
      const wide = Math.tan((FLIGHT.fov / 360) * PI) * (4 / 3);
      const away = reach / wide / share;
      await page.evaluate(
        async ({ island, middle, away, starts, first, count, seam, step, flight }) => {
          const { game, keep } = window;
          game.handle = () => {};
          game.goTo(island);
          await new Promise((done) => setTimeout(done, 2500));
          game.renderer.setAnimationLoop(null);
          const { clearView } = game;
          game.clearView = (eyes: unknown) => {
            clearView.call(game, eyes);
            game.me.cat.root.visible = false;
          };
          const { camera } = game.orbit;
          // Nothing gets lost in the distance
          const { sky } = game;
          const { update } = sky;
          sky.update = (...now: unknown[]) => {
            update.apply(sky, now);
            Object.assign(sky.fog, { near: away * 1.4, far: away * 5 });
          };
          let turn = 0;
          game.orbit.update = () => {
            Object.assign(camera, { fov: flight.fov });
            camera.updateProjectionMatrix();
            const [out, high] = [Math.cos(flight.up) * away, Math.sin(flight.up) * away];
            camera.position.set(middle.x + Math.sin(turn) * out, high, middle.z + Math.cos(turn) * out);
            camera.lookAt(middle.x, 0, middle.z);
            camera.updateMatrixWorld();
          };
          const clock = performance.now;
          let now = performance.now();
          performance.now = () => now;
          for (let i = 0; i < count + seam; i++) {
            now += step;
            turn = starts + flight.turns.from + (flight.turns.by * i) / count;
            game.frame();
            await keep(first + i, game.renderer.domElement.toDataURL('image/jpeg', 0.97));
          }
          performance.now = clock;
          game.clearView = clearView;
          sky.update = update;
          game.renderer.setAnimationLoop(() => game.frame());
        },
        {
          island,
          middle,
          away,
          starts: turn,
          first: k * (count + seam),
          count,
          seam,
          step: 1000 / FPS,
          flight: FLIGHT,
        },
      );
    }
    // Each fades into the next one, and the last one into the first
    const parts = ISLANDS.map((_, k) => {
      const from = k * (count + seam);
      return `[s${k}]trim=start_frame=${from}:end_frame=${from + count + seam},setpts=PTS-STARTPTS[p${k}]`;
    });
    const fades = ISLANDS.slice(1).map((_, k) => {
      const offset = `duration=${seam / FPS}:offset=${((k + 1) * count) / FPS}`;
      return `[${k ? `f${k}` : 'p0'}][p${k + 1}]xfade=${offset}[f${k + 1}]`;
    });
    const last = ISLANDS.length - 1;
    const total = ISLANDS.length * count;
    const seamless = [
      `scale=1440:-2:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv420p,split=${ISLANDS.length}${ISLANDS.map((_, k) => `[s${k}]`).join('')}`,
      ...parts,
      ...fades,
      `[f${last}]split[a][b]`,
      `[a]trim=start_frame=${seam}:end_frame=${total + seam},setpts=PTS-STARTPTS[rest]`,
      `[b]trim=start_frame=0:end_frame=${seam},setpts=PTS-STARTPTS[first]`,
      `[rest][first]xfade=duration=${seam / FPS}:offset=${(total - seam) / FPS},format=yuv420p[film]`,
    ];
    encode('islands', ['-framerate', String(FPS), '-i', `${folder}/%d.jpg`, '-filter_complex', seamless.join(';')]);
    toWebp(`${folder}/${seam}.jpg`, 'islands', 1440);
    await rm(folder, { recursive: true });
    console.log('islands', `${(total / FPS).toFixed(1)} s`);
  },
  /** Every animal in some of its outfits, cut out. */
  async animals() {
    await open();
    // Facing the sun, whichever way the camp looks
    const page = await photographer(pose(fire, 0, 9, -fire.rotation), 360, 420);
    await say(page, '/season summer', '/weather clear', '/time 10:30');
    await page.waitForTimeout(1500);
    for (const species of SPECIES) {
      const looks = [0, 12, 14, 17].map((i) => PRESETS[species][i]?.look).filter((look) => look !== undefined);
      const pictures = await page.evaluate((looks) => {
        // oxlint-disable-next-line typescript/no-explicit-any
        const game = (window as any).game;
        const { renderer, scene } = game;
        const { cat } = game.me;
        const { camera } = game.orbit;
        renderer.setAnimationLoop(null);
        const { width, height } = renderer.domElement;
        // Everything that can be seen but the character. The lamps have to stay.
        type Thing = {
          visible: boolean;
          isMesh?: boolean;
          isPoints?: boolean;
          isSprite?: boolean;
          isLine?: boolean;
          children: Thing[];
        };
        const others: Thing[] = [];
        const look = (one: Thing) => {
          if (one === cat.root) return;
          if (one.visible && (one.isMesh || one.isPoints || one.isSprite || one.isLine)) others.push(one);
          else one.children.forEach(look);
        };
        look(scene);
        const { background, fog } = scene;
        const read = (color: string) => {
          scene.background = new fog.color.constructor(color);
          renderer.render(scene, camera);
          const canvas = document.createElement('canvas');
          [canvas.width, canvas.height] = [width, height];
          const context = canvas.getContext('2d')!;
          context.drawImage(renderer.domElement, 0, 0);
          return { canvas, context, image: context.getImageData(0, 0, width, height) };
        };
        return looks.map((look) => {
          game.setLook(look);
          cat.updateFace = () => {};
          cat.paint.setFace('open', 'smile');
          for (let i = 0; i < 60; i++) cat.update({ speed: 0, grounded: true, depth: 0, time: 0 }, 1 / 60);
          cat.paint.setFace('open', 'smile');
          const { x, y, z } = cat.root.position;
          const turn = cat.root.rotation.y + 0.32;
          camera.clearViewOffset();
          camera.fov = 26;
          camera.updateProjectionMatrix();
          camera.position.set(x + Math.sin(turn) * 3.6, y + 0.86, z + Math.cos(turn) * 3.6);
          camera.lookAt(x, y + 0.76, z);
          camera.updateMatrixWorld();
          for (const one of others) one.visible = false;
          scene.fog = null;
          // What differs between black and white behind it is see-through
          const [black, white] = [read('#000'), read('#fff')];
          for (const one of others) one.visible = true;
          [scene.background, scene.fog] = [background, fog];
          const [b, w] = [black.image.data, white.image.data];
          for (let i = 0; i < b.length; i += 4) {
            const seen = 255 - Math.max(0, (w[i + 1] ?? 0) - (b[i + 1] ?? 0));
            for (let k = 0; k < 3; k++) b[i + k] = seen ? Math.min(255, ((b[i + k] ?? 0) * 255) / seen) : 0;
            b[i + 3] = seen;
          }
          black.context.putImageData(black.image, 0, 0);
          return black.canvas.toDataURL('image/webp', 0.92);
        });
      }, looks);
      for (const [i, url] of pictures.entries()) await Bun.write(`${OUT}animals/${species}-${i}.webp`, bytesOf(url));
      console.log(species, pictures.length);
    }
  },
};

for (const name of wanted) {
  await SCENES[name]?.();
  for (const context of browser.contexts()) await context.close();
  close();
  await Bun.sleep(300);
}
await browser.close();
process.exit(0);
