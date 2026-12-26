/**
 * Finds out what takes how long on a device, such as a phone: `#bench` opens it while developing and in builds for a phone.
 * It plays on a night with a lot going on, with the player's own graphics settings, and leaves out one thing after the
 * other. `#bench-crowd` does the same in a camp full of players.
 */
import * as THREE from 'three';

import { randomLook, type Player, type Pose } from '@campfire/shared';

import type { Game } from './game/game';
import { land } from './game/here';
import type { Settings } from './settings';
import { setName, useStore } from './store';

const PLAYERS = 97;
/** How many of them join with each frame, for it not to stand still meanwhile. */
const JOINING = 4;
/** The night it plays on. */
const NIGHT = {
  time: 'night',
  weather: 'clear',
  season: 'christmas',
  aurora: 'on',
} as const satisfies Partial<Settings>;
/** How many frames are drawn at once, how often, and how many before that, for everything to be as it stays. */
const FRAMES = { each: 6, rounds: 5, before: 3 };
/** How long it plays normally at the start and at the end, and with something left out, in seconds. Before each, it settles. */
const PLAYS = { long: 6, short: 3, settles: 0.7 };
/** How far the camera turns in a second, in radians, for all of the camp to be seen. */
const TURNS = 0.5;

interface GivesWay {
  look(...at: never[]): void;
  setAll(kind: 'clear' | 'whole'): void;
}

/** The parts of the game that are left out. They are private, as nothing else needs them from outside. */
interface Inside {
  frame(): void;
  lastFrame: number;
  settings: Settings;
  scene: THREE.Scene;
  renderer: THREE.WebGLRenderer;
  others: Map<string, { cat: { root: THREE.Object3D; showWhole(on: boolean): void } }>;
  orbit: { yaw: number };
  world: {
    island: {
      plants: { root: THREE.Object3D };
      trees: readonly { root: THREE.Object3D }[];
      sea: { mesh: THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial> };
      puddles: { mesh: THREE.Object3D };
      givingWay: GivesWay;
      fireLight: { light: THREE.Light };
    };
    decorations: {
      root: THREE.Object3D;
      parties: Map<string, { root: THREE.Object3D; lights: { root: THREE.Object3D } | null; givingWay: GivesWay }>;
    };
    particles: { root: THREE.Object3D };
  };
  sky: {
    dome: THREE.Object3D;
    clouds: { root: THREE.Object3D };
    lights: { root: THREE.Object3D; update(...how: never[]): void };
    shadow: { keeps: boolean };
  };
  labels: { element: HTMLElement; update: (camera: THREE.Camera) => void };
  lampLights: { root: THREE.Object3D };
}

const waits = (ms: number) => new Promise((done) => setTimeout(done, ms));
const nextFrame = () => new Promise<number>((done) => requestAnimationFrame(done));
const mean = (numbers: readonly number[]) => numbers.reduce((sum, one) => sum + one, 0) / Math.max(1, numbers.length);
const middle = (numbers: readonly number[]) => numbers.toSorted((a, b) => a - b)[numbers.length >> 1] ?? 0;

/** Everyone around the fire, every third of them walking in circles. */
async function fill(game: Game) {
  const spotOf = (i: number, turned: number): Pose => {
    const [turn, away] = [i * 2.4 + turned, 3 + Math.sqrt(i)];
    const [x, z] = [Math.cos(turn) * away, Math.sin(turn) * away];
    const speed = turned ? 1.4 : 0;
    return { x, y: land.floorHeight(x, z), z, yaw: Math.atan2(-Math.sin(turn), Math.cos(turn)), speed, grounded: true };
  };
  const { players, you } = useStore.getState();
  const like = (you && players[you]) || null;
  for (let i = 0; i < PLAYERS; i++) {
    if (i % JOINING === 0) await nextFrame();
    const player = { id: `bench-${i}`, name: `Player ${i}`, look: randomLook(), number: 1000 + i, pose: spotOf(i, 0) };
    const emote = i % 3 === 1 ? 'sit' : null;
    game.handle({ type: 'joined', player: { ...like, ...player, emote } as unknown as Player }, performance.now());
  }
  return (now: number, time: number) => {
    const moves = Array.from({ length: Math.floor(PLAYERS / 3) }, (_, i) => [1000 + i * 3, spotOf(i * 3, now / 9000)]);
    game.handle({ type: 'moves', time, moves } as never, now);
  };
}

