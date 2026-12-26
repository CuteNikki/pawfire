import { SMOOTH } from '@/quality';
import type { Settings } from '@/settings';

import { middle, type Hitch, type Played } from './frames';

/** What the game runs on. */
export interface Machine {
  browser: string;
  /** What the graphics card is called, as far as the browser tells. */
  card: string;
  /** What the browser draws with, such as "WebGL 2.0 (OpenGL ES 3.0 Chromium)". */
  api: string;
  /** How many threads and how many GB of memory it has, as far as the browser tells. */
  threads: number | null;
  memory: number | null;
  /** The page and the screen, in the pixels that pages are measured in, and how many real ones each of those has. */
  page: [width: number, height: number];
  screen: [width: number, height: number];
  ratio: number;
  touch: boolean;
  /** Whether the page came over https. Safari runs scripts many times slower if not. */
  isSecure: boolean;
  /** The smallest step of the browser's clock, in ms. */
  clock: number;
}

/** What took how long before anyone could play, since the page was opened, in ms. */
export interface Loading {
  /** The page itself was there, and then the game's scripts ran. */
  page: number;
  scripts: number;
  /** How long it took to build the island and everything on it, */
  world: number;
  /** when the first picture was drawn, and when all shapes were made. */
  picture: number;
  shapes: number | null;
  /** How many files there were, and how many MB of them weren't in the browser's cache. */
  files: number;
  loaded: number;
}

/** What a frame costs when nothing has to wait for the screen, in ms. */
export interface Flat {
  /** Until it's drawn, */
  all: number;
  /** and how much of that the browser was busy. */
  busy: number;
}

/** What there was to draw, on average for a frame, and what the graphics card kept for it. */
export interface Drawn {
  triangles: number;
  calls: number;
  shadowTriangles: number;
  shadowCalls: number;
  /** In MB. */
  memory: number;
  shaders: number;
  textures: number;
  shapes: number;
}

/** Something that kept the page busy for long, as browsers call it that tell. */
export interface LongTask {
  /** In ms, and since the scene began. */
  at: number;
  time: number;
  /** Which scripts, and where in them. */
  scripts: string[];
}

/** What went on between frames. */
export interface Between {
  /** How long the page was busy in each second with what others did, and with their voices, in ms. */
  events: number;
  voices: number;
  /** How much of the time there was sound for, which is less than all of it if there's too much to mix, or null without any. */
  sound: number | null;
}

/** How it went right after something changed, where everything is new. */
export type Arriving = Pick<Played, 'slowest' | 'hitches' | 'hitchCount'> & { tasks: LongTask[] };

export interface SceneResult {
  name: string;
  /** Whether it began with the loading screen. */
  loads: boolean;
  /** How it went right after getting there, and then once nothing was new anymore. */
  arriving: Arriving;
  played: Played;
  flat: Flat;
  drawn: Drawn;
  /** What the graphics card took for a frame, in ms, if the browser tells. */
  card: number | null;
  between: Between;
  /** How long the same bit of arithmetic took, in ms, which goes up when a device gets hot. */
  arithmetic: number;
  tasks: LongTask[];
}

export interface Report {
  /** When it was, and which build of the game. */
  at: string;
  build: string;
  machine: Machine;
  /** What the player has chosen. The scenes have a sky of their own. */
  settings: Settings;
  /** How many pixels the game is drawn with. */
  pixels: [width: number, height: number];
  loading: Loading | null;
  /** The browser on its own, with the game standing still. */
  empty: Played | null;
  /** For how long the screen shows each picture, in ms. */
  refresh: number;
  scenes: SceneResult[];
  /** The same scene with each quality. */
  qualities: { name: string; fps: number; low: number; flat: Flat; arriving: Arriving }[];
  /** What each part of the game costs: how much faster a frame is without it, and how far apart the tries were, in ms. */
  costs: { name: string; saves: Flat; apart: number }[];
  /** The answers of the server, in ms, or null if it couldn't be reached. */
  answers: number[] | null;
  /** What went wrong in the game meanwhile, without ending it. */
  errors: string[];
  /** Where it ended, if that was before the end. */
  stopped: { at: string; why: 'player' | 'browser' | 'graphics' | 'error'; error?: string } | null;
}

