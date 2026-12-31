// Films the game for the website: `bun run films` lists what there is, `bun run films all` makes all of it anew, and `bun run films hero phone`
// only those. PICTURES=/some/folder/ puts them somewhere else to try something. KEEP=1 keeps what was filmed, and then CUT=1 only puts it
// together again. DRAFT=1 takes a picture of `crowd` instead, to see where everyone is. It needs a graphics card, ffmpeg and kwin
// (tools/hidden.sh), and nobody sees or hears anything of it. The game itself is in film.gd, which is told what to do here.
import { mkdirSync, rmSync } from 'node:fs';

import {
  beside,
  CAMPFIRE,
  EVERYONES_CAMP,
  Land,
  landOf,
  seatAt,
  tablesOn,
  topOf,
  type Emote,
  type Food,
  type GameName,
  type LandSeed,
  type Point,
  type Prop,
  type SpotKind,
} from '../../../../packages/shared/src';
import { FILMS } from '../../../web/src/content/facts';

const ROOT = new URL('../../', import.meta.url).pathname;
const OUT = process.env.PICTURES ?? new URL('../../../web/public/pictures/', import.meta.url).pathname;
const DRAFTS = `${ROOT}build/film`;
const GODOT = process.env.GODOT ?? `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
/** How wide the smaller ones are, for cards and phones: film.tsx of the website chooses. */
const SMALL = 1280;
const { atan, atan2, cos, hypot, PI, sin, tan } = Math;
const FPS = 30;
/** How many pictures the end of a film takes to turn into its beginning, and how many everyone has to get back to where they were. */
const SEAM = 12;
const GLIDES = 30;
/** An island with room around the fire, and woods behind it. */
const SEED = 42;
/** Closer than this to where planks end counts as next to them, in metres. */
const EDGE = 0.01;

/** Where a scene takes place: everything in it is placed as if it looked along +z from there. */
interface Stage extends Point {
  rotation: number;
}
/** An island, and where things are on it. */
function openIsland(island: LandSeed | null = { size: 'medium', seed: SEED }) {
  const land = new Land(island ?? landOf(EVERYONES_CAMP));
  const fire: Stage = { ...CAMPFIRE, rotation: land.heading };
  const planks = land.decks.find(({ kind }) => kind === 'dock')!;
  const dock: Stage = { ...beside(planks, planks.rotation, planks.length - EDGE), rotation: planks.rotation };
  return { land, fire, dock, about: island ? { island: island.size, seed: island.seed } : {} };
}

interface Pose extends Point {
  yaw: number;
}
type Guest = Pose & { y?: number; look: string; name?: string; emote?: Emote; dance?: number; light?: boolean };
/** Something on a stick, by how many seconds it has been over the fire, and whether it still is. */
interface Snack {
  food: Food;
  age: number;
  isOver: boolean;
}
/** What one of the guests does at a moment of a film, in seconds: a few steps, or what the server would tell of them. */
type Cue = { at: number; who: number } & (
  | { from: Pose; to: Pose; seconds: number }
  | { event: { type: string; snack?: Snack | null; to?: number; other?: number; [more: string]: unknown } }
);
type Spot = [x: number, y: number, z: number];
interface Film {
  size: [width: number, height: number];
  /** How wide it is for the website, if that's less. */
  width?: number;
  /** How much of it is left out at the top and at the bottom: the camera looks straight ahead for the water to be level, however much sky there is. */
  trims?: [top: number, bottom: number];
  /** There's another one for phones, `-narrow`, which don't show more than this much of its width. */
  narrow?: { share: number; width: number };
  island: Record<string, unknown>;
  /**
   * `low` has northern lights hang lower, as a share of how high they are, and `later` is for how many seconds more they've been moving, for
   * another shape. `moon` is where in the picture that is, as shares of it.
   */
  sky: {
    hour: number;
    season: string;
    weather?: string;
    aurora?: boolean;
    low?: number;
    later?: number;
    moon?: [x: number, y: number];
  };
  guests: Guest[];
  view: Record<string, unknown>;
  me: Point;
  before?: Cue[];
  /** How long everything settles before it begins, in seconds. */
  waits?: number;
  /** How long it is, or 0 for a picture. */
  seconds: number;
  /** Instead of SEAM. */
  seam?: number;
  /**
   * Everyone does exactly the same in all films with the same of these: they feel as if it was this season and hour, whatever is seen, and it
   * begins `at` so many seconds after they came, as all their movements go by the camp's clock. Loading has to be over 4 seconds before that.
   */
  alike?: { season: string; hour: number; at: number };
  /** Begins when the server's clock is at a multiple of this, in seconds, as dances do. */
  beat?: number;
  cues?: Cue[];
  /** Whose food stays as it is, so that it looks the same in the end, and for how many seconds it has been over the fire. */
  still?: Record<number, number>;
  /** When each guest talks, from and until, in seconds: with their names and microphones above their heads. */
  voices?: [from: number, until: number][][];
  /** Without the signs, for pictures that mustn't have any words in them. */
  wordless?: boolean;
  /** What's set another way than for the other films. */
  settings?: Record<string, string>;
  /** Which faces the guests make all the time, instead of what they feel like. */
  faces?: [eyes: string, mouth: string][];
  /** Seen as whoever plays on a phone sees it, with everything on the screen, and what they look like. */
  plays?: string;
  /** `plays` is on a computer instead. */
  computer?: true;
  /** With what the game sounds like meanwhile, as `<name>.wav` next to it: only for scenes that are cut together afterwards. */
  heard?: true;
  /** The page of the menu that's open: see menu.gd. */
  page?: string;
  /** The buttons that are pressed there, by what's on them. */
  presses?: string[];
  /** And those that are pressed during the film, and keys that go down or up then. */
  clicks?: [at: number, words: string][];
  keys?: [at: number, key: string, isDown: boolean][];
  /** The characters that whoever plays has saved. */
  kept?: string[];
  /** The face of whoever plays, instead of what they feel like. */
  mine?: [eyes: string, mouth: string];
  /** How much further around and up than usual their camera is, in radians, and how much further away. */
  orbit?: { yaw?: number; pitch?: number; distance?: number };
  /** What goes on at the tables of everyone's camp, by their numbers: who sits there, and where each piece went to. */
  tables?: Record<number, { game: GameName; seats: [number, number]; moves: (number | [from: number, to: number])[] }>;
  /** Their fingers, each from when it touches the screen until it's lifted: when it's where, as shares of the picture. */
  fingers?: [at: number, x: number, y: number][][];
  /** Films of the first guest in each of these looks instead, cut out, and what they do: see fidgets.gd, or an emote. */
  cutouts?: { look: string; does: string }[];
  /** Instead of GLIDES. */
  glides?: number;
}

const pose = (stage: Stage, x: number, z: number, yaw: number): Pose => ({
  ...beside(stage, stage.rotation, z, x),
  yaw: yaw + stage.rotation,
});
const facing = (x: number, z: number, to: Point) => atan2(to.x - x, to.z - z);
const flatDistance = (a: Point, b: Point) => hypot(a.x - b.x, a.z - b.z);
/** From where a scene is seen. Heights are above the floor where the stage is. `tide` is how much higher than usual the sea is, and up to where `mown`
 * leaves out the grass in front of the camera, in metres. */
function viewOf(
  stage: Stage,
  from: Spot,
  to: Spot,
  more: { fov?: number; near?: number; tide?: number; mown?: number } = {},
) {
  const spot = ([x, y, z]: Spot): Spot => {
    const at = beside(stage, stage.rotation, z, x);
    return [at.x, y, at.z];
  };
  return { floor: [stage.x, stage.z], from: spot(from), to: spot(to), ...more };
}
const emote = (at: number, who: number, name: Emote | null, to?: number): Cue => ({
  at,
  who,
  event: { type: 'emote', emote: name, ...(to !== undefined && { to }) },
});

/** The names of the characters to start with, for each animal. */
const PRESETS: Record<string, string[]> = {};
let species = '';
for (const line of (await Bun.file(`${ROOT}made/ui/presets.gd`).text()).split('\n')) {
  species = /^\t(\w+) = \[/.exec(line)?.[1] ?? species;
  const name = /^\t\t\{ name = "(.*?)"/.exec(line)?.[1];
  if (name) (PRESETS[species] ??= []).push(name);
}

/** How long a move of a dance goes on, in seconds, and which ones there are by their numbers: dances.gd. */
const PHRASE = 8 / 2.1;
const DANCES = [18, 3, 7, 1];

/** What the website's first screen looks like in each season, on light pages and on dark ones. */
const OPENINGS = {
  spring: { day: { hour: 9.5 }, night: { hour: 20.7 } },
  summer: { day: { hour: 18.8 }, night: { hour: 23 } },
  fall: { day: { hour: 17.8 }, night: { hour: 20.25 } },
  winter: { day: { hour: 8 }, night: { hour: 23, aurora: true } },
};
/** The same place on a wide screen and on a phone. */
const FRAMES = {
  wide: { size: [2560, 1600], from: [0, 0.75, 6.7], to: [0, 2.38, 0], more: { fov: 46 } },
  tall: { size: [1080, 2160], from: [0, 0.95, 6.9], to: [0, 3.1, 0], more: { fov: 72, near: 2.2 } },
} satisfies Record<string, { size: [number, number]; from: Spot; to: Spot; more: object }>;
/** Late at night, wide screens would cut off the moon and most of the northern lights. The moon hangs low enough to never get behind the bar. */
const LATE = 23;
const LOWER = { low: 0.72, moon: [0.9, 0.46] } satisfies Partial<Film['sky']>;
const FRIENDS = [
  'dog/Golden',
  'otter/River otter',
  'raccoon/Raccoon',
  'bunny/Cottontail',
  'redPanda/Red panda',
  'cat/Rose',
];
/** The page turns one of these films into another one at the same second. In winter everyone is warm by the fire, and nothing else distracts them. */
const ALIKE = { season: 'winter', hour: 12, at: 7.5 } satisfies Film['alike'];
/** Everyone at the fire, with room in the sky for the headline. */
function opening(season: keyof typeof OPENINGS, time: 'day' | 'night', frame: keyof typeof FRAMES): Film {
  const { fire, about } = openIsland();
  const { size, from, to, more } = FRAMES[frame];
  const sky = OPENINGS[season][time];
  const seats = [-1.42, -0.86, -0.34, 0.34, 0.86, 1.42];
  const guests = FRIENDS.map((look, i): Guest => {
    const turn = PI + seats[i]!;
    return { look, emote: 'sit', ...pose(fire, sin(turn) * 2.05, cos(turn) * 2.05, turn + PI - seats[i]! * 0.42) };
  });
  return {
    size: size as [number, number],
    island: about,
    sky: { season, ...sky, ...(frame === 'wide' && sky.hour === LATE && LOWER) },
    guests,
    me: beside(fire, fire.rotation, 9, 0),
    view: viewOf(fire, from as Spot, to as Spot, more),
    alike: ALIKE,
    seconds: 8,
  };
}

/** Pictures for the page on Steam, which branding/src/steam.ts puts the logo on: how large, and from where it's seen. All are the same moment. */
const SHELVES = {
  main: { size: [2464, 1412], from: [0, 0.62, 5.3], to: [0, 1.5, 0], more: { fov: 41 } },
  header: { size: [1840, 860], from: [0, 0.62, 5.3], to: [0, 1.18, 0], more: { fov: 32 } },
  tall: { size: [1496, 1792], from: [0, 0.7, 5.3], to: [0, 1.6, 0], more: { fov: 46 } },
  hero: { size: [3840, 1240], from: [0, 0.75, 6.7], to: [0, 1.42, 0], more: { fov: 31 } },
  library: { size: [1200, 1800], from: [0, 0.7, 5.3], to: [0, 1.88, 0], more: { fov: 58.5 } },
  behind: { size: [2876, 1620], from: [0, 0.75, 6.7], to: [0, 2.6, 0], more: { fov: 46 } },
} satisfies Record<string, { size: [number, number]; from: Spot; to: Spot; more: object }>;
interface Friend {
  look: string;
  /** To the right of the fire, and in front of it, in metres. */
  at: [x: number, z: number];
  does: Emote;
  face: NonNullable<Film['faces']>[number];
  food?: Food;
}
/** Two next to the fire with something on a stick, and the others behind it, where the flames are in front of nobody. */
const SITTING: Friend[] = [
  { look: 'cat/Rose', at: [-1.22, 0.3], does: 'sit', face: ['open', 'smile'], food: 'marshmallow' },
  { look: 'dog/Golden', at: [1.22, 0.3], does: 'sit', face: ['open', 'smile'], food: 'marshmallow' },
];
const STANDING: Friend[] = [
  { look: 'redPanda/Red panda', at: [-0.74, -0.95], does: 'wave', face: ['open', 'grin'] },
  { look: 'raccoon/Raccoon', at: [0.74, -0.95], does: 'cheer', face: ['happy', 'grin'] },
];
const AROUND: Friend[] = [
  { look: 'bunny/Lilac', at: [-2.32, -0.6], does: 'cheer', face: ['open', 'grin'] },
  { look: 'otter/River otter', at: [2.32, -0.6], does: 'wave', face: ['open', 'smile'] },
];
/** Closer together than on the website, as these are often seen small. */
function shelf(frame: keyof typeof SHELVES): Film {
  const { fire, about } = openIsland();
  const { size, from, to, more } = SHELVES[frame];
  const eye = { x: from[0], z: from[2] };
  const isNarrow = size[0] < size[1];
  // The page itself is on top of the last one
  const friends = frame === 'behind' ? [] : [...SITTING, ...STANDING, ...(isNarrow ? [] : AROUND)];
  const [toasts, moves] = [0, 5.6];
  return {
    size: size as [number, number],
    island: about,
    sky: { season: 'spring', hour: 20.7 },
    guests: friends.map(({ look, at: [x, z], does }): Guest => {
      const [here, there] = [facing(x, z, eye), facing(x, z, { x: 0, z: 0 })];
      return { look, ...pose(fire, x, z, here + sin(there - here) * 0.3), ...(does === 'sit' && { emote: does }) };
    }),
    me: beside(fire, fire.rotation, 9, 0),
    view: viewOf(fire, from as Spot, to as Spot, more),
    before: [
      ...friends.flatMap(({ food }, who): Cue[] =>
        food ? [{ at: toasts, who, event: { type: 'snack', how: 'cook', snack: { food, age: 0, isOver: true } } }] : [],
      ),
      ...friends.flatMap(({ does }, who) => (does === 'sit' ? [] : [emote(moves, who, does)])),
    ],
    faces: friends.map(({ face }) => face),
    wordless: true,
    waits: 0.9,
    seconds: 0,
  };
}

/** How islands are flown around: for how many seconds each, how many pictures one takes to turn into the next, and from where. */
const FLIGHT = { seconds: 3.5, seam: 15, from: -0.15, by: 0.3, up: 1, fov: 48 };
/** How much of the picture's width each one takes, larger ones more of it, and from where it's seen, for it to lie across. */
const ISLANDS: { island: LandSeed; share: number; turn: number }[] = [
  { island: { size: 'small', seed: 3 }, share: 0.5, turn: 0 },
  { island: { size: 'medium', seed: 5 }, share: 0.66, turn: 0 },
  { island: { size: 'large', seed: 7 }, share: 0.8, turn: PI / 2 },
  { island: { size: 'huge', seed: 153 }, share: 0.9, turn: 0 },
];
/** The middle of an island with everything around it, and how far it reaches from there, in metres. */
function extentOf(land: Land) {
  const dry: Point[] = [];
  for (let x = -land.half; x < land.half; x += 3)
    for (let z = -land.half; z < land.half; z += 3) if (land.terrainHeight(x, z) > 0) dry.push({ x, z });
  const middle = (of: (spot: Point) => number) => (Math.max(...dry.map(of)) + Math.min(...dry.map(of))) / 2;
  const at = { x: middle(({ x }) => x), z: middle(({ z }) => z) };
  return { ...at, reach: Math.max(...dry.map(({ x, z }) => Math.hypot(x - at.x, z - at.z))) };
}
const SEASONS = Object.keys(OPENINGS) as (keyof typeof OPENINGS)[];

/** What the pages of the website begin with: who stands there, how far to the right, what they do, and where around the fire that is. */
interface Banner {
  who: [look: string, x: number, z: number, does: Emote][];
  /** Which way it looks across the fire, and how far from it they are. */
  turn: number;
  away: number;
  day: Film['sky'];
  night: Film['sky'];
}
const BANNERS: Record<string, Banner> = {
  game: {
    who: [
      ['fox/Ranger', 1, 0, 'wave'],
      ['bunny/Strawberry', 2.05, -0.2, 'laugh'],
    ],
    turn: 0.2,
    away: 5,
    day: { season: 'summer', hour: 9 },
    night: { season: 'summer', hour: 22.5, moon: [0.9, 0.3] },
  },
  characters: {
    who: [
      ['cat/Blossom', 0.7, -0.1, 'shy'],
      ['raccoon/Forager', 1.7, 0.1, 'cheer'],
      ['dog/Puddles', 2.7, -0.1, 'wave'],
    ],
    turn: 0.9,
    away: 5,
    day: { season: 'spring', hour: 9.5 },
    night: { season: 'spring', hour: 21 },
  },
  guide: {
    who: [['raccoon/Berry picker', 1.95, 0, 'wave']],
    turn: 1.75,
    away: 5,
    day: { season: 'fall', hour: 10 },
    night: { season: 'fall', hour: 21 },
  },
  news: {
    who: [
      ['otter/Florist', 1.05, 0, 'gasp'],
      ['mouse/Ballerina', 2.05, 0, 'cheer'],
    ],
    turn: 0.45,
    away: 5,
    day: { season: 'winter', hour: 9.5 },
    night: { season: 'winter', hour: 22, moon: [0.88, 0.2] },
  },
  help: {
    who: [
      ['bear/Forest ranger', 1.05, 0, 'wave'],
      ['sheep/First day of school', 2.15, 0, 'yes'],
    ],
    turn: -1.1,
    away: 5,
    day: { season: 'summer', hour: 17.5 },
    night: { season: 'summer', hour: 22.5, moon: [0.86, 0.2] },
  },
  rules: {
    who: [
      ['deer/Winter coat', 1.05, 0, 'bow'],
      ['sheep/Meadow', 2.1, 0, 'love'],
    ],
    turn: 1.15,
    away: 5,
    day: { season: 'summer', hour: 17.5 },
    night: { season: 'summer', hour: 22 },
  },
  download: {
    who: [
      ['axolotl/Snorkeler', 1, 0, 'cheer'],
      ['redPanda/Autumn hiker', 2.1, -0.1, 'stretch'],
    ],
    turn: 1.35,
    away: 5,
    day: { season: 'fall', hour: 9 },
    night: { season: 'fall', hour: 21 },
  },
};
/** Where they are from the left, as a share of the picture: page-header.tsx */
const FACES = 0.71;
/** How much sky there is above what a view of `fov` degrees and this height shows, for the words to be in, in pixels. */
const SKY = 230;
const VIEW = { height: 1200, fov: 49 };
function banner({ who, turn, away, ...skies }: Banner, time: 'day' | 'night'): Film {
  const { fire, about } = openIsland();
  const stage: Stage = { ...beside(fire, fire.rotation + turn, away), rotation: fire.rotation + turn };
  const camera = { x: 0, z: 4 };
  // The camera looks at the middle, so there's as much more below, which is cut off again
  const height = VIEW.height + 2 * SKY;
  const fov = (2 * atan((tan((VIEW.fov * PI) / 360) * height) / VIEW.height) * 180) / PI;
  return {
    size: [2880, height],
    trims: [0, SKY],
    width: 2560,
    narrow: { share: 0.625, width: 1200 },
    island: about,
    sky: skies[time],
    guests: who.map(([look, x, z]) => ({ look, ...pose(stage, x, z, facing(x, z, camera) * 0.7) })),
    me: beside(stage, stage.rotation, camera.z + 3, 0),
    view: viewOf(stage, [0, 0.66, camera.z], [0, 1.44, 0], { fov, mown: camera.z + 0.4 }),
    // For the smoke to be there
    waits: 5.7,
    seconds: 10,
    cues: who.map(([, , , does], i) => emote(1 + i * (who.length > 2 ? 2.7 : 4), i, does)),
  };
}

/**
 * Where the website's visitors dress someone: `place-sea-day`, and which outfit belongs where is up to animals.ts of the website. Nobody is
 * there, as whoever they pick is put on top. It's seen from as far away as those are filmed from, for the ground to be below their feet:
 * see `animal-` further down.
 */
interface Place {
  /** What they stand in front of, on which island, or at the fire of the usual one. */
  spot?: [kind: SpotKind, seed: number];
  /** From which side that's seen, how far behind them it is, and how far to the side they are from it. */
  turn: number;
  away: number;
  aside: number;
  season: string;
  /** Late at night only a fire is bright enough. */
  dusk?: number;
}
const PLACES: Record<string, Place> = {
  camp: { turn: -1.1, away: 4, aside: 1.4, season: 'spring' },
  flowers: { spot: ['flowers', 17], turn: -0.5, away: 6, aside: 0, season: 'summer', dusk: 20.3 },
  sea: { spot: ['lighthouse', 2], turn: 0, away: 8, aside: 1.4, season: 'summer', dusk: 20.3 },
  snow: { turn: 2, away: 4, aside: 1.4, season: 'winter' },
  fall: { turn: 2, away: 4, aside: 1.4, season: 'fall' },
  lanterns: { spot: ['oldTree', 14], turn: 0, away: 8, aside: 1.4, season: 'fall' },
  stones: { spot: ['stones', 6], turn: 0.5, away: 8, aside: 0, season: 'fall', dusk: 20.3 },
};
function place({ spot, turn, away, aside, season, dusk = 21 }: Place, time: 'day' | 'night'): Film {
  const { land, fire, about } = openIsland(spot && { size: 'medium', seed: spot[1] });
  const goal = land.spots.find(({ kind }) => kind === spot?.[0]);
  const from = goal ? { ...goal, rotation: goal.heading } : fire;
  const rotation = from.rotation + turn;
  const stage: Stage = { ...beside(from, rotation, away, aside), rotation };
  return {
    size: [1440, 1440],
    width: 1200,
    island: about,
    sky: { season, hour: time === 'day' ? 9.5 : dusk },
    guests: [],
    me: beside(stage, stage.rotation, 7, 0),
    view: viewOf(stage, [0, 0.86, 3.6], [0, 0.92, 0], { fov: 34, mown: 4 }),
    waits: 5.7,
    seconds: 8,
  };
}

const SCENES: Record<string, () => Film> = {
  ...Object.fromEntries(
    (Object.keys(SHELVES) as (keyof typeof SHELVES)[]).map((frame) => [`steam-${frame}`, () => shelf(frame)]),
  ),
  ...Object.fromEntries(
    Object.entries(PLACES).flatMap(([name, about]) =>
      (['day', 'night'] as const).map((time) => [`place-${name}-${time}`, () => place(about, time)]),
    ),
  ),
  /** `page-guide-day` */
  ...Object.fromEntries(
    Object.entries(BANNERS).flatMap(([page, about]) =>
      (['day', 'night'] as const).map((time) => [`page-${page}-${time}`, () => banner(about, time)]),
    ),
  ),
  /** The website's first screen: `hero-spring-day-wide` */
  ...Object.fromEntries(
    SEASONS.flatMap((season) =>
      (['day', 'night'] as const).flatMap((time) =>
        (['wide', 'tall'] as const).map((frame) => [
          `hero-${season}-${time}-${frame}`,
          () => opening(season, time, frame),
        ]),
      ),
    ),
  ),
  fishing() {
    const { dock, about } = openIsland();
    const z = -0.35;
    const guests = ['axolotl/Snorkeler', 'cat/Fisher', 'mouse/Cheese'].map((look, i): Guest => ({
      look,
      ...pose(dock, -1.05 + i * 1.05, z, (i - 1) * 0.12),
      ...(i === 2 && { emote: 'sit' as const }),
    }));
    const caught = { kind: 'perch', size: 28, style: 7 };
    const line = beside(dock, dock.rotation, z + 4, -0.9);
    return {
      size: [2160, 1216],
      island: about,
      sky: { season: 'summer', hour: 19.17 },
      guests,
      me: beside(dock, dock.rotation, -14, 0),
      view: viewOf(dock, [-3, 0.8, z + 4.5], [0.45, 0.66, z], { fov: 37 }),
      before: [
        { at: 0, who: 0, event: { type: 'fishing', at: line } },
        { at: 0, who: 1, event: { type: 'fishing', at: beside(dock, dock.rotation, z + 4.4, 1.4) } },
      ],
      waits: 5.2,
      seconds: 11,
      // Throws it back, for the film to start over
      cues: [
        { at: 2, who: 0, event: { type: 'bite' } },
        { at: 2.7, who: 0, event: { type: 'catch', catch: caught } },
        { at: 6.6, who: 0, event: { type: 'release', at: beside(dock, dock.rotation, z + 3.2, -0.8) } },
        { at: 8, who: 0, event: { type: 'fishing', at: line } },
      ],
    };
  },
  dancing() {
    const { fire, about } = openIsland();
    const looks = ['fox/Red fox', 'sheep/Cloud', 'monkey/Hula', 'bear/Panda', 'deer/Fawn'];
    const allDance = (at: number, dance: number) =>
      looks.map((_, who): Cue => ({ at, who, event: { type: 'emote', emote: 'dance', dance } }));
    return {
      size: [2160, 1216],
      island: about,
      sky: { season: 'spring', hour: 10.5 },
      guests: looks.map((look, i) => ({ look, ...pose(fire, -1.9 + i * 0.95, 5.6 - Math.abs(i - 2) * 0.3, 0) })),
      me: beside(fire, fire.rotation, 14, 0),
      view: viewOf(fire, [0.5, 0.95, 9.4], [0, 0.72, 5], { fov: 40 }),
      // Four moves, a phrase each, and the last one is on already when the first one begins
      before: allDance(0, DANCES.at(-1)!),
      cues: DANCES.flatMap((dance, i) => allDance(i * PHRASE, dance)),
      waits: 5,
      seconds: DANCES.length * PHRASE,
      beat: PHRASE,
    };
  },
  /** They hug, take a step back, and one gets a pat on the head. */
  hug() {
    const { fire, about } = openIsland();
    const [x, z] = [3.4, 4.4];
    // Half towards each other, and half towards the camera
    const apart = [pose(fire, x - 0.44, z, 0.55), pose(fire, x + 0.44, z, -0.6)] as const;
    // Where a paw gets to the side of a head best (`SIDE` and `stands` in pats.gd)
    const patting = [pose(fire, x - 0.44, z, 0.9), pose(fire, x + 0.44, z, 1.3 - PI / 2)] as const;
    // The rest of the way they step in by themselves, and their heads turn to the camera
    const facing = [pose(fire, x - 0.44, z, PI / 2), pose(fire, x + 0.44, z, -PI / 2)] as const;
    const both = (at: number, seconds: number, from: typeof apart, to: typeof apart) =>
      ([0, 1] as const).map((who): Cue => ({ at, who, from: from[who], to: to[who], seconds }));
    return {
      size: [1800, 1012],
      island: about,
      sky: { season: 'fall', hour: 15.5 },
      guests: [
        { look: 'bunny/Lilac', ...apart[0] },
        { look: 'bear/Teddy', ...apart[1] },
      ],
      me: beside(fire, fire.rotation, z + 3, x + 0.5),
      view: viewOf(fire, [x + 0.5, 0.85, z + 3], [x, 0.62, z], { fov: 34 }),
      waits: 1.5,
      seconds: 10.6,
      cues: [
        ...both(1.1, 0.4, apart, facing),
        ...[0, 1].map((who): Cue => ({ at: 1.45, who, event: { type: 'emote', emote: 'hug', to: 1 - who, dance: 2 } })),
        ...both(5.75, 0.4, facing, patting),
        emote(6.5, 0, 'pat', 1),
        ...both(9.5, 0.35, patting, apart),
      ],
    };
  },
  cooking() {
    const { fire, about } = openIsland(null);
    // Those who hand something over sit closer together, where both of their faces can be seen past the fire
    const cooks: [look: string, food: Food | null, turn: number, age: number][] = [
      ['raccoon/Camper', 'marshmallow', -1.6, 0],
      ['redPanda/Red panda', null, -2.2, 0],
      ['cat/Calico', 'sausage', 2.6, 13],
      ['bunny/Cottontail', 'corn', 1.75, 14],
    ];
    // The next one is as far in the end as this one is now
    const [seconds, next] = [13, 6.4];
    const age = seconds - next;
    const golden = { food: 'marshmallow', age: age + 1.6, isOver: false } as const;
    const snack = (at: number, who: number, how: string, snack: Snack | null, other?: number): Cue => ({
      at,
      who,
      event: { type: 'snack', how, snack, ...(other !== undefined && { other }) },
    });
    return {
      size: [2160, 1216],
      island: about,
      sky: { season: 'fall', hour: 18.5 },
      guests: cooks.map(([look, , turn]) => ({
        look,
        emote: 'sit',
        ...pose(fire, sin(turn) * 1.9, cos(turn) * 1.9, turn + PI),
      })),
      me: beside(fire, fire.rotation, 5, 2.5),
      view: viewOf(fire, [1.28, 1.9, 2.5], [-1.1, 0.5, -0.65]),
      before: cooks.flatMap(([, food, , age], who) =>
        food ? [snack(0, who, 'cook', { food, age, isOver: true })] : [],
      ),
      waits: 2.3,
      seconds,
      still: Object.fromEntries(cooks.flatMap(([, , , age], i) => (age ? [[i, age]] : []))),
      cues: [
        snack(0, 0, 'cook', { ...golden, age, isOver: true }),
        snack(1.6, 0, 'take', golden),
        snack(2.7, 0, 'give', null, 1),
        snack(2.7, 1, 'get', golden, 0),
        snack(4.3, 1, 'eat', null),
        snack(next, 0, 'cook', { ...golden, age: 0, isOver: true }),
      ],
    };
  },
  /** Friends who sit by the fire at dusk and talk, one after the other. */
  talking() {
    const { fire, about } = openIsland(null);
    const friends = [
      ['otter/River otter', 'Pebble', -1.78],
      ['cat/Calico', 'Mochi', -2.42],
      ['bear/Teddy', 'Bruno', 2.42],
      ['redPanda/Red panda', 'Juniper', 1.78],
    ] as const;
    return {
      size: [2160, 1216],
      island: about,
      sky: { season: 'summer', hour: 20 },
      guests: friends.map(([look, name, turn]) => ({
        look,
        name,
        emote: 'sit',
        ...pose(fire, sin(turn) * 1.95, cos(turn) * 1.95, turn + PI + Math.sign(turn) * 0.6),
      })),
      me: beside(fire, fire.rotation, 5.4, 0),
      view: viewOf(fire, [0, 1.2, 4.7], [0, 0.8, 0], { fov: 36 }),
      settings: { interface_size: '280' },
      waits: 2.5,
      seconds: 11,
      voices: [
        [
          [0.4, 2.3],
          [8.6, 10.2],
        ],
        [[2.7, 4.9]],
        [[7, 8.4]],
        [[5.2, 6.8]],
      ],
    };
  },
  christmas() {
    const { fire, land, about } = openIsland();
    // Wherever this island has room for it, seen from the fire
    const { x, z } = land.winter.tree;
    const tree: Stage = { x, z, rotation: atan2(fire.x - x, fire.z - z) };
    const camera = { x: 0.2, z: 5.4 };
    const spots = [
      ["deer/Santa's helper", -1.35, 1.75],
      ['redPanda/Cookie', -0.45, 2.15],
      ['sheep/Snowed in', 1.25, 1.8],
    ] as const;
    return {
      size: [1440, 1440],
      island: about,
      sky: { season: 'christmas', weather: 'snow', hour: 21 },
      guests: spots.map(([look, dx, dz], i) => ({
        look,
        light: i === 0,
        ...pose(tree, dx, dz, facing(dx, dz, camera)),
      })),
      me: beside(tree, tree.rotation, camera.z, camera.x),
      view: viewOf(tree, [camera.x, 1.3, camera.z], [0, 1.55, 0], { fov: 52 }),
      waits: 3.5,
      seconds: 11,
      // All those flakes would be gone at once otherwise
      seam: 50,
      cues: [emote(1.6, 2, 'wave'), emote(3.4, 1, 'cheer'), emote(5.6, 0, 'wave')],
    };
  },
  /** Two on the dock, looking at the northern lights. */
  dock() {
    const { dock, about } = openIsland();
    const z = -0.3;
    return {
      size: [2560, 1024],
      island: about,
      sky: { season: 'summer', hour: 23, aurora: true },
      guests: [
        { look: 'fox/Red fox', emote: 'sit', ...pose(dock, -0.42, z, 0.12) },
        { look: 'cat/Rose', emote: 'sit', light: true, ...pose(dock, 0.42, z, -0.12) },
      ],
      me: beside(dock, dock.rotation, z - 5, 0),
      view: viewOf(dock, [0, 1.05, z - 4.6], [0, 1.35, z], { fov: 36 }),
      waits: 5.5,
      seconds: 8,
      // The sea under northern lights moves a lot, but softly
      seam: 50,
    };
  },
  /** Two on the side of the dock, looking at the northern lights. On the website, waves cut it off at the bottom. */
  pier() {
    const { dock, about } = openIsland();
    const across = 1.2;
    const stage: Stage = { ...beside(dock, dock.rotation, -1.7, across), rotation: dock.rotation + 1.48 };
    const seat = (along: number, turn: number) => ({
      ...beside(dock, dock.rotation, along, across),
      yaw: dock.rotation + PI / 2 + turn,
    });
    return {
      size: [2560, 1486],
      trims: [100, 316],
      island: about,
      sky: { season: 'summer', hour: 23, aurora: true, later: 170 },
      guests: [
        { look: 'fox/Red fox', emote: 'sit', ...seat(-1.28, 0.12) },
        { look: 'cat/Rose', emote: 'sit', light: true, ...seat(-2.12, -0.12) },
      ],
      me: beside(stage, stage.rotation, -8, 0),
      view: viewOf(stage, [0, 0.55, -6.4], [0, 0.55, 0], { fov: 60.3, tide: 0.5 }),
      waits: 5.5,
      seconds: 8,
      // The sea under northern lights moves a lot, but softly
      seam: 50,
    };
  },
  /** What it looks like on a phone: someone walks up to two at the fire, and sits down with them. */
  phone() {
    const { fire, about } = openIsland();
    // From where nothing is in front of the camera
    const stage: Stage = { ...fire, rotation: fire.rotation + 0.45 };
    return {
      size: [2220, 1080],
      island: about,
      sky: { season: 'summer', hour: 18.6 },
      guests: [
        { look: 'cat/Calico', name: 'Mochi', emote: 'sit', ...pose(stage, -0.6, -2.5, 0.2) },
        { look: 'raccoon/Camper', name: 'Biscuit', ...pose(stage, 1.7, -1.4, -0.9) },
      ],
      me: pose(stage, 0, 6, PI),
      plays: 'fox/Little Red',
      settings: { interface_size: '300' },
      view: viewOf(fire, [0, 0, 0], [0, 0, 0]),
      waits: 2,
      seconds: 8.5,
      glides: 0,
      cues: [
        { at: 0.9, who: 0, event: { type: 'chat', text: 'come sit with us!' } },
        { at: 1.2, who: 1, event: { type: 'emote', emote: 'wave' } },
        { at: 4.7, who: 1, event: { type: 'emote', emote: 'cheer' } },
      ],
      fingers: [
        // Walks to the log to the left of the fire
        [
          [0.5, 0.13, 0.71],
          [0.8, 0.106, 0.61],
          [3, 0.106, 0.61],
        ],
        // Presses "Sit"
        [
          [3.7, 0.485, 0.32],
          [3.85, 0.485, 0.32],
        ],
      ],
    };
  },
  /** Many of them around the fire of the big island. */
  crowd() {
    const { land, fire, about } = openIsland(null);
    const kinds = [...new Set(Object.keys(PRESETS))];
    const camera = beside(fire, fire.rotation, 9.5);
    const logs = land.props
      .filter((prop) => prop.kind === 'log' && flatDistance(prop, fire) < 9)
      .toSorted((a, b) => flatDistance(a, camera) - flatDistance(b, camera));
    const spots: (Pose & { y?: number; emote: Emote })[] = [];
    /** Whether someone at a spot has another one in front of them, or something as wide as `room`, as seen from here. */
    const isBehind = (spot: Point, at: Point, room: number) => {
      const away = flatDistance(spot, camera);
      const turn = facing(camera.x, camera.z, spot) - facing(camera.x, camera.z, at);
      return flatDistance(at, camera) < away + 0.4 && Math.abs(sin(turn / 2)) * 2 * away < room;
    };
    const isHidden = (at: Point) => spots.some((spot) => isBehind(at, spot, 0.54) || isBehind(spot, at, 0.6));
    const isAtEdge = (at: Point) => cos(facing(camera.x, camera.z, at) - facing(camera.x, camera.z, fire)) < cos(0.55);
    const isAcross = (log: Prop) => Math.abs(sin(log.rotation - facing(camera.x, camera.z, log))) < 0.75;
    /** Looking there, but a little towards here too. */
    const turned = (at: Point, yaw: number) => yaw + sin(facing(at.x, at.z, camera) - yaw) * 0.45;
    // Some sit on the logs around the fire and look at it, unless that's away from here: two of them, or one where they'd hide each other
    for (const log of logs) {
      for (const along of isAcross(log) ? [-0.44, 0.44] : [0]) {
        const at = beside(log, log.rotation, 0, along * log.scale);
        const yaw = log.rotation + (cos(log.rotation - facing(at.x, at.z, fire)) > 0 ? 0 : PI);
        if (cos(yaw - facing(at.x, at.z, camera)) < -0.35 || isHidden(at) || isAtEdge(at)) continue;
        spots.push({ ...at, y: topOf(log, at.x, at.z)!, yaw: turned(at, yaw), emote: 'sit' });
      }
    }
    // Everyone else wherever there's room, from the front to the back
    const rings = [2.9, 4.4, 5.6, 6.9, 8.2].flatMap((radius, ring) =>
      Array.from({ length: 48 }, (_, i) => ({ radius, ring, turn: 1 + ((2 * (PI - 1)) / 47) * i })),
    );
    for (const { radius, ring, turn } of rings) {
      const { x, z, yaw } = pose(fire, sin(turn) * radius, cos(turn) * radius, turn + PI);
      const isFree =
        !land.isBlocked(x, z) &&
        land
          .near(x, z)
          .every((prop) => flatDistance(prop, { x, z }) > prop.radius + (prop.kind === 'log' ? 0.7 : 0.4)) &&
        spots.every((spot) => flatDistance(spot, { x, z }) > 1.05);
      if (
        !isFree ||
        isAtEdge({ x, z }) ||
        isHidden({ x, z }) ||
        logs.some((log) => isBehind({ x, z }, log, isAcross(log) ? 1.3 : 0.75))
      )
        continue;
      const emotes: Emote[] = ring ? ['dance', 'cheer', 'dance', 'wave'] : ['sit'];
      spots.push({ x, z, yaw: turned({ x, z }, yaw), emote: emotes[spots.length % emotes.length]! });
    }
    const dance = (who: number): Cue => ({ at: 0, who, event: { type: 'emote', emote: 'dance', dance: 22 } });
    const guests = spots.map(({ emote, ...at }, i): Guest => {
      const kind = kinds[(i * 5) % kinds.length]!;
      const names = PRESETS[kind]!;
      return {
        look: `${kind}/${names[(i * 7 + Math.floor(i / kinds.length)) % names.length]}`,
        ...at,
        ...(emote === 'sit' && { emote }),
      };
    });
    return {
      size: [2880, 1440],
      island: about,
      sky: { season: 'summer', hour: 18.5 },
      guests,
      me: beside(fire, fire.rotation, 9.5, 0),
      view: viewOf(fire, [0, 2.3, 9.5], [0, 1.5, 0], { fov: 37 }),
      waits: 5,
      before: spots.flatMap(({ emote: does }, who): Cue[] => (does === 'dance' ? [dance(who)] : [])),
      seconds: process.env.DRAFT ? 0 : 3 * PHRASE,
      beat: PHRASE,
      seam: 30,
      // The others wave or cheer now and then, each at another time
      cues: spots.flatMap(({ emote: does }, who): Cue[] =>
        does === 'wave' || does === 'cheer'
          ? [0.3, 4.4].map((from) => emote(from + ((who * 7) % 10) * 0.2, who, does))
          : [],
      ),
    };
  },
};
/** A moment of a film as a picture, for the page on Steam: 16:9, and what happens until then comes first. */
function still(film: Film, at: number, more: Partial<Film> = {}): Film {
  const { before = [], waits = 1, cues = [] } = film;
  const begins = Math.max(0, ...before.map((cue) => cue.at)) + waits;
  const all = [...before, ...cues.filter((cue) => cue.at <= at).map((cue) => ({ ...cue, at: cue.at + begins }))];
  const last = Math.max(0, ...all.map((cue) => cue.at));
  return {
    ...film,
    size: [2560, 1440],
    before: all,
    waits: begins + at - last,
    cues: [],
    seconds: 0,
    beat: 0,
    trims: [0, 0],
    ...more,
  };
}
/** The presets from this one on are nods to characters of others, which don't belong in pictures that advertise the game. */
const NODS = 20;
const withoutNods = (film: Film): Film => ({
  ...film,
  guests: film.guests.map((guest) => {
    const [kind = '', name = ''] = guest.look.split('/');
    const at = PRESETS[kind]!.indexOf(name);
    return at < NODS ? guest : { ...guest, look: `${kind}/${PRESETS[kind]![at - NODS / 2]}` };
  }),
});
const says = (at: number, who: number, text: string): Cue => ({ at, who, event: { type: 'chat', text } });
const cooks = (who: number, food: Food, age = 6): Cue => ({
  at: 0,
  who,
  event: { type: 'snack', how: 'cook', snack: { food, age, isOver: true } },
});
/** Friends in the evening, as one of them sees it on a computer. */
function evening(): Film {
  const { fire, about } = openIsland();
  const stage: Stage = { ...fire, rotation: fire.rotation + 0.35 };
  const around = (turn: number, away: number) => pose(stage, sin(turn) * away, cos(turn) * away, turn + PI);
  return {
    size: [2560, 1440],
    island: about,
    sky: { season: 'summer', hour: 19.2 },
    guests: [
      { look: 'cat/Calico', name: 'Mochi', emote: 'sit', ...around(-1.75, 2.1) },
      { look: 'raccoon/Camper', name: 'Biscuit', emote: 'sit', ...around(-2.55, 2.2) },
      { look: 'bunny/Lilac', name: 'Juniper', ...around(-3.02, 2.9) },
      { look: 'bear/Panda', name: 'Bao', emote: 'sit', ...around(2.2, 2.2) },
      { look: 'otter/River otter', name: 'Pebble', ...around(1.75, 3.1) },
    ],
    me: pose(stage, 1.7, 3.2, PI + 0.16),
    plays: 'fox/Little Red',
    computer: true,
    settings: { interface_size: '150' },
    orbit: { pitch: -0.1, distance: -0.7 },
    view: viewOf(fire, [0, 0, 0], [0, 0, 0]),
    before: [
      cooks(0, 'marshmallow'),
      cooks(3, 'corn'),
      says(3, 1, 'you made it!'),
      says(4, 3, 'save me a marshmallow'),
      says(5, 0, 'this one is for you'),
      emote(6, 2, 'wave'),
      emote(6.2, 4, 'cheer'),
    ],
    waits: 0.8,
    seconds: 0,
  };
}
/** Two at a table of everyone's camp. */
function game(
  table: number,
  looks: [string, string],
  about: { game: GameName; moves: (number | [number, number])[] },
): Film {
  const { land, about: island } = openIsland(null);
  const spot = tablesOn(land.props)[table]!;
  const stage: Stage = { ...spot };
  return {
    size: [2560, 1440],
    island,
    sky: { season: 'summer', hour: 10 },
    guests: looks.map((look, i) => ({ look, emote: 'sit', ...seatAt(spot, i as 0 | 1) })),
    me: beside(stage, stage.rotation, 0, 6),
    view: viewOf(stage, [1.95, 1.5, 0.95], [0, 0.7, 0], { fov: 42 }),
    tables: { [table]: { seats: [0, 1], ...about } },
    waits: 4,
    seconds: 0,
  };
}
const SHOTS: Record<string, () => Film> = {
  evening,
  crowd: () => withoutNods(still(SCENES.crowd!(), 5.2)),
  fishing: () => still(SCENES.fishing!(), 4),
  cooking: () => still(SCENES.cooking!(), 1.2),
  dancing: () => still(SCENES.dancing!(), 1.1),
  hug: () => still(SCENES.hug!(), 3.4),
  aurora: () => still(SCENES.dock!(), 1),
  christmas: () => still(SCENES.christmas!(), 4),
  characters: () => ({
    ...evening(),
    sky: { season: 'spring', hour: 10.5 },
    plays: 'redPanda/Autumn hiker',
    me: pose(openIsland().fire, 1.5, 6, 2.2),
    page: 'character',
    presses: ['Outfit'],
    before: [],
    waits: 6,
    mine: ['open', 'smile'],
  }),
  table: () =>
    game(0, ['fox/Red fox', 'sheep/Cloud'], {
      game: 'chess',
      moves: [
        [12, 28],
        [52, 36],
        [6, 21],
        [57, 42],
        [5, 26],
        [61, 34],
        [11, 19],
      ],
    }),
};
const SAVED = [
  'redPanda/Autumn hiker',
  'cat/Toadstool',
  'bunny/Strawberry',
  'axolotl/Puddle',
  'mouse/Ballerina',
  'dog/Puddles',
  'deer/Ranger',
  'fox/Artist',
];
/** A beat of the tune, in seconds: the trailer is cut on them. */
const BEAT = 60 / 72;
/** The scenes of the trailer, which branding/src/trailer.ts puts together. */
const CLIPS: Record<string, () => Film> = {
  dancing: () => SCENES.dancing!(),
  fishing: () => SCENES.fishing!(),
  cooking: () => SCENES.cooking!(),
  hug: () => SCENES.hug!(),
  // How it begins: walks towards the light of their fire at dusk, and sits down with them on the log
  evening: () => {
    const film = evening();
    const { fire } = openIsland();
    return {
      ...film,
      sky: { season: 'spring', hour: 20.7 },
      me: pose({ ...fire, rotation: fire.rotation + 0.35 }, 0.8, 11.6, PI - 0.075),
      before: film.before!.filter((cue) => 'event' in cue && cue.event.type === 'snack'),
      waits: 3,
      seconds: 7.4,
      cues: [
        emote(2, 2, 'wave'),
        says(2.3, 1, 'you made it!'),
        emote(4.6, 4, 'cheer'),
        says(5, 3, 'save me a marshmallow'),
      ],
      keys: [
        [0, 'W', true],
        [2.65, 'W', false],
        [3.4, 'F', true],
        [3.5, 'F', false],
      ],
      glides: 0,
    };
  },
  characters: () => ({
    ...SHOTS.characters!(),
    seconds: 5,
    glides: 0,
    kept: SAVED,
    presses: ['Outfit', 'Presets'],
    // One after the other, on every beat
    clicks: [1, 2, 3, 4].map((i) => [i * BEAT, `Yours, number ${i + 1}`]),
  }),
  table: () => ({
    ...SHOTS.table!(),
    seconds: 5,
    glides: 0,
    cues: [{ at: 1.5, who: 1, event: { type: 'played', table: 0, move: { from: 51, to: 43 }, until: 2e6 } }],
  }),
  christmas: () => SCENES.christmas!(),
  crowd: () => withoutNods(SCENES.crowd!()),
  aurora: () => ({ ...SCENES.dock!(), seconds: 9 }),
  end: () => ({ ...shelf('main'), seconds: 5, glides: 0 }),
};
for (const [name, film] of Object.entries(CLIPS))
  SCENES[`clip-${name}`] = () => ({ ...film(), size: [1920, 1080], trims: [0, 0], heard: true });
for (const [name, film] of Object.entries(SHOTS)) SCENES[`shot-${name}`] = film;
/** Each island from high above, which are put together afterwards. */
for (const [i, { island, share, turn }] of ISLANDS.entries())
  SCENES[`island-${i}`] = () => {
    const { land, about } = openIsland(island);
    const { x, z, reach } = extentOf(land);
    const [width, height] = [1440, 1080];
    const away = reach / (tan((FLIGHT.fov / 360) * PI) * (width / height)) / share;
    return {
      size: [width, height],
      island: about,
      sky: { season: 'summer', hour: 10.5 },
      guests: [],
      me: { x, z },
      view: {
        around: [x, z],
        away,
        far: away,
        turn: turn + FLIGHT.from,
        by: FLIGHT.by / FLIGHT.seconds,
        up: FLIGHT.up,
        fov: FLIGHT.fov,
      },
      waits: 2.5,
      seconds: FLIGHT.seconds,
      seam: FLIGHT.seam,
    };
  };

/** Which of the characters to start with there are films of, for each animal, and what they do: the newest wear the most. */
const SHOWN = [
  [0, 'wave'],
  [20, '_swings_arms'],
  [21, 'wave'],
  [22, '_looks_out'],
  [23, '_stretches'],
  [24, '_hops'],
  [25, '_hums'],
  [26, '_scratches'],
  [27, '_paws_together'],
  [14, '_draws'],
  [15, 'wave'],
  [17, '_hops'],
] as const;
const CUTOUT = 810;
/** Whoever these are, one after the other at the same spot, cut out. */
const cutOutOf = (cutouts: NonNullable<Film['cutouts']>) => (): Film => {
  const { fire, about } = openIsland();
  // Facing the sun, whichever way the camp looks, and seen a little from the side
  const at = { ...beside(fire, fire.rotation, 9, 0), yaw: 0 };
  const camera = beside(at, 0.32, 3.6);
  return {
    size: [1080, 1260],
    island: about,
    sky: { season: 'summer', hour: 10.5 },
    guests: [{ look: 'cat/Rose', ...at }],
    me: camera,
    view: { floor: [at.x, at.z], from: [camera.x, 0.86, camera.z], to: [at.x, 0.76, at.z], fov: 26 },
    seconds: 4.4,
    glides: 10,
    cutouts,
  };
};
/** Every animal in some of its outfits. */
for (const [kind, names] of Object.entries(PRESETS))
  SCENES[`animal-${kind}`] = cutOutOf(SHOWN.map(([i, does]) => ({ look: `${kind}/${names[i]}`, does })));
/** For the page that isn't there. */
SCENES['nothing-here'] = cutOutOf([{ look: `raccoon/${PRESETS.raccoon![27]}`, does: 'shrug' }]);
/** Works out how see-through each pixel is from a picture before black and one before white. */
async function cutOut(name: string, file: string, { size, seconds, cutouts = [] }: Film) {
  mkdirSync(`${OUT}animals`, { recursive: true });
  const [width, height] = size;
  const length = width * height * 3;
  const count = Math.round(seconds * FPS);
  const read = Bun.spawn(['ffmpeg', '-loglevel', 'error', '-i', file, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], {
    stdout: 'pipe',
  });
  const pairs = inPieces(read.stdout, length * 2);
  const input = ['-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', `${width}x${height}`, '-framerate', String(FPS), '-i'];
  const scale = `scale=${CUTOUT}:-2:flags=lanczos`;
  for (const i of cutouts.keys()) {
    const to = name.startsWith('animal-') ? `${OUT}animals/${name.replace('animal-', '')}-${i}` : `${OUT}${name}`;
    const film = [
      `[0]${scale}:out_color_matrix=bt709:out_range=pc,format=yuva420p,split[seen][all]`,
      '[all]alphaextract[alpha]',
    ].join(';');
    const how = [
      '-c:v:0',
      'libsvtav1',
      '-crf:v:0',
      '38',
      '-preset:v:0',
      '5',
      '-c:v:1',
      'libaom-av1',
      '-crf:v:1',
      '45',
      '-cpu-used:v:1',
      '6',
    ];
    const write = Bun.spawn(
      [
        'ffmpeg',
        '-y',
        '-loglevel',
        'error',
        ...input,
        '-',
        '-filter_complex',
        film,
        '-map',
        '[seen]',
        '-map',
        '[alpha]',
        ...how,
        '-colorspace',
        'bt709',
      ].concat(['-color_primaries', 'bt709', '-color_trc', 'iec61966-2-1', '-color_range', 'pc', `${to}.avif`]),
      { stdin: 'pipe', stderr: 'pipe', env: { ...process.env, SVT_LOG: '1' } },
    );
    for (let k = 0; k < count; k++) {
      const pair = (await pairs.next()).value!;
      const picture = new Uint8Array(width * height * 4);
      for (let from = 0, at = 0; from < length; from += 3, at += 4) {
        const seen = 255 - Math.max(0, pair[length + from + 1]! - pair[from + 1]!);
        if (!seen) continue;
        for (let c = 0; c < 3; c++) picture[at + c] = Math.min(255, (pair[from + c]! * 255) / seen);
        picture[at + 3] = seen;
      }
      write.stdin.write(picture);
      await write.stdin.flush();
      if (k) continue;
      const raw = `${DRAFTS}/${name}.rgba`;
      await Bun.write(raw, picture);
      await convert(...input, raw, '-vf', scale, ...WEBP, `${to}.webp`);
    }
    await write.stdin.end();
    const said = await new Response(write.stderr).text();
    if (said) console.log(said);
    await write.exited;
  }
}
/** What comes in, in pieces of the same length. */
async function* inPieces(stream: ReadableStream<Uint8Array>, length: number) {
  let piece = new Uint8Array(length);
  let has = 0;
  for await (const some of stream)
    for (let from = 0; from < some.length;) {
      const next = some.subarray(from, from + length - has);
      piece.set(next, has);
      has += next.length;
      from += next.length;
      if (has < length) continue;
      yield piece;
      piece = new Uint8Array(length);
      has = 0;
    }
}

/** Runs ffmpeg, and says what went wrong if something did. */
async function convert(...args: string[]) {
  // One of its encoders talks a lot otherwise
  const run = Bun.spawn(['ffmpeg', '-y', '-loglevel', 'error', ...args], {
    env: { ...process.env, SVT_LOG: '1' },
    stderr: 'pipe',
    stdout: 'pipe',
  });
  const [said, out] = await Promise.all([new Response(run.stderr).text(), new Response(run.stdout).bytes()]);
  if (said) console.log(said);
  return out;
}
/** The other encoder makes films of a single picture, which servers don't shrink. */
const WEBP = ['-c:v', 'libwebp', '-quality', '92'];
const toWebp = (input: string[], name: string, width: number, trimmed = '') =>
  convert(
    ...input,
    '-vf',
    `${trimmed}scale=${width}:-2:flags=lanczos`,
    '-frames:v',
    '1',
    ...WEBP,
    `${OUT}${name}.webp`,
  );

/** Half the size for browsers that can read it, and one that all of them can. What `input` calls `film` is what they show. */
async function encode(name: string, input: string[]) {
  const colors = ['-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-color_range', 'tv'];
  const picture = ['-map', '[film]', ...colors, '-movflags', '+faststart', '-an'];
  await convert(...input, ...picture, '-c:v', 'libsvtav1', '-crf', '33', '-preset', '4', `${OUT}${name}.av1.mp4`);
  // Safari takes these for the seasons, and starts them anywhere: without a whole picture each second, it has to go through all before it
  const whole = name.startsWith('hero-') ? ['-g', String(FPS), '-keyint_min', String(FPS), '-sc_threshold', '0'] : [];
  await convert(
    ...input,
    ...picture,
    '-c:v',
    'libx264',
    '-crf',
    '22',
    '-preset',
    'slow',
    ...whole,
    `${OUT}${name}.mp4`,
  );
}
/** Colors the way every browser expects them in a film. */
const looks = (width: number) => `scale=${width}:-2:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv420p`;

/**
 * Puts films together so that each turns into the next one, and the last one into the first. Of each there are `count` pictures and `seam`
 * more, from the one in `froms` on. ffmpeg's own `xfade` shows a picture twice as it begins, and ends too early, which looks like a stutter.
 */
function seamless(froms: number[], count: number, seam: number, width: number, trimmed = '') {
  const part = (from: number, to: number) => `trim=start_frame=${from}:end_frame=${to},setpts=PTS-STARTPTS`;
  const all = froms.flatMap((from, k) => [
    `[${k}:v]${trimmed}${looks(width)},split=3[a${k}][b${k}][c${k}]`,
    `[a${k}]${part(from, from + seam)}[first${k}]`,
    `[b${k}]${part(from + seam, from + count)}[body${k}]`,
    `[c${k}]${part(from + count, from + count + seam)}[last${k}]`,
    `[last${k}][first${(k + 1) % froms.length}]blend=all_expr='A+(B-A)*(N+1)/${seam + 1}'[turn${k}]`,
  ]);
  const order = froms.map((_, k) => `[body${k}][turn${k}]`).join('');
  return [...all, `${order}concat=n=${froms.length * 2},format=yuv420p[film]`].join(';');
}

/** Has the game play a scene, and returns what it has filmed. */
async function shoot(name: string, film: Film) {
  mkdirSync(DRAFTS, { recursive: true });
  const { seconds, seam = SEAM, sky, waits = 1 } = film;
  const { glides = GLIDES } = film;
  const begins = seconds && !film.view.around ? -(glides + seam) : 0;
  const [width, height] = film.size;
  const file = `${DRAFTS}/${name}.${seconds ? 'mkv' : 'png'}`;
  const raw = ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${width}x${height}`, '-framerate', String(FPS), '-i', '-'];
  if (process.env.CUT && (await Bun.file(file).exists())) return file;
  const told = {
    ...film,
    name,
    sky: { weather: 'clear', ...sky },
    waits,
    fps: FPS,
    loop: seconds || 1,
    glides,
    begins,
    // Islands fade into each other instead
    ends: seconds ? Math.round(seconds * FPS) + (begins ? 0 : seam) : 1,
    cues: film.cues?.toSorted((a, b) => a.at - b.at),
    ...(seconds
      ? { ffmpeg: ['-y', '-loglevel', 'error', ...raw, '-c:v', 'libx264rgb', '-qp', '0', '-preset', 'ultrafast', file] }
      : { picture: file }),
  };
  await Bun.write(`${DRAFTS}/${name}.json`, JSON.stringify(told));
  rmSync(file, { force: true });
  const own = `${DRAFTS}/${name}-user`;
  const run = Bun.spawn(
    [
      `${ROOT}tools/hidden.sh`,
      GODOT,
      '--display-driver',
      'wayland',
      '--audio-driver',
      'Dummy',
      '--path',
      '.',
      '--fixed-fps',
      '60',
    ].concat(film.heard ? ['--write-movie', `${DRAFTS}/${name}.avi`] : [], [
      '--resolution',
      `${width}x${height}`,
      '--script',
      'tools/film/film.gd',
    ]),
    {
      cwd: ROOT,
      env: { ...process.env, FILM: `${DRAFTS}/${name}.json`, XDG_DATA_HOME: own, HIDDEN_SIZE: `${width} ${height}` },
      stdout: 'pipe',
      stderr: 'pipe',
    },
  );
  const said = await new Response(run.stdout).text();
  const wrong = said.split('\n').filter((line) => /ERROR|Never came|^SIZE/.test(line));
  if (wrong.length) console.log(name, wrong.slice(0, 12).join('\n'));
  if (film.heard) {
    // It has been listening since the program started
    const since = Number(/^BEGINS (\d+)/m.exec(said)?.[1]) / 60;
    await convert('-ss', String(since), '-i', `${DRAFTS}/${name}.avi`, '-vn', '-ar', '48000', `${DRAFTS}/${name}.wav`);
    rmSync(`${DRAFTS}/${name}.avi`);
  }
  if (!(await Bun.file(file).exists())) throw new Error(`Nothing was filmed of ${name}:\n${said.slice(-3000)}`);
  return file;
}
async function make(name: string) {
  const film = SCENES[name]!();
  const file = await shoot(name, film);
  const width = film.width ?? film.size[0];
  if (film.cutouts) return cutOut(name, file, film);
  if (!film.seconds) return toWebp(['-i', file], name, width);
  if (name.startsWith('island-') || film.heard) return;
  const seam = film.seam ?? SEAM;
  const start = GLIDES + seam;
  const end = start + Math.round(film.seconds * FPS);
  const [top, bottom] = film.trims ?? [0, 0];
  const trimmed = `crop=iw:ih-${top + bottom}:0:${top},`;
  const whole = seamless([start - seam], end - start, seam, width, trimmed);
  await encode(name, ['-i', file, '-filter_complex', whole]);
  if (film.narrow) {
    const { share, width: least } = film.narrow;
    const cut = `[film]crop=iw*${share}:ih:(iw-ow)*${FACES}:0,scale=${least}:-2:flags=lanczos[film]`;
    await encode(`${name}-narrow`, ['-i', file, '-filter_complex', `${whole};${cut}`]);
  }
  if (name in FILMS)
    await encode(`${name}-small`, [
      '-i',
      file,
      '-filter_complex',
      seamless([start - seam], end - start, seam, SMALL, trimmed),
    ]);
  // What's there before it plays is where it begins
  await toWebp(['-ss', String(start / FPS), '-i', file], name, width, trimmed);
  console.log(name, `${((end - start) / FPS).toFixed(1)} s`);
}
async function joinIslands() {
  const [count, seam] = [FLIGHT.seconds * FPS, FLIGHT.seam];
  const total = ISLANDS.length * count;
  const inputs = ISLANDS.flatMap((_, k) => ['-i', `${DRAFTS}/island-${k}.mkv`]);
  const froms = ISLANDS.map(() => 0);
  await encode('islands', [...inputs, '-filter_complex', seamless(froms, count, seam, 1440)]);
  await encode('islands-small', [...inputs, '-filter_complex', seamless(froms, count, seam, SMALL)]);
  await toWebp(['-ss', String(seam / FPS), '-i', `${DRAFTS}/island-0.mkv`], 'islands', 1440);
  console.log('islands', `${(total / FPS).toFixed(1)} s`);
}

