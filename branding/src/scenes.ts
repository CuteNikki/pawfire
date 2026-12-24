// Takes pictures of the game for the website: bun scenes.ts <port> <scene...>, while `bun run dev` runs.
// Every scene gets a camp of its own on that port, so nobody's game is disturbed.
import { chromium, type Page } from 'playwright';

import { PRESETS } from '../../apps/web/src/game/presets';
import {
  CAMPFIRE,
  CHRISTMAS_TREE,
  DOCK,
  floorHeight,
  SPECIES,
  type ClientEvent,
  type Look,
  type Pose,
  type ServerEvent,
  type Species,
} from '../../packages/shared/src';

const WEB = 'http://localhost:5173';
const OUT = new URL('../website/pictures/', import.meta.url).pathname;
const { cos, PI, sin } = Math;

const [port = '3380', ...wanted] = process.argv.slice(2);
const server = Bun.spawn(['bun', new URL('../../apps/server/src/index.ts', import.meta.url).pathname], {
  env: { ...process.env, PORT: port },
  stdout: 'ignore',
});
process.on('exit', () => server.kill());
await Bun.sleep(700);
const browser = await chromium.launch({
  channel: 'chrome',
  args: ['--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan', '--ignore-gpu-blocklist'],
});

const preset = (species: Species, name: string) => {
  const found = PRESETS[species].find((one) => one.name === name);
  if (!found) throw new Error(`No ${species} called ${name}`);
  return found.look as Look;
};
const pose = (x: number, z: number, yaw: number, y = floorHeight(x, z)): Pose => ({
  x,
  y,
  z,
  yaw,
  speed: 0,
  grounded: true,
});
const facing = (x: number, z: number, to: { x: number; z: number }) => Math.atan2(to.x - x, to.z - z);

/** Someone at the camp, played by this script. */
function guest(name: string, look: Look, at: Pose) {
  const socket = new WebSocket(`ws://localhost:${port}/ws`);
  const send = (event: ClientEvent) => socket.send(JSON.stringify(event));
  const { promise, resolve } = Promise.withResolvers<string>();
  socket.onopen = () => send({ type: 'join', name, look, at });
  socket.onmessage = ({ data }) => {
    const event = JSON.parse(String(data)) as ServerEvent;
    if (event.type === 'welcome') resolve(event.you);
  };
  return { send, id: promise, leave: () => socket.close() };
}