/** With slower screens, there are never quite as many as they show. */
const OF_SCREEN = 0.85;
/** Fewer than this in the slowest hundredth of them can be felt. */
const UNEVEN = 30;
/** When something changes, the game may take this long for a frame, in ms, until that feels like it stops. */
const STOPS = 100;
/** In how many scenes there have to be how many pauses that aren't the game's for them to be worth a word. */
const FOREIGN = { scenes: 3, each: 3 };
/** Up to how many scenes are named that stutter. */
const NAMED = 3;
/** Browsers don't show more than this, in frames a second, on phones that save power. */
const SAVING = 35;
/** How much slower the same arithmetic is at the end for a device to have slowed down, and how much slower the game. */
const SLOWER = { arithmetic: 1.3, game: 1.25 };
/** Up to how many MB more on the graphics card at the end are fine. */
const GROWN = 150;
/** How much of the time there has to be sound for not to hear that some is missing. */
const HEARD = 0.95;
/** How long the server's answers may take, in ms. */
const FAR = 150;
const SOFTWARE = /swiftshader|llvmpipe|softpipe|basic render|software/i;

export const fpsOf = (time: number) => 1000 / time;

/** The first scene comes once more at the end, by the same name with this after it. */
export const AGAIN = ', once more';

/** Whether a scene doesn't feel smooth, on a screen that shows each picture this long, in ms. */
export const isSlow = ({ played }: Pick<SceneResult, 'played'>, refresh: number) =>
  played.fps < Math.min(SMOOTH, fpsOf(refresh) * OF_SCREEN);

/** Whether it stutters, however fast it is otherwise. */
export const isUneven = ({ played }: Pick<SceneResult, 'played'>) => played.low < UNEVEN;

/** What everyone should know who ran it, in plain words: what's likely wrong, and what helps. */
export function findingsOf(report: Report): string[] {
  const { machine, empty, refresh, scenes, answers, settings, stopped } = report;
  const found: string[] = [];
  if (stopped?.why === 'browser')
    found.push(
      `The browser started the page again during "${stopped.at}". Phones do that when a page needs too much memory.`,
    );
  if (stopped?.why === 'graphics')
    found.push(`The browser lost the graphics card during "${stopped.at}". A new driver may help.`);
  if (stopped?.why === 'error') found.push(`Something went wrong during "${stopped.at}".`);
  if (SOFTWARE.test(machine.card))
    found.push(
      "The browser draws without your graphics card, which is many times slower. Turn on hardware acceleration in the browser's settings.",
    );
  if (!machine.isSecure) found.push('This page was opened without https, where some browsers run games much slower.');
  if (empty && fpsOf(refresh) < SAVING)
    found.push(
      `Your browser only shows ${Math.round(fpsOf(refresh))} frames a second, whatever the game does. Phones do that to save power.`,
    );
  if (empty && empty.hitchCount > 2)
    found.push('It stutters even while the game stands still, so something else keeps your device or browser busy.');

  const slow = scenes.filter((scene) => isSlow(scene, refresh));
  if (slow.length) {
    const [worst] = slow.toSorted((a, b) => a.played.fps - b.played.fps);
    const where = slow.length === scenes.length ? 'everywhere' : `in ${slow.length} of ${scenes.length} scenes`;
    const isAuto = settings.autoQuality;
    found.push(
      `It doesn't run smoothly ${where}, least of all in "${worst?.name}". ${isAuto ? 'Auto would lower the quality there by itself.' : 'A lower quality would help.'}`,
    );
  }
  const uneven = scenes.filter((scene) => !isSlow(scene, refresh) && isUneven(scene));
  if (uneven.length) {
    const names = uneven.slice(0, NAMED).map(({ name }) => `"${name}"`);
    if (uneven.length > NAMED) names.push(`${uneven.length - NAMED} more`);
    found.push(`It's fast enough, but stutters in ${new Intl.ListFormat('en').format(names)}.`);
  }

  const changes = [
    ...scenes.filter(({ loads }) => !loads).map(({ name, arriving }) => ({ name: `"${name}"`, arriving })),
    ...report.qualities.map(({ name, arriving }) => ({ name: `the change to ${name} quality`, arriving })),
  ].filter(({ arriving }) => arriving.slowest >= STOPS);
  const [longest] = changes.toSorted((a, b) => b.arriving.slowest - a.arriving.slowest);
  if (longest) {
    const often = changes.length > 1 ? `${changes.length} times` : 'once';
    found.push(
      `The game stops for a moment when a lot changes at once: ${often}, for up to ${Math.round(longest.arriving.slowest)} ms at the beginning of ${longest.name}.`,
    );
  }
  const paused = scenes.filter(({ played }) => played.foreign >= FOREIGN.each);
  if (paused.length >= FOREIGN.scenes)
    found.push(
      `There are short pauses in ${paused.length} of ${scenes.length} scenes that don't come from the game. The browser or something else on your device was busy, so close other programs and tabs and run it again.`,
    );

  const broken = scenes.filter(({ between: { sound } }) => sound !== null && sound < HEARD);
  if (broken.length) {
    const [worst] = broken.toSorted((a, b) => (a.between.sound ?? 1) - (b.between.sound ?? 1));
    found.push(`There's too much to hear at once for your device in "${worst?.name}", so sounds and voices break up.`);
  }

  const [first] = scenes;
  const last = scenes.find(({ name }) => name === `${first?.name}${AGAIN}`);
  if (first && last) {
    const isSlower =
      last.arithmetic > first.arithmetic * SLOWER.arithmetic && last.flat.all > first.flat.all * SLOWER.game;
    if (isSlower) found.push('Your device got slower along the way, most likely as it got warm.');
    const more = last.drawn.memory - first.drawn.memory;
    if (more > GROWN) found.push(`The game needed ${Math.round(more)} MB more on the graphics card at the end.`);
  }
  if (answers && middle(answers) > FAR)
    found.push(`The server takes ${Math.round(middle(answers))} ms to answer, so others move with a delay.`);
  return found;
}