/** What can be asked for: each scene, and the ones that belong together only as a whole. The
 * pictures of links to the website are made out of the others. */
const ALL = [...Object.keys(SCENES).filter((name) => !/^(island|animal)-/.test(name)), 'islands', 'animals', 'share'];
/** How many are filmed at the same time, as each takes a few GB of memory, and how long one may take before something is wrong, in ms. */
const AT_ONCE = 2;
const PATIENCE = 180_000;

/** Each in a program of its own. Returns those that didn't work out, not even the second time. */
async function makeAll(names: string[]) {
  const left = [...names];
  const failed: string[] = [];
  const work = async () => {
    for (let name = left.shift(); name; name = left.shift()) {
      const film = () =>
        Bun.spawn(['bun', import.meta.path, name!], { stdout: 'inherit', stderr: 'inherit', timeout: PATIENCE }).exited;
      if ((await film()) !== 0 && (await film()) !== 0) failed.push(name);
    }
  };
  await Promise.all(Array.from({ length: AT_ONCE }, work));
  return failed;
}

const wanted = [
  ...new Set(
    process.argv.slice(2).flatMap((one) => {
      if (one === 'all') return ALL;
      return ALL.includes(one) || one in SCENES ? one : ALL.filter((name) => name.startsWith(`${one}-`));
    }),
  ),
];
if (!wanted.length) {
  console.log(`bun run films all, or some of these, or only how they begin: hero, page-help\n\n${ALL.join('\n')}`);
  process.exit(process.argv.length > 2 ? 1 : 0);
}
mkdirSync(OUT, { recursive: true });
const scenes = wanted.flatMap((one) => {
  if (one === 'share') return [];
  if (one === 'islands') return ISLANDS.map((_, k) => `island-${k}`);
  return one === 'animals' ? Object.keys(PRESETS).map((kind) => `animal-${kind}`) : one;
});
if (scenes.length === 1) await make(scenes[0]!);
else if (scenes.length) {
  const failed = await makeAll(scenes);
  if (failed.length) {
    console.error(`These didn't work out: ${failed.join(' ')}`);
    process.exit(1);
  }
}
if (wanted.includes('animals')) {
  const names = Object.entries(PRESETS).map(([kind, all]) => [kind, SHOWN.map(([i]) => all[i])]);
  await Bun.write(
    new URL('../../../web/src/lib/outfits.json', import.meta.url),
    `${JSON.stringify(Object.fromEntries(names), null, 2)}\n`,
  );
}
if (wanted.includes('islands')) await joinIslands();
if (wanted.includes('share') && !process.env.PICTURES)
  for (const one of ['share', 'status'])
    await Bun.$`bun ${new URL(`../../../../branding/src/${one}.ts`, import.meta.url).pathname}`;
// They take a lot of room. Islands are still needed until all of them are there.
if (!process.env.KEEP && !process.env.CUT)
  for (const name of scenes)
    if (wanted.includes('islands') || !name.startsWith('island-'))
      for (const end of ['.mkv', '.json', '.rgba', '-user'])
        rmSync(`${DRAFTS}/${name}${end}`, { recursive: true, force: true });