/** What to leave out, and how to get it back. */
function parts(inside: Inside): [name: string, without: () => () => void][] {
  const { world, sky, others, scene, labels, renderer } = inside;
  const { island } = world;
  const parties = [...world.decorations.parties.values()].filter(({ root }) => root.visible);
  const gone = (...roots: THREE.Object3D[]) => {
    const from = roots.map((root) => root.parent);
    for (const root of roots) root.removeFromParent();
    return () => roots.forEach((root, i) => from[i]?.add(root));
  };
  const set = (change: Partial<Settings>) => {
    const before = inside.settings;
    (inside as unknown as Game).setSettings({ ...before, ...change });
    return () => (inside as unknown as Game).setSettings(before);
  };
  const crowd: ReturnType<typeof parts> = [
    ['Other players', () => gone(...[...others.values()].map(({ cat }) => cat.root))],
    [
      'Names above heads',
      () => {
        const { update } = labels;
        labels.update = () => undefined;
        labels.element.style.display = 'none';
        return () => {
          labels.update = update;
          labels.element.style.display = '';
        };
      },
    ],
    // The other way around: what it would cost if they were still drawn the old way
    [
      'Players in parts again',
      () => {
        const cats = [...others.values()].map(({ cat }) => cat);
        const shows = cats.map(({ showWhole }) => showWhole);
        for (const cat of cats) {
          cat.showWhole(false);
          cat.showWhole = () => undefined;
        }
        return () =>
          cats.forEach((cat, i) => {
            cat.showWhole = shows[i] ?? cat.showWhole;
            cat.showWhole(true);
          });
      },
    ],
  ];
  return [
    ...(others.size ? crowd : []),
    ['Shadows', () => set({ shadows: 'off' })],
    ['Moving shadows', () => set({ shadows: 'static' })],
    ['Lines around things', () => set({ outlines: false })],
    [
      'Half of the pixels',
      () => {
        const ratio = renderer.getPixelRatio();
        renderer.setPixelRatio(ratio * Math.SQRT1_2);
        return () => renderer.setPixelRatio(ratio);
      },
    ],
    ['Plants', () => gone(island.plants.root)],
    ['Trees and rocks', () => gone(...island.trees.map(({ root }) => root))],
    ['Decorations', () => gone(world.decorations.root)],
    ['Fairy lights', () => gone(...parties.flatMap(({ lights }) => (lights ? [lights.root] : [])))],
    ['Particles', () => gone(world.particles.root)],
    ['Sea', () => gone(island.sea.mesh)],
    ['Puddles', () => gone(island.puddles.mesh)],
    ['Sky', () => gone(sky.dome)],
    ['Clouds', () => gone(sky.clouds.root)],
    [
      'Aurora, also in the water',
      () => {
        const { lights } = sky;
        const { update } = lights;
        const strength = island.sea.mesh.material.uniforms.auroraStrength;
        const before = strength?.value as number;
        lights.update = () => undefined;
        lights.root.visible = false;
        if (strength) strength.value = 0;
        return () => {
          lights.update = update;
          lights.root.visible = true;
          if (strength) strength.value = before;
        };
      },
    ],
    ['Lights of fire and lamps', () => gone(island.fireLight.light, inside.lampLights.root)],
    // The other way around again
    [
      'All shadows drawn anew',
      () => {
        const { shadow } = sky;
        const { keeps } = shadow;
        shadow.keeps = false;
        return () => {
          shadow.keeps = keeps;
        };
      },
    ],
    [
      'See-through things everywhere',
      () => {
        const all = [island.givingWay, ...parties.map(({ givingWay }) => givingWay)];
        const looks = all.map(({ look }) => look);
        for (const one of all) {
          one.setAll('clear');
          one.look = () => undefined;
        }
        return () => all.forEach((one, i) => Object.assign(one, { look: looks[i] }));
      },
    ],
    [
      'Everything',
      () => {
        const children = [...scene.children];
        return gone(...children.filter((child) => !(child as THREE.Light).isLight));
      },
    ],
  ];
}