const inMs = (time: number) => `${time.toFixed(time < 100 ? 1 : 0)} ms`;
const thousands = (count: number) => `${Math.round(count / 1000)}k`;
const percent = (share: number) => `${Math.round(share * 100)}%`;
/** Columns of numbers, each as wide as it has to be, with the names at the end. */
function table(rows: (readonly string[])[]) {
  const widths = (rows[0] ?? []).map((_, column) => Math.max(...rows.map((row) => row[column]?.length ?? 0)));
  return rows.map((row) =>
    row.map((cell, column) => (column === row.length - 1 ? cell : cell.padStart(widths[column] ?? 0))).join('  '),
  );
}

function describeHitch({ at, gap, work, page, shaders, pictures, most }: Hitch) {
  const made = [shaders && `${shaders} new shaders`, pictures && `${pictures} pictures sent`].filter(Boolean);
  const spent = most.map(([part, time]) => `${part} ${inMs(time)}`);
  return `${inMs(gap)} at ${(at / 1000).toFixed(1)} s, game ${inMs(work)}, page ${inMs(page)}${[...spent, ...made].map((one) => `, ${one}`).join('')}`;
}

const describeTask =
  (what: string) =>
  ({ at, time, scripts }: LongTask) =>
    `${what}: ${inMs(time)} at ${(at / 1000).toFixed(1)} s${scripts.map((one) => `, ${one}`).join('')}`;

const describeArriving = ({ hitches, hitchCount, tasks }: Arriving) => [
  ...hitches.map((hitch) => `arriving (${hitchCount}): ${describeHitch(hitch)}`),
  ...tasks.map(describeTask('task while arriving')),
];

function describeScene({ name, arriving, played, flat, drawn, card, tasks, arithmetic, between }: SceneResult) {
  const stays = played.stays
    .filter(([, share]) => share >= 0.005)
    .map(([count, share]) => `${count}: ${percent(share)}`);
  return [
    `## ${name}`,
    `${played.fps.toFixed(0)} FPS, 1% low ${played.low.toFixed(0)}, slowest ${inMs(played.slowest)}, ${played.frames} frames, refreshes per frame ${stays.join(', ')}`,
    `game ${inMs(played.work)}${card === null ? '' : `, graphics card ${inMs(card)}`}; without waiting for the screen ${inMs(flat.all)}, of which ${inMs(flat.busy)} in the browser; arithmetic ${arithmetic.toFixed(2)} ms`,
    `page ${inMs(played.page)} a frame; between frames, in a second: others' doings ${inMs(between.events)}, voices ${inMs(between.voices)}${between.sound === null ? '' : `; sound for ${percent(between.sound)} of the time`}`,
    `${thousands(drawn.triangles)} triangles (${thousands(drawn.shadowTriangles)} for shadows), ${Math.round(drawn.calls)} calls (${Math.round(drawn.shadowCalls)}), ${Math.round(drawn.memory)} MB, ${drawn.shaders} shaders, ${drawn.textures} textures, ${drawn.shapes} shapes`,
    `parts: ${played.parts
      .slice(0, 10)
      .map(([part, time]) => `${part} ${time.toFixed(2)}`)
      .join(', ')}`,
    ...describeArriving(arriving),
    ...(played.foreign ? [`${played.foreign} of ${played.hitchCount} hitches aren't the game's`] : []),
    ...played.hitches.map((hitch) => `hitch (${played.hitchCount}): ${describeHitch(hitch)}`),
    ...tasks.map(describeTask('task')),
  ];
}