/** Only the script's own server, whichever the page asks for. */
async function visit(options: Parameters<typeof browser.newContext>[0], at: Pose) {
  const page = await (await browser.newContext(options)).newPage();
  page.on('pageerror', (error) => console.log('page error', error.message));
  await page.addInitScript(
    ([port, at]) => {
      localStorage.setItem('campfire:seen-controls', 'yes');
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
    [port, at] as const,
  );
  await page.goto(WEB);
  await page.waitForFunction('window.game');
  return page;
}
async function photographer(at: Pose, width = 1200, height = 675) {
  const page = await visit({ viewport: { width, height } }, at);
  await page.fill('input[placeholder="Your name"]', 'Camera');
  await page.click('text=Join the camp');
  await page.waitForFunction('game.playing');
  return page;
}
async function say(page: Page, ...commands: string[]) {
  for (const command of commands) {
    await page.keyboard.press('Enter');
    await page.keyboard.type(command);
    await page.keyboard.press('Enter');
    await page.waitForTimeout(500);
  }
}

type View = {
  from: [number, number, number];
  to: [number, number, number];
  fov?: number;
  aside?: [number, number];
  open?: boolean;
};
/** One picture without names, buttons or whoever holds the camera. */
async function shoot(page: Page, name: string, { from, to, fov = 38, aside = [0, 0], open = true }: View) {
  const url = await page.evaluate(
    async ({ from, to, fov, aside, open }) => {
      // oxlint-disable-next-line typescript/no-explicit-any
      const game = (window as any).game;
      const camera = game.orbit.camera;
      game.renderer.setAnimationLoop(null);
      game.renderer.setPixelRatio(2);
      game.resize();
      game.me.cat.root.visible = false;
      if (open) for (const { cat } of game.others.values()) cat.paint.setFace('open', 'smile');
      const size = game.renderer.getSize(new camera.position.constructor());
      camera.fov = fov;
      camera.setViewOffset(size.x, size.y, size.x * aside[0], size.y * aside[1], size.x, size.y);
      camera.updateProjectionMatrix();
      camera.position.set(...from);
      camera.lookAt(...to);
      camera.updateMatrixWorld();
      game.renderer.render(game.scene, camera);
      const picture = game.renderer.domElement.toDataURL('image/webp', 0.86);
      game.me.cat.root.visible = true;
      game.renderer.setPixelRatio(1);
      game.resize();
      camera.clearViewOffset();
      game.renderer.setAnimationLoop(() => game.frame());
      return picture as string;
    },
    { from, to, fov, aside, open },
  );
  await Bun.write(`${OUT}${name}.webp`, Buffer.from(url.split(',')[1] ?? '', 'base64'));
  console.log(name);
}
const FPS = 30;
/** How long the end of a film takes to fade into its beginning, in seconds. */
const SEAM = 1;
/**
 * Some seconds of the game going on, as a film without sound that repeats without a jump. The game's clock waits for every
 * picture, so it's smooth however long they take.
 */
async function film(page: Page, name: string, seconds: number, view: View & { width: number; crf?: number }) {
  const folder = `${process.env['TMPDIR'] ?? '/tmp'}/pawfire-film-${port}-${name}`;
  await page.exposeFunction('keep', (i: number, url: string) =>
    Bun.write(`${folder}/${i}.jpg`, Buffer.from(url.split(',')[1] ?? '', 'base64')),
  );
  const { from, to, fov = 38, width, crf = 26 } = view;
  await page.evaluate(
    async ({ from, to, fov, count, step }) => {
      // oxlint-disable-next-line typescript/no-explicit-any
      const { game, keep } = window as any;
      const { camera } = game.orbit;
      game.renderer.setAnimationLoop(null);
      game.renderer.setPixelRatio(2);
      game.resize();
      const real = performance.now.bind(performance);
      let now = real();
      performance.now = () => now;
      for (let i = 0; i < count; i++) {
        now += step;
        game.frame();
        game.me.cat.root.visible = false;
        camera.fov = fov;
        camera.updateProjectionMatrix();
        camera.position.set(...from);
        camera.lookAt(...to);
        camera.updateMatrixWorld();
        game.renderer.render(game.scene, camera);
        await keep(i, game.renderer.domElement.toDataURL('image/jpeg', 0.95));
      }
      performance.now = real;
      game.renderer.setPixelRatio(1);
      game.resize();
      game.renderer.setAnimationLoop(() => game.frame());
    },
    { from, to, fov, count: Math.round((seconds + SEAM) * FPS), step: 1000 / FPS },
  );
  const seamless = [
    `scale=${width}:-2:flags=lanczos,split[a][b]`,
    `[a]trim=start=${SEAM},setpts=PTS-STARTPTS[rest]`,
    `[b]trim=end=${SEAM},setpts=PTS-STARTPTS[first]`,
    `[rest][first]xfade=duration=${SEAM}:offset=${seconds - SEAM},format=yuv420p[film]`,
  ];
  const input = ['-framerate', String(FPS), '-i', `${folder}/%d.jpg`, '-filter_complex', seamless.join(';')];
  const picture = ['-c:v', 'libx264', '-crf', String(crf), '-preset', 'slow', '-movflags', '+faststart', '-an'];
  const run = (...args: string[]) => {
    const { stderr } = Bun.spawnSync(['ffmpeg', '-y', '-loglevel', 'error', ...args]);
    if (stderr.length) console.log(stderr.toString());
  };
  run(...input, '-map', '[film]', ...picture, `${OUT}${name}.mp4`);
  // What's there before it plays is where it begins
  run('-i', `${folder}/${SEAM * FPS}.jpg`, '-quality', '84', `${OUT}${name}.webp`);
  console.log(name, 'film');
}
const ground = (x: number, z: number) => floorHeight(x, z);

/** Films everyone at the fire in the evening. Heights are above the ground there. */
async function opening(name: string, size: { width: number; height: number }, view: View & { width: number }) {
  const seats = [-1.42, -0.86, -0.34, 0.34, 0.86, 1.42];
  const guests = FRIENDS.map((look, i) => {
    const turn = PI + (seats[i] ?? 0);
    const [x, z] = [CAMPFIRE.x + sin(turn) * 2.05, CAMPFIRE.z + cos(turn) * 2.05];
    return guest(`Friend ${i}`, look, pose(x, z, turn + PI - (seats[i] ?? 0) * 0.42));
  });
  const page = await photographer(pose(9, 12, 0), size.width, size.height);
  await Promise.all(guests.map(({ id }) => id));
  await say(page, '/season summer', '/weather clear', '/time 18:50');
  for (const { send } of guests) send({ type: 'emote', emote: 'sit' });
  await page.waitForTimeout(6500);
  const floor = ground(2, 0);
  const [from, to] = [view.from, view.to].map(([x, y, z]) => [x, y + floor, z] as [number, number, number]);
  if (from && to) await film(page, name, 8, { ...view, from, to });
}
const FRIENDS = [
  preset('dog', 'Golden'),
  preset('otter', 'River otter'),
  preset('raccoon', 'Raccoon'),
  preset('bunny', 'Cottontail'),
  preset('redPanda', 'Red panda'),
  preset('cat', 'Rose'),
];

const SCENES: Record<string, () => Promise<void>> = {
  /** The website's first screen: friends at the fire, with room in the sky for the headline. */
  async hero() {
    await opening(
      'hero',
      { width: 1280, height: 800 },
      { from: [0, 0.75, 6.7], to: [0, 2.38, 0], fov: 46, width: 1920 },
    );
  },
  async 'hero-tall'() {
    await opening(
      'hero-tall',
      { width: 480, height: 960 },
      { from: [0, 0.95, 9], to: [0, 3.5, 0], fov: 60, width: 900 },
    );
  },
  /** The same place four times: put on top of each other, only the time changes. */
  async camp() {
    const seats = [-1.42, -0.86, -0.34, 0.34, 0.86, 1.42];
    const guests = FRIENDS.map((look, i) => {
      const turn = PI + (seats[i] ?? 0);
      const [x, z] = [CAMPFIRE.x + sin(turn) * 2.05, CAMPFIRE.z + cos(turn) * 2.05];
      return guest(`Friend ${i}`, look, pose(x, z, turn + PI - (seats[i] ?? 0) * 0.42));
    });
    const page = await photographer(pose(9, 12, 0), 1280, 720);
    await Promise.all(guests.map(({ id }) => id));
    const floor = ground(2, 0);
    const view: View = { from: [0, floor + 1.5, 6.2], to: [0, floor + 1.72, 0], aside: [-0.17, 0] };
    const times = {
      spring: ['/season spring', '/weather clear', '/time 9:30'],
      fall: ['/season fall', '/weather clear', '/time 18:40'],
      winter: ['/season christmas', '/weather snow', '/time 17:40'],
      // Last, as the northern lights stay around for the rest of that day
      summer: ['/season summer', '/weather aurora'],
    };
    for (const [name, commands] of Object.entries(times)) {
      await say(page, ...commands);
      for (const { send } of guests) send({ type: 'emote', emote: 'sit' });
      await page.waitForTimeout(6500);
      await shoot(page, `camp-${name}`, view);
    }
  },
  async fishing() {
    const z = DOCK.maxZ - 0.35;
    const looks = [preset('axolotl', 'Snorkeler'), preset('cat', 'Fisher'), preset('mouse', 'Cheese')];
    const guests = looks.map((look, i) => guest(`Fisher ${i}`, look, pose(-1.05 + i * 1.05, z, (i - 1) * 0.12)));
    const page = await photographer(pose(0, 44, 0));
    await say(page, '/season summer', '/weather clear', '/time 19:10');
    await Promise.all(guests.map(({ id }) => id));
    guests[0]?.send({ type: 'cast', at: { x: -2.4, z: z + 4 } });
    guests[1]?.send({ type: 'cast', at: { x: 0.4, z: z + 4.4 } });
    guests[2]?.send({ type: 'emote', emote: 'sit' });
    await page.waitForTimeout(3200);
    await shoot(page, 'fishing', { from: [2.7, DOCK.top + 0.8, z + 4.6], to: [-0.35, DOCK.top + 0.66, z], fov: 36 });
  },
  async dancing() {
    const looks = [
      preset('fox', 'Red fox'),
      preset('sheep', 'Cloud'),
      preset('monkey', 'Hula'),
      preset('bear', 'Panda'),
      preset('deer', 'Fawn'),
    ];
    const guests = looks.map((look, i) =>
      guest(`Dancer ${i}`, look, pose(-1.9 + i * 0.95, 5.6 - Math.abs(i - 2) * 0.3, 0)),
    );
    const page = await photographer(pose(9, 14, 0));
    await say(page, '/season spring', '/weather clear', '/time 10:30');
    await Promise.all(guests.map(({ id }) => id));
    for (const { send } of guests) send({ type: 'emote', emote: 'dance', seed: 22 });
    const floor = ground(0, 5.6);
    await page.waitForTimeout(2300);
    await film(page, 'dancing', 5, { from: [0.5, floor + 0.95, 9.4], to: [0, floor + 0.72, 5], fov: 40, width: 1440 });
  },
  async hug() {
    const [x, z] = [3.4, 4.4];
    const one = guest('One', preset('bunny', 'Lilac'), pose(x - 0.19, z, PI / 2));
    const two = guest('Two', preset('bear', 'Teddy'), pose(x + 0.19, z, -PI / 2));
    const page = await photographer(pose(12, 14, 0));
    await say(page, '/season fall', '/weather clear', '/time 17:50');
    const id = await one.id;
    one.send({ type: 'emote', emote: 'openArms' });
    await page.waitForTimeout(900);
    two.send({ type: 'touch', touch: 'hug', to: id });
    await page.waitForTimeout(1900);
    const floor = ground(x, z);
    await shoot(page, 'hug', { from: [x + 0.5, floor + 0.85, z + 3], to: [x, floor + 0.62, z], fov: 34, open: false });
  },
  async christmas() {
    const { x, z } = CHRISTMAS_TREE;
    const spots = [
      [-1.35, 1.75],
      [-0.45, 2.15],
      [1.25, 1.8],
    ] as const;
    const looks = [preset('deer', "Santa's helper"), preset('redPanda', 'Cookie'), preset('sheep', 'Snowed in')];
    const camera = { x: x + 0.2, z: z + 5.4 };
    const guests = looks.map((look, i) => {
      const [dx, dz] = spots[i] ?? [0, 0];
      return guest(`Carol ${i}`, look, pose(x + dx, z + dz, facing(x + dx, z + dz, camera)));
    });
    const page = await photographer(pose(9, 12, 0), 900, 900);
    await say(page, '/season christmas', '/weather snow', '/time 21:00');
    await Promise.all(guests.map(({ id }) => id));
    await page.waitForTimeout(3500);
    guests[1]?.send({ type: 'emote', emote: 'cheer' });
    guests[0]?.send({ type: 'light', on: true });
    await page.waitForTimeout(900);
    const floor = ground(x, z + 2);
    await shoot(page, 'christmas', { from: [camera.x, floor + 1.3, camera.z], to: [x, floor + 1.55, z], fov: 52 });
  },
  /** Two on the dock, looking at the northern lights. */
  async dock() {
    const z = DOCK.maxZ - 0.3;
    const guests = [
      guest('One', preset('fox', 'Red fox'), pose(-0.42, z, 0.12)),
      guest('Two', preset('cat', 'Rose'), pose(0.42, z, -0.12)),
    ];
    const page = await photographer(pose(0, 44, 0), 1280, 640);
    await say(page, '/season summer', '/weather aurora');
    await Promise.all(guests.map(({ id }) => id));
    for (const { send } of guests) send({ type: 'emote', emote: 'sit' });
    guests[1]?.send({ type: 'light', on: true });
    await page.waitForTimeout(5500);
    await shoot(page, 'dock', {
      from: [0, DOCK.top + 1.05, z - 4.6],
      to: [0, DOCK.top + 1.5, z],
      fov: 44,
      open: false,
    });
  },
  /** What a phone shows, with its buttons. */
  async phone() {
    const guests = [
      guest('Mochi', preset('cat', 'Calico'), pose(-0.7, 2.6, 0.3)),
      guest('Biscuit', preset('raccoon', 'Camper'), pose(0.9, 2.3, -0.3)),
    ];
    await Promise.all(guests.map(({ id }) => id));
    guests[0]?.send({ type: 'season', change: 'summer' });
    guests[0]?.send({ type: 'weather', change: 'clear' });
    guests[0]?.send({ type: 'time', hour: 18.6 });
    await Bun.sleep(300);
    const page = await visit(
      { viewport: { width: 740, height: 360 }, hasTouch: true, isMobile: true, deviceScaleFactor: 2 },
      pose(0.1, 4.4, PI),
    );
    // oxlint-disable-next-line typescript/no-explicit-any
    await page.evaluate((look) => (window as any).game.setLook(look), preset('fox', 'Little Red'));
    await page.fill('input[placeholder="Your name"]', 'You');
    await page.tap('text=Join the camp');
    await page.waitForFunction('game.playing');
    await page.waitForTimeout(4500);
    guests[1]?.send({ type: 'emote', emote: 'wave' });
    guests[0]?.send({ type: 'chat', text: 'marshmallows are ready!' });
    await page.waitForTimeout(700);
    await page.screenshot({ path: `${OUT}phone.png` });
    // Then: ffmpeg -i phone.png phone.webp
    console.log('phone');
  },
  /** Every animal in some of its outfits, cut out. */
  async animals() {
    const page = await photographer(pose(0, 9, 0), 360, 420);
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
        renderer.setPixelRatio(2);
        game.resize();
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
          return black.canvas.toDataURL('image/webp', 0.86);
        });
      }, looks);
      for (const [i, url] of pictures.entries())
        await Bun.write(`${OUT}animals/${species}-${i}.webp`, Buffer.from(url.split(',')[1] ?? '', 'base64'));
      console.log(species, pictures.length);
    }
  },
};

for (const name of wanted) await SCENES[name]?.();
await browser.close();
server.kill();
process.exit(0);