/** Draws some frames, and says how long that kept this page busy, and how long it was until they were done. In ms, for each. */
function measure(inside: Inside, count: number) {
  const gl = inside.renderer.getContext();
  const pixel = new Uint8Array(4);
  const start = performance.now();
  for (let i = 0; i < count; i++) {
    // As if a sixtieth of a second had gone by
    inside.lastFrame = performance.now() - 1000 / 60;
    inside.frame();
  }
  const busy = performance.now() - start;
  // It has to wait for the picture to be done
  gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
  return { busy: busy / count, all: (performance.now() - start) / count };
}

/** Plays normally for a while, and says how that went. */
async function play(inside: Inside, seconds: number, move: (since: number) => void) {
  const { frames } = inside as unknown as Game;
  const { info } = inside.renderer;
  const start = await nextFrame();
  let before = start;
  const [gaps, triangles, calls]: number[][] = [[], [], []];
  for (const end = start + (PLAYS.settles + seconds) * 1000; before < end;) {
    move(before - start);
    const now = await nextFrame();
    if (now - start > PLAYS.settles * 1000) {
      gaps?.push(now - before);
      triangles?.push(info.render.triangles);
      calls?.push(info.render.calls);
    }
    before = now;
  }
  const { work, drawing } = frames.read(performance.now());
  return { gaps: gaps ?? [], triangles: mean(triangles ?? []), calls: mean(calls ?? []), work, drawing };
}

const fpsOf = (gaps: readonly number[]) => Math.round(1000 / mean(gaps));
function describe({ gaps, work, drawing }: Awaited<ReturnType<typeof play>>) {
  const slowest = gaps.toSorted((a, b) => b - a).slice(0, Math.max(1, Math.round(gaps.length / 100)));
  // How many pictures of the screen each frame stayed for, which tells an even 45 from a mix of 60 and 30
  const stays = new Map<number, number>();
  for (const gap of gaps) {
    const long = Math.round(gap / (1000 / 60));
    stays.set(long, (stays.get(long) ?? 0) + 1);
  }
  const shares = [...stays]
    .toSorted(([a], [b]) => a - b)
    .map(([long, count]) => [`${long}/60 s`, Math.round((count / gaps.length) * 100)] as const)
    .filter(([, share]) => share > 0)
    .map(([long, share]) => `${share}% ${long}`);
  return [
    `${fpsOf(gaps)} FPS, 1% low ${fpsOf(slowest)}, game ${work.toFixed(1)} ms, drawing ${drawing.toFixed(1)} ms`,
    `  each for ${shares.join(', ')}`,
  ];
}

/** Where it is right now, which stays if the browser starts the page again, as phones do with one that takes too much memory. */
const STEP = 'campfire:bench';

/** Covers the game to say something. While it plays, only a line of it can be seen, below the buttons. */
function makeSheet() {
  const sheet = document.createElement('pre');
  document.body.append(sheet);
  return (text: string, playing = false) => {
    sheet.textContent = text;
    sheet.style.cssText = `position:fixed;inset:${playing ? '80px 12px auto' : '0'};z-index:100;margin:0;padding:12px;padding-top:max(12px,env(safe-area-inset-top));overflow:auto;background:#fffaf0;color:#3a2a20;font:13px/1.45 ui-monospace,monospace;white-space:pre-wrap;user-select:text`;
  };
}

/** What's left out while it plays, as well. */
const TRIED = new Set([
  'Shadows',
  'Half of the pixels',
  'Decorations',
  'Aurora, also in the water',
  'Lights of fire and lamps',
  'Everything',
]);