/** Only what has something to do with how it runs. */
function describeSettings(settings: Settings) {
  const { autoQuality, resolution, shadows, shadowDistance, lamps, plants, particles } = settings;
  const { clouds, outlines, animals, frames, fieldOfView, names, brightness, colors, lessMotion, voice } = settings;
  const chosen = { resolution, shadows, shadowDistance, lamps, plants, particles, clouds, outlines, animals };
  const others = { frames, fieldOfView, names, brightness, colors, lessMotion, voice };
  const list = Object.entries({ ...chosen, ...others }).map(([name, value]) => `${name} ${value}`);
  return `${autoQuality ? 'Auto, now with ' : ''}${list.join(', ')}`;
}

/** All of it as text, for whoever looks into it. */
export function textOf(report: Report): string {
  const { at, build, machine, settings, pixels, loading, empty, refresh, scenes, qualities, costs, answers } = report;
  const { stopped, errors } = report;
  const found = findingsOf(report);
  return [
    `# Pawfire benchmark, ${at} UTC, build ${build} UTC`,
    ...(stopped ? [`ended early at "${stopped.at}": ${stopped.why}${stopped.error ? `, ${stopped.error}` : ''}`] : []),
    ...found.map((one) => `- ${one}`),
    ...errors.map((one) => `error: ${one}`),
    '',
    `browser: ${machine.browser}`,
    `graphics: ${machine.card}, ${machine.api}`,
    `computer: ${machine.threads ?? '?'} threads, ${machine.memory ?? '?'} GB or more, ${machine.touch ? 'touch' : 'mouse'}, ${machine.isSecure ? 'https' : 'NOT https'}, clock steps ${machine.clock.toFixed(3)} ms`,
    `screen: ${machine.screen.join('x')}, page ${machine.page.join('x')} at ${machine.ratio.toFixed(2)}, drawn with ${pixels.join('x')}, ${fpsOf(refresh).toFixed(0)} Hz`,
    `settings: ${describeSettings(settings)}`,
    ...(loading
      ? [
          `loading: page ${inMs(loading.page)}, scripts ${inMs(loading.scripts)}, first picture ${inMs(loading.picture)} (building ${inMs(loading.world)}), shapes ${loading.shapes === null ? 'not done' : inMs(loading.shapes)}, ${loading.files} files, ${loading.loaded.toFixed(1)} MB loaded`,
        ]
      : []),
    ...(empty
      ? [
          `game standing still: ${empty.fps.toFixed(0)} FPS, 1% low ${empty.low.toFixed(0)}, slowest ${inMs(empty.slowest)}, ${empty.hitchCount} hitches`,
        ]
      : []),
    answers
      ? `server: ${inMs(middle(answers))}, slowest ${inMs(Math.max(...answers))}, ${answers.length} answers`
      : 'server: no answer',
    '',
    ...table([
      ['FPS', '1% low', 'slowest', 'at first', 'game', 'page', 'GPU', 'flat', 'scene'],
      ...scenes.map(({ name, loads, played, arriving, card, flat }) => [
        played.fps.toFixed(0),
        played.low.toFixed(0),
        played.slowest.toFixed(1),
        loads ? 'loading' : arriving.slowest.toFixed(1),
        played.work.toFixed(1),
        played.page.toFixed(1),
        card?.toFixed(1) ?? '-',
        flat.all.toFixed(1),
        name,
      ]),
    ]),
    ...(qualities.length
      ? [
          '',
          ...table([
            ['FPS', '1% low', 'at first', 'flat', 'busy', 'quality'],
            ...qualities.map(({ name, fps, low, flat, arriving }) => [
              fps.toFixed(0),
              low.toFixed(0),
              arriving.slowest.toFixed(1),
              flat.all.toFixed(1),
              flat.busy.toFixed(1),
              name,
            ]),
          ]),
        ]
      : []),
    ...(costs.length
      ? [
          '',
          'What a frame saves without, in ms:',
          ...table([
            ['all', 'apart', 'busy', 'part'],
            ...costs
              .toSorted((a, b) => b.saves.all - a.saves.all)
              .map(({ name, saves, apart }) => [saves.all.toFixed(2), apart.toFixed(2), saves.busy.toFixed(2), name]),
          ]),
        ]
      : []),
    ...scenes.flatMap((scene) => ['', ...describeScene(scene)]),
    ...qualities.flatMap(({ name, arriving }) => ['', `## Change to ${name}`, ...describeArriving(arriving)]),
  ].join('\n');
}
