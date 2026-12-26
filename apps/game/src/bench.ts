/**
 * Finds out what takes how long on a device, such as a phone: `#bench` opens it while developing. It draws a camp full of
 * players again and again as fast as it can, with one thing after the other left out.
 */
import * as THREE from 'three';

import { randomLook, type Player, type Pose } from '@campfire/shared';

import type { Game } from './game/game';
import { land } from './game/here';
import { DEFAULT_SETTINGS, QUALITIES, type Settings } from './settings';
import { setName, useStore } from './store';

const PLAYERS = 97;
/** How many frames are drawn at once, how often, and how many before that, for everything to be as it stays. */
const FRAMES = { each: 6, rounds: 5, before: 3 };
/** How long it plays normally at the start and at the end, in seconds. */
const PLAYS = 6;

/** The parts of the game that are left out. They are private, as nothing else needs them from outside. */
interface Inside {
  frame(): void;
  lastFrame: number;
  settings: Settings;
  scene: THREE.Scene;
  renderer: THREE.WebGLRenderer;
  others: Map<string, { cat: { root: THREE.Object3D } }>;
  world: {
    island: {
      plants: { root: THREE.Object3D };
      trees: readonly { root: THREE.Object3D }[];
      sea: { mesh: THREE.Object3D };
      givingWay: { look: (...at: never[]) => void; setAll(kind: 'clear' | 'whole'): void };
      fireLight: { light: THREE.Light };
    };
    decorations: { root: THREE.Object3D };
  };
  sky: { root: THREE.Object3D; dome: THREE.Object3D };
  labels: { element: HTMLElement; update: (camera: THREE.Camera) => void };
  lampLights: { root: THREE.Object3D };
}

const waits = (ms: number) => new Promise((done) => setTimeout(done, ms));
const nextFrame = () => new Promise<number>((done) => requestAnimationFrame(done));
const middle = (numbers: readonly number[]) => numbers.toSorted((a, b) => a - b)[numbers.length >> 1] ?? 0;

/** Everyone around the fire, every third of them walking in circles. */
function fill(game: Game) {
  const spotOf = (i: number, turned: number): Pose => {
    const [turn, away] = [i * 2.4 + turned, 3 + Math.sqrt(i)];
    const [x, z] = [Math.cos(turn) * away, Math.sin(turn) * away];
    const speed = turned ? 1.4 : 0;
    return { x, y: land.floorHeight(x, z), z, yaw: Math.atan2(-Math.sin(turn), Math.cos(turn)), speed, grounded: true };
  };
  const { players, you } = useStore.getState();
  const like = (you && players[you]) || null;
  for (let i = 0; i < PLAYERS; i++) {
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
  return [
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
    ['Sea', () => gone(island.sea.mesh)],
    ['Sky', () => gone(sky.dome)],
    ['Lights of fire and lamps', () => gone(island.fireLight.light, inside.lampLights.root)],
    // The other way around: what it would cost if this was still the old way
    [
      'See-through trees everywhere',
      () => {
        const { givingWay } = island;
        const { look } = givingWay;
        givingWay.setAll('clear');
        givingWay.look = () => undefined;
        return () => {
          givingWay.look = look;
        };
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

/** Plays normally for a while. */
async function play(seconds: number, move: () => void) {
  const gaps: number[] = [];
  let before = await nextFrame();
  for (const end = before + seconds * 1000; before < end;) {
    move();
    const now = await nextFrame();
    gaps.push(now - before);
    before = now;
  }
  const slowest = gaps.toSorted((a, b) => b - a).slice(0, Math.max(1, Math.round(gaps.length / 100)));
  const mean = (numbers: number[]) => numbers.reduce((sum, one) => sum + one, 0) / numbers.length;
  return `${Math.round(1000 / mean(gaps))} FPS, 1% low ${Math.round(1000 / mean(slowest))}`;
}

/** Covers the game to say something. While it plays, only a line of it can be seen, below the buttons. */
function makeSheet() {
  const sheet = document.createElement('pre');
  document.body.append(sheet);
  return (text: string, playing = false) => {
    sheet.textContent = text;
    sheet.style.cssText = `position:fixed;inset:${playing ? '80px 12px auto' : '0'};z-index:100;margin:0;padding:12px;padding-top:max(12px,env(safe-area-inset-top));overflow:auto;background:#fffaf0;color:#3a2a20;font:13px/1.45 ui-monospace,monospace;white-space:pre-wrap;user-select:text`;
  };
}

export async function bench() {
  while (!useStore.getState().session) await waits(100);
  const { session } = useStore.getState();
  await session?.ready;
  // Not saved, so that it's gone with the page
  const settings = {
    ...DEFAULT_SETTINGS,
    ...QUALITIES.medium,
    autoQuality: false,
    time: 'noon',
    weather: 'clear',
  } as const;
  useStore.setState({ settings });
  setName('Bench');
  session?.join(null);
  while (useStore.getState().phase !== 'playing') await waits(100);
  await waits(1500);

  const game = (window as unknown as { game: Game }).game;
  const inside = game as unknown as Inside;
  const move = fill(game);
  const { clock } = game as unknown as { clock: { time(now: number): number } };
  const walk = () => {
    const now = performance.now();
    move(now, clock.time(now));
  };
  const say = makeSheet();
  say('Playing with 97 others. This takes about a minute.', true);
  await play(3, walk);
  const first = await play(PLAYS, walk);

  const { renderer } = inside;
  renderer.setAnimationLoop(null);
  const { width, height } = renderer.domElement;
  const { triangles, calls } = renderer.info.render;
  const rows: { name: string; busy: number; all: number }[] = [];
  const usual: { busy: number; all: number }[] = [];
  const all = parts(inside);
  for (const [i, [name, without]] of all.entries()) {
    say(`${i + 1} of ${all.length}: ${name}`);
    const saved: { busy: number; all: number }[] = [];
    // Taking turns, as phones get slower while they get hot
    for (let round = 0; round < FRAMES.rounds; round++) {
      walk();
      measure(inside, FRAMES.before);
      const before = measure(inside, FRAMES.each);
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
  await play(1, walk);
  const last = await play(PLAYS, walk);

  const [busy, whole] = [middle(usual.map((one) => one.busy)), middle(usual.map((one) => one.all))];
  const inMs = (ms: number) => ms.toFixed(1).padStart(6);
  say(
    [
      'Pawfire bench. A screenshot of this is all it takes.',
      '',
      `At first: ${first}`,
      `At the end: ${last}`,
      `${width}x${height}, ${Math.round(triangles / 1000)}k triangles, ${calls} draw calls`,
      '',
      `One frame: ${whole.toFixed(1)} ms, of which ${busy.toFixed(1)} ms in the browser`,
      '',
      'What a frame saves without it, in ms:',
      ' whole browser',
      ...rows.toSorted((a, b) => b.all - a.all).map((row) => `${inMs(row.all)} ${inMs(row.busy)}  ${row.name}`),
      '',
      navigator.userAgent,
    ].join('\n'),
  );
}