export async function bench(crowded: boolean) {
  const stopped = sessionStorage.getItem(STEP);
  sessionStorage.removeItem(STEP);
  if (stopped) {
    makeSheet()(`The browser started this page again at: ${stopped}\n\nLoad the page once more to try again.`);
    return;
  }
  while (!useStore.getState().session) await waits(100);
  const { session } = useStore.getState();
  await session?.ready;
  // Not saved, so that it's gone with the page
  const settings: Settings = { ...useStore.getState().settings, ...NIGHT, autoQuality: false, performance: 'off' };
  useStore.setState({ settings });
  setName('Bench');
  session?.join(null);
  while (useStore.getState().phase !== 'playing') await waits(100);
  await waits(1500);

  const game = (window as unknown as { game: Game }).game;
  const inside = game as unknown as Inside;
  const { clock } = game as unknown as { clock: { time(now: number): number } };
  const sheet = makeSheet();
  const say = (text: string, playing?: boolean) => {
    sheet(text, playing);
    sessionStorage.setItem(STEP, `${text}, with ${Math.round(game.drawn.memory / 1024 ** 2)} MB on the graphics card`);
  };
  say('Playing. This takes about a minute and a half.', true);
  const walk = crowded ? await fill(game) : () => undefined;
  const { yaw } = inside.orbit;
  const move = (since: number) => {
    const now = performance.now();
    walk(now, clock.time(now));
    inside.orbit.yaw = yaw + (since / 1000) * TURNS;
  };
  // The aurora takes a while to be there
  await play(inside, PLAYS.long, move);
  const first = await play(inside, PLAYS.long, move);

  const all = parts(inside);
  const tried: { name: string; fps: number }[] = [];
  for (const [name, without] of all.filter(([name]) => TRIED.has(name))) {
    say(`Playing without: ${name}`, true);
    const back = without();
    // New shaders have to be made for some of them, which isn't what this is about
    measure(inside, FRAMES.before);
    tried.push({ name, fps: fpsOf((await play(inside, PLAYS.short, move)).gaps) });
    back();
  }

  const { renderer } = inside;
  renderer.setAnimationLoop(null);
  const { width, height } = renderer.domElement;
  const rows: { name: string; busy: number; all: number }[] = [];
  const usual: { busy: number; all: number }[] = [];
  for (const [i, [name, without]] of all.entries()) {
    say(`${i + 1} of ${all.length}: ${name}`);
    const saved: { busy: number; all: number }[] = [];
    // Taking turns, as phones get slower while they get hot
    for (let round = 0; round < FRAMES.rounds; round++) {
      // Another way to look at it each time
      move((round / FRAMES.rounds) * ((Math.PI * 2) / TURNS) * 1000);
      measure(inside, FRAMES.before);
      const before = measure(inside, FRAMES.each);
      // Whoever holds the phone may want to do something as well
      await nextFrame();
      const back = without();
      // New shaders have to be made for some of them
      measure(inside, FRAMES.before);
      const after = measure(inside, FRAMES.each);
      back();
      usual.push(before);
      saved.push({ busy: before.busy - after.busy, all: before.all - after.all });
      await nextFrame();
    }
    rows.push({ name, busy: middle(saved.map(({ busy }) => busy)), all: middle(saved.map(({ all }) => all)) });
  }
  renderer.setAnimationLoop(() => inside.frame());
  say('Playing once more, now that it is warm.', true);
  const last = await play(inside, PLAYS.long, move);

  const [busy, whole] = [middle(usual.map((one) => one.busy)), middle(usual.map((one) => one.all))];
  const inMs = (ms: number) => ms.toFixed(1).padStart(6);
  const { resolution, shadows, shadowDistance, plants, particles, frames } = settings;
  sheet(
    [
      `Pawfire bench${crowded ? ` with ${PLAYERS} others` : ''}. A screenshot of this is all it takes.`,
      '',
      ...['At first: ', 'At the end: '].flatMap((when, i) => {
        const [how, stays] = describe(i ? last : first);
        return [`${when}${how}`, stays ?? ''];
      }),
      `${width}x${height}, ${Math.round(first.triangles / 1000)}k triangles, ${Math.round(first.calls)} draw calls, ${Math.round(game.drawn.memory / 1024 ** 2)} MB`,
      `Resolution ${resolution}, shadows ${shadows} ${shadowDistance}, plants ${plants}, particles ${particles}, limit ${frames}`,
      '',
      'FPS without:',
      ...tried.map(({ name, fps }) => `${String(fps).padStart(6)}  ${name}`),
      '',
      `One frame: ${whole.toFixed(1)} ms, of which ${busy.toFixed(1)} ms in the browser`,
      'What it saves without, in ms:',
      ' whole browser',
      ...rows.toSorted((a, b) => b.all - a.all).map((row) => `${inMs(row.all)} ${inMs(row.busy)}  ${row.name}`),
      '',
      navigator.userAgent,
      ...(isSecureContext ? [] : ['', 'Not opened with https, so Safari runs all of it many times slower.']),
    ].join('\n'),
  );
  sessionStorage.removeItem(STEP);
}
