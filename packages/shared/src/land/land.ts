import { GAMES } from '../games';
import { atan2, cos, exp, hypot, sin } from '../math/exact';
import { Grids } from '../math/grids';
import { makeNoise, type Noise } from '../math/noise';
import { Outline } from '../math/outline';
import { between, createRandom } from '../math/random';
import { TABLE_ROOM, TABLES } from '../play/tables';
import { makeCharacter, makeCoast, type Character, type Plan, type Round } from './coast';
import { BRIDGE, deckTop, DOCK, DOCK_LENGTHS, postsAlong, type Deck } from './deck';
import { Field } from './field';
import { HANGOUTS, type Hangout, type HangoutKind } from './hangouts';
import { beside, seenFrom, smoothstep, type Board, type Point, type Prop, type PropKind } from './props';
import { makeRiver, type River } from './river';
import { ROCKS } from './rock';
import { SHELTER_KINDS, shelterKind, SHELTERS, type Shelter, type ShelterKind } from './shelters';
import {
  BIRCHES,
  SPOT_KINDS,
  SPOT_PLACES,
  SPOTS_APART,
  SPRING,
  STANDS,
  STONES,
  type Spot,
  type SpotKind,
} from './spots';
import { smoothed, STRIDE, Trails } from './trails';

/**
 * Islands as plain numbers, made out of a seed: the client builds its models from this and walks on it, and the
 * server checks positions against it. One unit is one metre, y is up, and the sea is at y = 0. The campfire is always
 * in the middle.
 */

/** How big an island can be. The one where everyone meets is a huge one. */
export const ISLAND_SIZES = ['small', 'medium', 'large', 'huge'] as const;
export type IslandSize = (typeof ISLAND_SIZES)[number];
export const isIslandSize = (value: unknown): value is IslandSize => ISLAND_SIZES.includes(value as IslandSize);
/** What it takes to make an island. */
export interface LandSeed {
  size: IslandSize;
  seed: number;
}
/** How many different islands there are of each size. */
export const LAND_SEEDS = 2 ** 32;
/** Everyone's island, the only one with tables to play at. */
export const HUB: LandSeed = { size: 'huge', seed: 153 };
export const isLandSeed = (value: unknown): value is number =>
  Number.isInteger(value) && (value as number) >= 0 && (value as number) < LAND_SEEDS;

const PLANS: Record<IslandSize, Plan> = {
  small: {
    half: 104,
    area: 7500,
    core: 21,
    arms: [2, 3],
    level: [10, 18],
    river: [18.5, 25],
    hills: [2, 4],
    docks: 1,
    harbor: false,
    bridges: 1,
    clearing: 6.6,
    wider: 1,
    spawn: 5,
    signs: 9.5,
    seats: null,
    hangouts: [],
    spots: 1,
    roofs: { fire: 1, unique: false },
  },
  medium: {
    half: 120,
    area: 12_500,
    core: 23,
    arms: [2, 4],
    level: [10, 19],
    river: [18.5, 27],
    hills: [4, 7],
    docks: 1,
    harbor: false,
    bridges: 2,
    clearing: 6.6,
    wider: 1,
    spawn: 5,
    signs: 9.5,
    seats: null,
    hangouts: [],
    spots: 2,
    roofs: { fire: 1, unique: false },
  },
  large: {
    half: 136,
    area: 18_500,
    core: 28,
    arms: [3, 4],
    level: [14.5, 24.5],
    river: [25, 34.5],
    hills: [5, 8],
    docks: 2,
    harbor: true,
    bridges: 2,
    clearing: 9.2,
    wider: 1.35,
    spawn: 7,
    signs: 12,
    seats: { count: 7, away: 6 },
    hangouts: ['lookout', 'cove', 'grove'],
    spots: 3,
    roofs: { fire: 1, unique: true },
  },
  huge: {
    half: 152,
    area: 25_000,
    core: 33,
    arms: [3, 5],
    level: [19, 30],
    river: [32, 42],
    hills: [6, 10],
    docks: 3,
    harbor: true,
    bridges: 3,
    clearing: 12.5,
    wider: 1.75,
    spawn: 9,
    signs: 15,
    seats: { count: 9, away: 6.6 },
    hangouts: ['lookout', 'cove', 'grove', 'meadow'],
    spots: 5,
    roofs: { fire: 2, unique: true },
  },
};

/** Half the width of the square that holds the largest islands. */
export const WIDEST = Math.max(...Object.values(PLANS).map(({ half }) => half));

/** How deep players can wade: up to their chin. Further out it goes down steeply. */
export const WADE_DEPTH = 0.62;
/** The shallows: down to here the beach just goes on, and then it levels off until it's almost `WADE_DEPTH` deep. */
export const SHALLOWS = { beach: 0.35, floor: 0.6 };
/** Where they end, as how deep the beach would be there if it went on, and where the seabed is reached again. */
const DROP = { from: 1.6, to: 2.4 };
/** The seabed stops here. */
export const SEABED = -4;
/** Nobody gets further out from the island than this, in metres, whose bays all count as a part of it. */
export const SEA_REACH = 40;
/** Whoever goes along the edge of that stays so far within it, in metres: where they are is sent with less precision. */
const JUST_WITHIN = 0.01;
/** How far outside of that the buoys float, in metres. */
const BUOYS = 0.7;
/** The ground is this high where there are no hills. */
const LEVEL = 1.6;
/** Around the middle of a bridge the ground is as high as its ends, up to where it's as usual, in metres. */
const CROSSING = { inner: 6.5, outer: 12 };
/** No trees or rocks stand where this much of a spot belongs to that beach. */
const STRAND_BARE = 0.4;
/**
 * The beach a way leads to is flat and full of sand, all of it up to `inner` metres away and none past `outer`, with
 * edges that waver by up to `uneven`. It rises from `low` by the water by `slope` for every metre, up to `high`.
 */
const STRAND = { inner: 8, outer: 17, uneven: 9, lumps: 6, low: 0.3, slope: 0.04, high: 0.74 };
/** Where the beach begins and where the seabed does, in metres from the coast. Some beaches are narrower than others. */
const BEACH = { wide: 12, narrow: 6, out: 13 };

export const CAMPFIRE: Point = { x: 0, z: 0 };

/** Where things stand at a camp, as seen from the fire when looking along the path to the dock, which is +z. */
export const SPOTS = {
  tents: [
    { x: -6.8, z: -5.4, rotation: 0.9 },
    { x: 6.6, z: -5.8, rotation: -0.85 },
  ],
  logs: [
    { x: -3.1, z: 0.35, radius: 0.75, rotation: Math.PI / 2 + 0.16, scale: 1 },
    { x: 3, z: 0.75, radius: 0.7, rotation: Math.PI / 2 - 0.24, scale: 0.92 },
    { x: 0.2, z: -3.2, radius: 0.82, rotation: 0.08, scale: 1.1 },
  ],
  snowman: { x: -4.9, z: 2.7 },
  tree: { x: 0.15, z: -7 },
  canes: [
    { x: -6.7, z: -0.3 },
    { x: -4.7, z: 5 },
    { x: 4.7, z: 5 },
    { x: 6.7, z: -0.2 },
  ],
} as const;

/** Where the ground below a log counts, along it and beside it, and how far it lies in there, in metres. It's at `most` this much on slopes, and only so `low` for those who come from further up, or they'd just walk over it. */
const BEDDED = { half: 0.85, side: 0.12, sunk: 0.05, most: 0.14, beyond: 0.55, low: 0.2 };

/**
 * Roofs against the rain: how far the middle of one is at least from the clearing or the spot it belongs to, and how much
 * further away it can be, or where there's no room at `most`, from other ones, from ways, from bridges and from other things. The ground below one is at least
 * `low`, and not more uneven than `level`. All in metres.
 *
 * By the fire all spots are compared, in so many `steps` around it: more than a `gap` of so many metres to both sides
 * isn't any nicer, and `behind` the tents is where the cosine of the turn away from the dock is lower.
 */
const ROOFS = {
  near: 3.4,
  further: 7,
  most: 14,
  apart: 16,
  way: 2.7,
  bridge: 7,
  things: 2.5,
  low: 0.45,
  level: 0.17,
  steps: 72,
  gap: 5,
  behind: -0.45,
};
/**
 * The ground around shelters: how far below them it is, for all of their step to show, how far it's level past that,
 * which has to be more than one of the squares it's made of, and how far it takes to be as before, in metres.
 */
const LEVEL_AROUND = { below: 0.07, margin: 0.75, slope: 1.25 };
/** Which ones there are around the fires, and where the ways lead: one of those, or else a hut. */
const ROOFS_BY: Record<'fire' | Exclude<Goals['to'], SpotKind>, readonly ShelterKind[]> = {
  fire: ['hut', 'round', 'long'],
  dock: ['mushroom', 'hut', 'boat', 'round'],
  beach: ['boat', 'round'],
  cove: ['boat', 'hut'],
  lookout: ['round', 'hut'],
  meadow: ['mushroom', 'long'],
  clearing: ['mushroom', 'round'],
  // There are tents in the woods
  grove: [],
  isle: [],
};

const isRoofed = (to: Goal): to is Exclude<Goal, SpotKind> => to in ROOFS_BY;

/** Half the width of the ways, in metres. */
const WAY = { main: 1.4, trail: 1 };
/**
 * How far from straight and round the edges of bare ground are, in metres, and how wide the waves of that are. Ways
 * bend, and get wider and narrower. Clearings are uneven by a `share` of their size, with more of that on the outside.
 */
const UNEVEN = { bend: 1.7, bends: 6.5, width: 0.9, widths: 3.2, share: 0.42, inside: 0.36, lumps: 4.6 };
/** Right around a clearing, up to `wide` metres from it, walking is so much `harder`, for ways to lead straight out of it. */
const LEAVING = { wide: 5, harder: 2.5 };
/**
 * Ways share where they lead the same way: walking on one that's there already is easier by one of these, but with every
 * other that goes along there it's less so, or most of them would leave the camp as one and split up again and again. Up
 * to `wide` metres beside one it's up to so much `harder`, as nobody needs two next to each other. Closer to the camp
 * that's less far, `spread` of the way there but `least` metres, for them to leave it in all directions.
 */
const SHARED = { by: [0.35, 0.6, 1.6, 2.6], wide: 14, harder: 4, spread: 0.6, least: 7 };
/** Where ways and clearings meet, their edges run into each other over this many metres. */
const MEETS = 1.6;
/**
 * Signs stand where ways leave the camp and where they fork. Ways that begin closer than `apart` leave as one, and those
 * that are still `close` are a fork right at the camp. They have forked once they are `split`. The sign is `between` them
 * then, or so far `aside`, a little `before` that. There's no other at the camp if this one is closer than `next`. Nobody
 * needs one if everything it could name is within `sight`. All in metres.
 */
const SIGN = {
  aside: 2.5,
  apart: 4,
  close: 10,
  split: 3.2,
  between: [4, 5, 6, 7, 8, 10, 12],
  before: [2, 4, 0, 6],
  next: 13,
  sight: 18,
};
/** Whoever turns less than this at a fork goes straight ahead, in radians. How far that looks back and ahead, in metres. */
const FORK = { straight: 0.4, back: 5, ahead: 7 };

/** How far branches reach, in metres, for a tree that isn't scaled. */
const BRANCHES: Partial<Record<PropKind, number>> = { pine: 1.35, oak: 2.1, birch: 1.05 };
/** How many grow on 100 square metres of land. */
const DENSITY = { oak: 0.3, pine: 2.4, rock: 0.26, youngPine: 0.55, youngOak: 0.08 };
/** Young trees: how big they are, and how much more room they have, for everyone to get around them. */
const YOUNG = { pine: [0.38, 0.66], oak: [0.5, 0.75], room: 0.2, inWoods: 0.12 } as const;
/** How big a tree still gets out at the edge of its wood, next to one in the middle of it. */
const AT_EDGE = { pine: 0.55, birch: 0.6 };
/** How wide a trunk is, in metres, for a tree that isn't scaled. The branches of a small pine are too low to walk below. */
const trunkOf = (kind: PropKind, size: number) =>
  size * (kind === 'pine' ? 0.9 - 0.45 * smoothstep(0.6, 0.95, size) : 0.45);
/** Moves where the woods begin: more of the island is one, or less of it. */
const WOODED: Record<Character['woods'], number> = { few: 0.6, some: 0, many: -0.55 };
/** How many more hills there are than usual, how high all but the first one are, and how high that one is, in metres. */
const HILLY: Record<Character['hills'], { times: number; height: [number, number]; first: [number, number] }> = {
  few: { times: 0.2, height: [1, 2.2], first: [5.2, 6.4] },
  some: { times: 1, height: [1.4, 4.6], first: [5.2, 7.6] },
  many: { times: 1.7, height: [2.4, 5.6], first: [7, 8.6] },
};

/**
 * Whatever stands at the camp makes room for the ways, by going around the fire in steps of `turn` radians. It takes up
 * that many metres around its middle, and ropes and branches a little more.
 */
const ASIDE = { turn: 0.05, tries: 100 };
const TAKES = { tent: 3, tree: 1.6, small: 0.6 };

/** Where a way leads. */
export type Goal = 'dock' | 'lookout' | 'beach' | 'clearing' | HangoutKind | SpotKind;
export const GOAL_NAMES: Record<Goal, string> = {
  dock: 'Dock',
  lookout: 'Lookout',
  beach: 'Beach',
  clearing: 'Clearing',
  grove: 'Grove',
  meadow: 'Meadow',
  cove: 'Cove',
  isle: 'Isle',
  oldTree: 'Old tree',
  stones: 'Stone circle',
  spring: 'Hot spring',
  flowers: 'Flower field',
  birches: 'Birch wood',
  wreck: 'Wreck',
  lighthouse: 'Lighthouse',
};

export interface Way {
  to: Goal;
  spots: readonly Point[];
  /** Half its width. */
  half: number;
}

interface Hill extends Point {
  height: number;
  spread: number;
}

/** A spot that something needs room at, `radius` metres around it. */
interface Taken extends Point {
  radius: number;
}

interface Goals {
  to: Goal;
  at: Point;
  after: Point[];
  dock?: Deck;
  turn: number;
}

/**
 * A dock ends where the sea is `deep`, or up to `beyond` metres further out. A big one has nothing in front of it so many
 * metres out, or `clear` metres around there.
 */
const PIER = { deep: 2.2, beyond: 2.5, open: [18, 26, 36, 48, 60], clear: 7 } as const;

/** Docks are at least this much of a turn around the camp apart, with land between them that goes so many metres inland. */
const SIDES = (100 / 180) * Math.PI;
const INLAND = 6;

/** Where smaller camps can be: how far from the big one, and from water, in metres, and how many spots to look at. */
const AWAY = { least: 38, most: 125, river: 12, tries: 6000 };
/**
 * How far apart they are, and from wherever else ways lead, and how much the ground there goes up and down, in metres:
 * less and less of a good place, until there's one. `like` is how much it has to be one in the woods, or out of them.
 */
const PLACES = [
  { apart: 36, level: 0.7, like: 0.8 },
  { apart: 28, level: 0.9, like: 0.7 },
  { apart: 24, level: 1.2, like: 0.6 },
  { apart: 18, level: 1.6, like: 0.5 },
] as const;
/** Everything at one is closer to its fire than this, and no way leads through there, or that close to one of its tents. */
const ROOM = { reach: 7.5, way: 5, tent: 5 };
/** A fire on the beach is this high above the sea, with nothing around it lower than `least`, and there is water this far out from it, in metres. */
const SHORE = { low: 0.45, high: 0.95, least: 0.05, slope: 0.5, reach: 4, water: [12, 18, 26, 34] } as const;

/**
 * The other places are as far from everything else as they can be, but at least `apart` from it, and so far from the
 * river, in metres. `far` is how much each metre from the camp counts next to that.
 */
const FINDS = { apart: 17, river: 9, least: 26, tries: 2500, far: 0.12 };
/** On an isle: how far its fire and the other place are from its middle, and how far it's level and up to where it's as usual, in metres. */
const APART = { fire: 4.4, place: 4.8, inner: 8, outer: 12, height: 1.15 };
/** What is made level gets as high as the ground around it this much further out, in metres. */
const LEVELED = 3.5;

/** How often to look for a better island, and how much of its land has to be in one piece. */
const ATTEMPTS = 24;
const WHOLE = 0.9;

/** How deep holes in the shallows are at most, in metres. */
const FILLED = 0.6;

/** How wide the squares are that things are sorted into, to find those close to a spot. */
const NEARBY = 4;
const NOTHING: readonly Prop[] = [];

const flatDistance = (a: Point, b: Point) => hypot(a.x - b.x, a.z - b.z);

/** A way to somewhere, as a spot for every metre. */
interface Route {
  to: Goal;
  steps: readonly Point[];
  /** Those that are behind already. */
  past: readonly Point[];
}
/** The rest of a way, after so many metres. */
const onwards = ({ to, steps, past }: Route, after: number): Route => ({
  to,
  steps: steps.slice(after),
  past: [...past, ...steps.slice(0, after)],
});

/** Ways that go on from a sign together, and where to. */
interface Branch {
  way: Board['way'];
  group: Route[];
}

/** The same way with a spot for every metre. */
function evenly(spots: readonly Point[]) {
  const steps: Point[] = [];
  let owed = 0;
  spots.forEach((to, i) => {
    const from = spots[i - 1];
    if (!from) return;
    const long = flatDistance(from, to);
    for (; owed < long; owed++)
      steps.push({ x: from.x + ((to.x - from.x) * owed) / long, z: from.z + ((to.z - from.z) * owed) / long });
    owed -= long;
  });
  return steps;
}

/** A way that comes to another one is that one up to there, or the two would only go around something and meet again. */
function joined(way: Point[], others: readonly (readonly Point[])[]) {
  for (let i = way.length - 1; i >= 0; i--) {
    const spot = way[i];
    for (const other of others) {
      const at = other.findIndex((one) => one.x === spot?.x && one.z === spot.z);
      if (at >= 0) return [...other.slice(0, at), ...way.slice(i)];
    }
  }
  return way;
}

/** Those that are no more than `apart` from each other after so many metres. */
function grouped(routes: readonly Route[], after: number, apart: number) {
  const groups: Route[][] = [];
  for (const route of routes) {
    const at = route.steps[after];
    if (!at) continue;
    const group = groups.find((all) => all.some(({ steps }) => flatDistance(steps[after] ?? CAMPFIRE, at) < apart));
    if (group) group.push(route);
    else groups.push([route]);
  }
  return groups;
}

/** After how many metres the first one of some ways isn't where all the others are anymore, or where it ends. */
function forkOf([first, ...others]: readonly Route[]) {
  const steps = first?.steps ?? [];
  const at = steps.findIndex((spot, i) =>
    others.some((other) => {
      const near = other.steps.slice(Math.max(0, i - 6), i + 7);
      return !near.length || Math.min(...near.map((one) => flatDistance(one, spot))) > SIGN.split;
    }),
  );
  return at < 0 ? steps.length : at;
}

export class Land {
  readonly size: IslandSize;
  readonly seed: number;
  /** Half the width of the square that holds the whole island and its shallows. */
  readonly half: number;
  readonly spawn: Point;
  /** Which way the camp looks: along the path to the dock. */
  readonly heading: number;
  readonly river: River | null;
  readonly decks: readonly Deck[];
  readonly ways: readonly Way[];
  /** Where the floaties hang, one by each dock, and one on the isle. */
  readonly racks: readonly Prop[];
  /** Smaller places to be, each with a fire. */
  readonly hangouts: readonly Hangout[];
  /** Places that are something special. */
  readonly spots: readonly Spot[];
  /** The hot springs among them, and how high their water is. */
  readonly springs: readonly (Point & { water: number })[];
  /** What the island looks like as a whole. */
  readonly character: Character;
  /** All campfires there are, the one in the middle first. */
  readonly fires: readonly Point[];
  /** Everything that always stands there. */
  readonly props: readonly Prop[];

  /** Where the snowman, the tree and the candy canes stand when it's time for them. */
  readonly winter: { snowman: Point; tree: Point; canes: readonly Point[] };

  /** Where the tents of the camp in the middle stand, beside the ways. */
  private tents: readonly (Point & { rotation: number })[];
  private plan: Plan;
  private hills: Hill[] = [];
  /** The middles of the bridges. */
  private crossings: Point[] = [];
  private coast: Field;
  private beach: Field;
  private terrain: Field;
  private trodden: Field;
  private bare: Field;
  /** Squares of `STRIDE` with land in them, for finding spots on it. */
  private squares: Point[] = [];
  private outline: Outline;
  /** From where on land people get to the camp. */
  private reach: Trails;
  private nearby = new Map<number, Prop[]>();
  /** Where the beach is that a way leads to. */
  private strand: Point | null = null;
  private strandNoise: Noise;
  /** What is made level, and how high it is there. */
  private leveled: { x: number; z: number; inner: number; outer: number; height: number }[] = [];
  /** Moves the pattern of woods and meadows. */
  private shift: Point;
  /** Only while it's made, as it doesn't need all of them later. */
  private grids: Grids | undefined;

  constructor({ size, seed }: LandSeed, grids = new Grids()) {
    this.grids = grids;
    this.size = size;
    this.seed = seed;
    const plan = (this.plan = PLANS[size]);
    this.half = plan.half;
    // Every part has its own numbers, so that a change to one doesn't turn all the others upside down
    const randomFor = (part: number) => createRandom(Math.imul(seed ^ Math.imul(part, 0x9e3779b9), 0x85ebca6b));

    this.strandNoise = makeNoise(seed + 3);
    const shift = randomFor(1);
    this.shift = { x: between(shift, -500, 500), z: between(shift, -500, 500) };
    // Until there's one with a river and a place for a bridge, and without a big piece of it far off
    this.character = makeCharacter(randomFor(10));
    let [coast, isle, river, bridges] = this.draw(randomFor(2), randomFor(3), randomFor(4));
    for (let attempt = 1; attempt < ATTEMPTS && !(river && bridges.length && isWhole(coast, isle, plan)); attempt++) {
      const part = 100 + attempt * 10;
      [coast, isle, river, bridges] = this.draw(randomFor(part), randomFor(part + 1), randomFor(part + 2));
    }
    this.coast = coast;
    this.river = river;
    this.beach = new Field(plan.half, (x, z) => this.rawBeach(x, z), grids);
    this.terrain = this.makeTerrain();
    this.crossings = bridges.map((bridge) => beside(bridge, bridge.rotation, bridge.length / 2));
    this.hills = this.placeHills(randomFor(5));

    // How people get around decides where everything goes
    const links = bridges.map(({ x, z, rotation, length }) => {
      const ends = [-1.8, length + 1.8].map((along) => beside({ x, z }, rotation, along));
      return [ends[0] ?? { x, z }, ends[1] ?? { x, z }] as const;
    });
    const rough = new Trails(plan.half, [CAMPFIRE], this.effort, links, seed, grids);
    const goals = this.placeGoals(randomFor(6), rough);
    this.hangouts = this.placeHangouts(randomFor(8), rough, goals);
    const apart = isle && this.settle(randomFor(11), isle);
    if (apart) this.hangouts = [...this.hangouts, apart.hangout];
    this.spots = [...this.placeSpots(randomFor(12), rough, goals, apart?.spot.kind), ...(apart ? [apart.spot] : [])];
    this.fires = [CAMPFIRE, ...this.hangouts];
    const [first] = goals;
    const out = first && rough.wayTo(first.at).find((spot) => hypot(spot.x, spot.z) > plan.level[0]);
    this.heading = out ? atan2(out.x, out.z) : 0;
    this.spawn = beside(CAMPFIRE, this.heading, plan.spawn);

    const edge = plan.clearing;
    const starts = Array.from({ length: 24 }, (_, i) => beside(CAMPFIRE, (i / 24) * Math.PI * 2, edge));
    // How far squares are from the ways there are so far, in metres
    const beaten = new Map<number, number>();
    // And how many of them go through each
    const used = new Map<number, number>();
    const squareAt = (x: number, z: number) =>
      Math.round((x + plan.half) / STRIDE) * 1024 + Math.round((z + plan.half) / STRIDE);
    const tread = (way: readonly Point[]) => {
      for (const { x, z } of way) {
        used.set(squareAt(x, z), (used.get(squareAt(x, z)) ?? 0) + 1);
        for (let dx = -SHARED.wide; dx <= SHARED.wide; dx += STRIDE) {
          for (let dz = -SHARED.wide; dz <= SHARED.wide; dz += STRIDE) {
            const square = squareAt(x + dx, z + dz);
            beaten.set(square, Math.min(beaten.get(square) ?? Infinity, hypot(dx, dz)));
          }
        }
      }
    };
    const tents = this.hangouts.flatMap((camp) =>
      HANGOUTS[camp.kind].furniture
        .filter(({ kind }) => kind === 'tent')
        .map((tent) => beside(camp, camp.heading, tent.z, tent.x)),
    );
    const cost = (x: number, z: number) => {
      if (hypot(x, z) < edge - 1) return null;
      if (this.hangouts.some((one) => one.kind !== 'lookout' && flatDistance(one, { x, z }) < ROOM.way)) return null;
      if (this.spots.some((one) => hypot(one.x - x, one.z - z) < SPOT_PLACES[one.kind].way)) return null;
      if (tents.some((tent) => flatDistance(tent, { x, z }) < ROOM.tent)) return null;
      const effort = this.effort(x, z);
      if (effort === null) return null;
      const square = squareAt(x, z);
      const others = used.get(square) ?? 0;
      const wide = Math.min(SHARED.wide, Math.max(SHARED.least, (hypot(x, z) - edge) * SHARED.spread));
      const near = Math.max(0, 1 - (beaten.get(square) ?? Infinity) / wide);
      const beside = others ? (SHARED.by[others - 1] ?? SHARED.by.at(-1) ?? 1) : 1 + near * (SHARED.harder - 1);
      return effort * beside * (hypot(x, z) < edge + LEAVING.wide ? LEAVING.harder : 1);
    };
    // The closest ones first, for others to go on from there
    const found = new Map<Goals, Point[]>();
    for (const goal of goals.toSorted((a, b) => rough.lengthTo(a.at) - rough.lengthTo(b.at))) {
      const way = joined(new Trails(plan.half, starts, cost, links, seed + 1, grids).wayTo(goal.at), [
        ...found.values(),
      ]);
      if (way.length < 2) continue;
      found.set(goal, way);
      tread(way);
    }
    this.ways = goals.flatMap((goal): Way[] => {
      const { to, at, after } = goal;
      const way = found.get(goal);
      if (!way) return [];
      return [{ to, spots: smoothed([...way.slice(0, -1), at, ...after]), half: to === 'dock' ? WAY.main : WAY.trail }];
    });
    // Only bridges that a way leads across, or people would wonder about the others
    const crossed = bridges.filter((_, i) => {
      const middle = this.crossings[i];
      return middle && this.ways.some(({ spots }) => distanceTo(spots, middle) < 1.2);
    });
    const docks = goals.flatMap(({ dock }) => (dock ? [dock] : []));
    this.decks = [...docks, ...crossed];
    this.crossings = crossed.map((bridge) => beside(bridge, bridge.rotation, bridge.length / 2));
    const strand = goals.find(({ to }) => to === 'beach');
    if (strand) this.strand = strand.at;
    this.springs = this.spots
      .filter(({ kind }) => kind === 'spring')
      .map(({ x, z }) => ({ x, z, water: this.levelOf({ x, z }) - SPRING.below }));
    if (strand || crossed.length < bridges.length || this.leveled.length) {
      // With the beach, and with gentle banks again where there's no bridge. The rest of it is as it was.
      const before = this.beach;
      const gone = bridges
        .filter((bridge) => !crossed.includes(bridge))
        .map((bridge) => ({ ...beside(bridge, bridge.rotation, bridge.length / 2), reach: CROSSING.outer }));
      const changed = [
        ...gone,
        ...(strand ? [{ ...strand.at, reach: STRAND.outer + STRAND.uneven }] : []),
        ...this.leveled.map(({ x, z, outer }) => ({ x, z, reach: outer })),
      ];
      const isChanged = (x: number, z: number) => changed.some((spot) => hypot(spot.x - x, spot.z - z) <= spot.reach);
      this.beach = new Field(plan.half, (x, z) => (isChanged(x, z) ? this.rawBeach(x, z) : before.get(x, z)), grids);
      this.terrain = this.makeTerrain();
    }
    this.trodden = new Field(
      plan.half,
      (x, z) => Math.min(...this.ways.map(({ spots, half }) => distanceTo(spots, { x, z }) - half), 20),
      grids,
    );

    this.bare = new Field(plan.half, this.unevenBare(makeNoise(seed + 2)), grids);
    // The ways are where they lead somewhere, and what stands around the fire goes between them
    const placed: Taken[] = [];
    const settle = (spot: Point, radius: number) => {
      const at = this.offWays(this.atCamp(spot), radius, placed);
      placed.push({ x: at.x, z: at.z, radius });
      return at;
    };
    this.tents = SPOTS.tents.map((tent) => {
      const { x, z, turned } = settle(tent, TAKES.tent);
      return { x, z, rotation: this.heading + tent.rotation + turned };
    });
    const tree = settle(SPOTS.tree, TAKES.tree);
    const [snowman = CAMPFIRE, ...canes] = [SPOTS.snowman, ...SPOTS.canes].map((spot) => settle(spot, TAKES.small));
    this.winter = { snowman, tree, canes };

    for (let x = -plan.half; x < plan.half; x += STRIDE) {
      for (let z = -plan.half; z < plan.half; z += STRIDE)
        if (this.terrainHeight(x, z) > -0.1) this.squares.push({ x, z });
    }
    this.outline = new Outline(this.squares);
    this.reach = new Trails(plan.half, [CAMPFIRE], (x, z) => (this.isDeep(x, z) ? null : 1), [], seed, grids);
    this.racks = docks.map((dock) => {
      const at = beside(dock, dock.rotation, -0.6, 3.2);
      return this.place('rack', at, 0.4, dock.rotation - 0.75);
    });
    // Whoever swam to the isle needs one to get back
    if (isle) {
      const home = atan2(-isle.x, -isle.z);
      let out = isle.radius;
      while (out > APART.inner && !this.isSolid(beside(isle, home, out))) out -= 0.5;
      this.racks = [...this.racks, this.place('rack', beside(isle, home, out), 0.4, home + 0.4)];
    }
    const props = [
      ...this.camp(),
      ...this.racks,
      ...this.signs(),
      ...this.seats(goals),
      ...this.rails(),
      ...this.posts(),
    ];
    for (const hangout of this.hangouts) props.push(...this.furnish(hangout));
    for (const spot of this.spots) props.push(...this.standsAt(spot));
    const shelters = this.shelters(randomFor(9), goals, props);
    this.levelAround(shelters, props);
    props.push(...shelters);
    props.push(...this.tables());
    this.props = [...props, ...this.scatter(randomFor(7), props)];
    for (const prop of this.props) this.sort(prop);
    this.grids = undefined;
  }

  /** How many metres a spot is from the coast, below 0 on land. It's only about right far away from it. */
  coastDistance(x: number, z: number) {
    return this.coast.get(x, z);
  }

  /** Height of the ground as if the beach went on evenly into the sea. */
  beachHeight(x: number, z: number) {
    return this.beach.get(x, z);
  }

  /** Height of the ground, without docks and bridges. */
  terrainHeight(x: number, z: number) {
    return this.terrain.get(x, z);
  }

  /** The dock or bridge at a spot, if any. */
  deckAt(x: number, z: number) {
    return this.decks.find((deck) => deckTop(deck, x, z) !== null) ?? null;
  }

  /** Height a player stands at whose feet can get up to `y`: on a dock or a bridge that isn't higher up, or the ground. */
  floorHeight(x: number, z: number, y = Infinity) {
    let height = this.terrainHeight(x, z);
    for (const deck of this.decks) {
      const top = deckTop(deck, x, z);
      if (top !== null && top <= y) height = Math.max(height, top);
    }
    return height;
  }

  /** Whether the sea is too deep to stand in at a spot, for someone whose feet can get up to `y`. */
  isDeep(x: number, z: number, y = Infinity) {
    return this.floorHeight(x, z, y) < -WADE_DEPTH;
  }

  /** How many metres a spot is out at sea, with every bay being a part of the island. */
  outAtSea(x: number, z: number) {
    return this.outline.distanceTo({ x, z });
  }

  /** Whether a spot is further out than anyone gets. */
  isTooFar(x: number, z: number) {
    return this.outAtSea(x, z) > SEA_REACH;
  }

  /** Where someone goes on who would get right to that edge or beyond it: the closest spot just within it. */
  withinReach(x: number, z: number) {
    const reach = SEA_REACH - JUST_WITHIN;
    return this.outAtSea(x, z) > reach ? this.outline.broughtIn({ x, z }, reach) : { x, z };
  }

  /** Metres to the edge of the closest way, below 0 on it. */
  pathDistance(x: number, z: number) {
    return this.trodden.get(x, z);
  }

  /** Whether a spot is on a way, which is kept free. */
  isOnPath(x: number, z: number, margin = 0) {
    return this.pathDistance(x, z) < margin;
  }

  /** Metres to the bare ground of the ways and the camps, below 0 on it. It has uneven edges, unlike what is kept free. */
  bareDistance(x: number, z: number) {
    return this.bare.get(x, z);
  }

  private unevenBare(noise: Noise) {
    const wave = (x: number, z: number, wide: number) => noise(x / wide, z / wide) - 0.5;
    return (x: number, z: number) => {
      const { bend, bends, width, widths, share, inside, lumps } = UNEVEN;
      const [bentX, bentZ] = [x + wave(x, z, bends) * bend, z + wave(x + 300, z, bends) * bend];
      const way = this.pathDistance(bentX, bentZ) + wave(x, z + 300, widths) * width;
      let camp = Infinity;
      const springs = this.springs.map((spring) => ({ ...spring, clearing: SPRING.radius + SPRING.shore }));
      for (const { clearing, ...fire } of [{ ...CAMPFIRE, clearing: this.clearing }, ...this.hangouts, ...springs]) {
        const size = lumps * Math.min(1, clearing / this.clearing + 0.3);
        const uneven = (noise(x / size, z / size + 600) - inside) * clearing * share;
        camp = Math.min(camp, hypot(x - fire.x, z - fire.z) - clearing - uneven);
      }
      const apart = Math.max(0, 1 - Math.abs(way - camp) / MEETS);
      return Math.min(way, camp) - (apart * apart * MEETS) / 4;
    };
  }

  /** How much a spot belongs to the beach that a way leads to, from 0 to 1. */
  onStrand(x: number, z: number) {
    if (!this.strand || hypot(x - this.strand.x, z - this.strand.z) > STRAND.outer + STRAND.uneven) return 0;
    const wavers = (this.strandNoise(x / STRAND.lumps, z / STRAND.lumps) - 0.5) * STRAND.uneven;
    return 1 - smoothstep(STRAND.inner, STRAND.outer, hypot(x - this.strand.x, z - this.strand.z) + wavers);
  }

  /** Metres to where nothing grows around the closest fire, below 0 there. */
  campDistance(x: number, z: number) {
    let least = hypot(x, z) - this.plan.clearing;
    for (const one of this.hangouts) least = Math.min(least, hypot(x - one.x, z - one.z) - one.clearing);
    return least;
  }

  /** How far below the water of a hot spring something is, in metres, or 0 if it isn't in one. */
  inSpring({ x, y, z }: { x: number; y: number; z: number }) {
    for (const spring of this.springs) {
      if (hypot(x - spring.x, z - spring.z) < SPRING.radius + SPRING.shore) return Math.max(0, spring.water - y);
    }
    return 0;
  }

  /** The closest campfire. */
  fireNear(x: number, z: number): Point {
    let [closest, least]: [Point, number] = [CAMPFIRE, Infinity];
    for (const fire of this.fires) {
      const away = hypot(x - fire.x, z - fire.z);
      if (away < least) [closest, least] = [fire, away];
    }
    return closest;
  }

  /** How far around the fire in the middle nothing grows, in metres. */
  get clearing() {
    return this.plan.clearing;
  }

  /** How deep in the woods a spot is: 1 among the trees, 0 out in a clearing. */
  woods(x: number, z: number) {
    x += this.shift.x;
    z += this.shift.z;
    const wave = sin(x * 0.19 + sin(z * 0.11 + 1) * 1.6) + sin(z * 0.17 + sin(x * 0.14) * 1.5 + 2);
    const from = WOODED[this.character.woods];
    return smoothstep(from - 0.35, from + 0.45, wave);
  }

  /** Any spot on land, or just beside it. */
  anywhere(random: () => number): Point {
    const square = this.squares[Math.floor(random() * this.squares.length)] ?? CAMPFIRE;
    return { x: square.x + random() * STRIDE, z: square.z + random() * STRIDE };
  }

  /** How much land there is, in square metres. */
  get area() {
    return this.squares.length * STRIDE * STRIDE;
  }

  /** What stands so close to a spot that players could touch it. */
  near(x: number, z: number): readonly Prop[] {
    return this.nearby.get(squareOf(x, z)) ?? NOTHING;
  }

  /** Whether something stands, or the sea is too deep, at a spot. */
  isBlocked(x: number, z: number) {
    if (this.isDeep(x, z)) return true;
    return this.near(x, z).some((prop) => prop.kind !== 'rail' && hypot(x - prop.x, z - prop.z) < prop.radius);
  }

  /** The closest dry and free spot on the beach for someone out at sea, from where they get to the camp. */
  shoreNear(x: number, z: number): Point {
    for (let distance = 0; distance < this.half * 2; distance += 0.5) {
      const count = Math.max(1, Math.ceil(distance * 5));
      for (let i = 0; i < count; i++) {
        const spot = beside({ x, z }, (i / count) * Math.PI * 2, distance);
        if (this.terrainHeight(spot.x, spot.z) < 0.35 || this.deckAt(spot.x, spot.z)) continue;
        if (!this.isBlocked(spot.x, spot.z) && this.isHome(spot)) return spot;
      }
    }
    return this.spawn;
  }

  /** Whether someone gets from there to the camp without swimming. */
  isHome(spot: Point) {
    return this.reach.lengthTo(spot) < Infinity;
  }

  /** Where buoys float, `every` so many metres, a little further out than anyone gets. */
  buoys(every: number) {
    return this.outline.around(SEA_REACH + BUOYS, every);
  }

  /** A prop that stands on the ground. */
  place(kind: PropKind, { x, z }: Point, radius: number, rotation = 0, scale = 1, shape = 0): Prop {
    return { kind, x, z, y: this.terrainHeight(x, z), radius, rotation, scale, shape };
  }

  /** Logs lie in the ground a little, or they'd roll away: by the lowest spot below them, for no end to be in the air. */
  private placeLog(at: Point, radius: number, rotation: number, scale: number): Prop {
    const { half, side, sunk, most, beyond, low } = BEDDED;
    const log = this.place('log', at, radius, rotation, scale);
    const below = [half, -half].flatMap((along) =>
      [side, -side].map((aside) => {
        // Their length is along x
        const { x, z } = beside(at, rotation, aside * scale, along * scale);
        return this.terrainHeight(x, z);
      }),
    );
    // From further up on a slope it still has to be too high to walk over
    const around = [
      [0, beyond],
      [0, -beyond],
      [half + beyond, 0],
      [-half - beyond, 0],
    ] as const;
    const uphill = Math.max(
      ...around.map(([along, aside]) => this.terrainHeight(...spread(beside(at, rotation, aside, along)))),
    );
    return { ...log, y: Math.min(log.y, Math.max(log.y - most, uphill - low, Math.min(log.y, ...below) - sunk)) };
  }

  /** A spot at the camp, by where it is when the path to the dock is ahead. */
  atCamp({ x, z }: Point) {
    const { wider } = this.plan;
    return beside(CAMPFIRE, this.heading, z * wider, x * wider);
  }

  private draw(...[coasts, rivers, bridges]: [() => number, () => number, () => number]) {
    const { plan } = this;
    const { shore, isle } = makeCoast(coasts, plan, this.character.shape);
    const coast = new Field(plan.half, shore, this.grids);
    const river = makeRiver(rivers, coast, plan);
    return [coast, isle, river, river ? placeBridges(bridges, river, coast, plan) : []] as const;
  }

  /** Deep water is always a part of the open sea: holes in the shallows of a bay are filled up. */
  private makeTerrain() {
    const { half } = this.plan;
    const height = (x: number, z: number) => shallows(this.beach.get(x, z));
    // From a corner, far out at sea, to wherever it stays deep
    const side = half * 2 + 1;
    const open = new Uint8Array(side * side);
    const left = [0];
    open[0] = 1;
    const visit = (column: number, row: number) => {
      if (column < 0 || row < 0 || column >= side || row >= side) return;
      const at = row * side + column;
      if (open[at] || height(column - half, row - half) > -FILLED) return;
      open[at] = 1;
      left.push(at);
    };
    for (let i = left.pop(); i !== undefined; i = left.pop()) {
      const column = i % side;
      const row = (i - column) / side;
      visit(column + 1, row);
      visit(column - 1, row);
      visit(column, row + 1);
      visit(column, row - 1);
    }
    const filled = (x: number, z: number) => {
      const own = height(x, z);
      if (own > -FILLED) return own;
      const [column, row] = [Math.round(x + half), Math.round(z + half)];
      return open[row * side + column] ? own : -FILLED;
    };
    return new Field(half, filled, this.grids);
  }

  private rawBeach(x: number, z: number) {
    const { level, core } = this.plan;
    const distance = hypot(x, z);
    const coast = this.coast.get(x, z);
    let land = LEVEL;
    for (const hill of this.hills) {
      const [dx, dz] = [x - hill.x, z - hill.z];
      land += hill.height * exp(-(dx * dx + dz * dz) / (hill.spread * hill.spread));
    }
    const [px, pz] = [x + this.shift.x, z + this.shift.z];
    land += (sin(px * 0.31) * cos(pz * 0.27) + sin(px * 0.13 + pz * 0.19)) * 0.22;
    const flat = 1 - smoothstep(level[0], level[1], distance);
    land = land * (1 - flat) + LEVEL * flat;
    const water = this.river?.bank(x, z, this.crossings);
    for (const crossing of this.crossings) {
      const part = 1 - smoothstep(CROSSING.inner, CROSSING.outer, hypot(x - crossing.x, z - crossing.z));
      land = land * (1 - part) + (BRIDGE.top - 0.02) * part;
    }
    // Some of the coast slopes down gently, and some of it doesn't
    const gentle = sin(px * 0.047 + sin(pz * 0.031) * 2) * 0.5 + 0.5;
    const from = BEACH.narrow + (BEACH.wide - BEACH.narrow) * gentle;
    // Always all of it at the camp, which stays dry
    const dry = Math.min(coast, distance < core * 0.6 ? -BEACH.wide : coast);
    const sea = smoothstep(-from, BEACH.out, dry);
    const height = land * (1 - sea) + SEABED * sea;
    const { low, slope, high } = STRAND;
    const part = height > 0 ? this.onStrand(x, z) : 0;
    let flattened = height + (Math.min(height, low - coast * slope, high) - height) * part;
    for (const one of this.leveled) {
      const level = 1 - smoothstep(one.inner, one.outer, hypot(x - one.x, z - one.z));
      flattened += (one.height - flattened) * level;
    }
    for (const spring of this.springs ?? []) {
      const { radius, below, deep, shore } = SPRING;
      flattened -=
        (below + deep) * (1 - smoothstep(radius - shore, radius + shore / 2, hypot(x - spring.x, z - spring.z)));
    }
    return water && this.river ? this.river.carve(flattened, water.away, water.banks) : flattened;
  }

  /** How hard it is to walk at a spot, or null where nobody would. */
  private effort = (x: number, z: number) => {
    const height = this.terrainHeight(x, z);
    if (height < 0.5) return null;
    const slope =
      hypot(
        this.terrainHeight(x + 1, z) - this.terrainHeight(x - 1, z),
        this.terrainHeight(x, z + 1) - this.terrainHeight(x, z - 1),
      ) / 2;
    if (slope > 0.75) return null;
    // Around the hills and away from the beach
    return 1 + slope * 5 + smoothstep(1.3, 0.6, height) * 2;
  };

  private placeHills(random: () => number) {
    const { plan, river } = this;
    const hills: Hill[] = [];
    const { times, height: usual, first } = HILLY[this.character.hills];
    const count = Math.max(1, Math.round(between(random, ...plan.hills) * times));
    for (let attempt = 0; attempt < 400 && hills.length < count; attempt++) {
      const spot = { x: between(random, -plan.half, plan.half), z: between(random, -plan.half, plan.half) };
      // The first one is the highest
      const height = between(random, ...(hills.length ? usual : first));
      const spread = hills.length ? between(random, 7, 12) : between(random, 11.5, 14);
      if (this.coast.get(spot.x, spot.z) > -spread * 0.95) continue;
      if (hypot(spot.x, spot.z) < plan.level[1] + spread * 0.7) continue;
      const water = river?.bank(spot.x, spot.z, this.crossings);
      if (water && water.away < spread * 0.85) continue;
      if (this.crossings.some((crossing) => flatDistance(crossing, spot) < spread + 9)) continue;
      if (hills.some((hill) => flatDistance(hill, spot) < (hill.spread + spread) * 0.75)) continue;
      hills.push({ ...spot, height, spread });
    }
    return hills;
  }

  /** Where the ways lead: to the docks, up the highest hill, and to a beach far away from them. */
  private placeGoals(random: () => number, reach: Trails) {
    const { plan, river } = this;
    const goals: Goals[] = [];
    const shore: { at: Point; turn: number; length: number }[] = [];
    const steps = 160;
    for (let i = 0; i < steps; i++) {
      // Along rays from the camp, so also into the bays
      const angle = (i / steps) * Math.PI * 2;
      for (let distance = plan.level[0]; distance < plan.half - 24; distance += 1.5) {
        const { x, z } = beside(CAMPFIRE, angle, distance);
        if (this.coast.get(x, z) < -4 || this.coast.get(x, z) > -2.4) continue;
        const across = this.coast.get(x + 3, z) - this.coast.get(x - 3, z);
        const along = this.coast.get(x, z + 3) - this.coast.get(x, z - 3);
        const turn = atan2(across, along);
        const inland = beside({ x, z }, turn, -8);
        const length = reach.lengthTo(inland);
        if (length === Infinity || (river && river.bank(x, z, []).away < 10)) continue;
        shore.push({ at: { x, z }, turn, length });
      }
    }
    const docks: Deck[] = [];
    const order = shore.map((one) => ({ one, score: Math.abs(one.length - plan.core * 2.6) * 0.5 + random() * 40 }));
    for (const { one } of order.toSorted((a, b) => a.score - b.score)) {
      if (docks.length >= plan.docks) break;
      const { at, turn } = one;
      if (docks.some((dock) => !this.isElsewhere(dock, at))) continue;
      // Out into open water
      const isOpen = [8, 12, 16, 20, 24].every((out) =>
        [-7, 0, 7].every((side) => {
          const spot = beside(at, turn, out, side);
          return this.coast.get(spot.x, spot.z) > out * 0.55 - Math.abs(side) * 0.5;
        }),
      );
      if (!isOpen) continue;
      let back = 0;
      while (back < 12 && this.terrainHeight(...spread(beside(at, turn, -back))) < DOCK.top - 0.28) back += 0.25;
      const start = beside(at, turn, -back);
      const before = beside(start, turn, -5);
      if (reach.lengthTo(before) === Infinity) continue;
      const { half, top } = DOCK;
      const dock: Deck = {
        kind: 'dock',
        ...start,
        rotation: turn,
        length: this.dockLength(start, turn),
        half,
        top,
        arch: 0,
      };
      docks.push(dock);
      goals.push({ to: 'dock', at: before, after: [start, beside(start, turn, 2)], dock, turn });
    }
    // One big dock for the open sea, on islands that are big enough for it
    const long = plan.harbor ? docks.find((dock) => this.isAtOpenSea(dock)) : undefined;
    if (long) long.length = Math.max(...DOCK_LENGTHS);
    const [highest] = this.hills;
    if (highest && reach.lengthTo(highest) < Infinity)
      goals.push({ to: 'lookout', at: highest, after: [], turn: atan2(highest.x, highest.z) });
    // At least one of the ways goes across the river
    const crosses = (spot: Point) =>
      reach.wayTo(spot).some((at, i, way) => flatDistance(at, way[i - 1] ?? at) > STRIDE * 2);
    const isCrossed = goals.some(({ at }) => crosses(at));
    const beaches = shore
      .map(({ at, turn, length }) => {
        const spot = beside(at, turn, -3.5);
        const gap = Math.min(...goals.map((goal) => flatDistance(goal.at, spot)));
        return { spot, turn, length, gap };
      })
      .filter(
        ({ spot, gap }) => gap > 38 && this.terrainHeight(spot.x, spot.z) > 0.5 && reach.lengthTo(spot) < Infinity,
      )
      .map((one) => ({ ...one, score: one.length + one.gap + (isCrossed || !crosses(one.spot) ? 0 : 1000) }));
    const beach = beaches.toSorted((a, b) => b.score - a.score)[Math.floor(random() * 4)] ?? beaches[0];
    if (beach) goals.push({ to: 'beach', at: beach.spot, after: [], turn: beach.turn });
    // Or at least to the other side of it
    for (const crossing of goals.some(({ at }) => crosses(at)) ? [] : this.crossings) {
      const beyond = Array.from({ length: 24 }, (_, i) => beside(crossing, (i / 24) * Math.PI * 2, 16));
      const at = beyond.find((spot) => reach.lengthTo(spot) < Infinity && crosses(spot));
      if (!at) continue;
      goals.push({ to: 'clearing', at, after: [], turn: atan2(at.x - crossing.x, at.z - crossing.z) });
      break;
    }
    return goals;
  }

  /** Whether a spot at the shore is on another side of the island than a dock, and at other water: one is enough for each. */
  private isElsewhere(dock: Deck, at: Point) {
    const apart = Math.abs(atan2(dock.x, dock.z) - atan2(at.x, at.z));
    if (Math.min(apart, Math.PI * 2 - apart) < SIDES) return false;
    const { x, z } = beside(dock, dock.rotation, dock.length);
    const steps = Math.ceil(flatDistance({ x, z }, at) / 3);
    return Array.from({ length: steps }, (_, i) => i / steps).some(
      (t) => this.coast.get(x + (at.x - x) * t, z + (at.z - z) * t) < -INLAND,
    );
  }

  /** Only as long as it takes to get to deep water. */
  private dockLength(start: Point, turn: number) {
    const { deep, beyond } = PIER;
    const isEnough = (length: number) => {
      const { x, z } = beside(start, turn, length - beyond);
      return this.terrainHeight(x, z) < -deep;
    };
    return DOCK_LENGTHS.find(isEnough) ?? Math.max(...DOCK_LENGTHS);
  }

  /** Whether there's nothing but the sea in front of it, far out and to both sides. */
  private isAtOpenSea(dock: Deck) {
    return PIER.open.every((out) =>
      [-0.6, -0.3, 0, 0.3, 0.6].every((aside) => {
        const { x, z } = beside(dock, dock.rotation, out, aside * out);
        return Math.max(Math.abs(x), Math.abs(z)) > this.half || this.coast.get(x, z) > PIER.clear;
      }),
    );
  }

  /** Finds a place for each of the smaller camps, and has a way lead there. */
  private placeHangouts(random: () => number, reach: Trails, goals: Goals[]) {
    const { river } = this;
    const kinds = this.plan.hangouts;
    const placed: Hangout[] = [];
    const top = goals.find(({ to }) => to === 'lookout');
    if (top && kinds.includes('lookout'))
      placed.push({ kind: 'lookout', ...top.at, heading: top.turn, clearing: HANGOUTS.lookout.clearing });
    const spots = Array.from({ length: AWAY.tries }, () => {
      const [turn, away] = [random() * Math.PI * 2, between(random, AWAY.least, AWAY.most)];
      return beside(CAMPFIRE, turn, away);
    });
    const isLike: Record<Exclude<HangoutKind, 'lookout' | 'isle'>, (spot: Point, like: number) => boolean> = {
      cove: ({ x, z }) => this.coast.get(x, z) > -11 && this.coast.get(x, z) < -4 && this.isShore({ x, z }),
      grove: ({ x, z }, like) => this.coast.get(x, z) < -15 && this.woods(x, z) > like,
      meadow: ({ x, z }, like) => this.coast.get(x, z) < -15 && this.woods(x, z) < 1 - like,
    };
    const ring = (spot: Point, away: number) =>
      Array.from({ length: 12 }, (_, i) => beside(spot, (i / 12) * Math.PI * 2, away));
    for (const kind of kinds) {
      if (kind === 'lookout' || kind === 'isle') continue;
      const reaches = kind === 'cove' ? SHORE.reach : ROOM.reach;
      let spot: Point | undefined;
      for (const { apart, level, like } of PLACES) {
        spot ??= spots.find((one) => {
          if (!isLike[kind](one, like)) return false;
          if ([...goals.map(({ at }) => at), ...placed].some((other) => flatDistance(other, one) < apart)) return false;
          if (river && river.bank(one.x, one.z, []).away < AWAY.river) return false;
          const floor = [one, ...ring(one, 3), ...ring(one, reaches)].map(({ x, z }) => this.terrainHeight(x, z));
          const [lowest, highest] = [Math.min(...floor), Math.max(...floor)];
          if (kind === 'cove') return lowest > SHORE.least && highest - lowest < level + SHORE.slope;
          if (lowest < 0.45 || highest - lowest > level) return false;
          return ring(one, reaches).every(({ x, z }) => this.effort(x, z) !== null);
        });
      }
      if (!spot) continue;
      // Open to where people come from
      const inland = this.seaward(spot) + Math.PI;
      const [at] =
        kind === 'cove'
          ? [beside(spot, inland, ROOM.way + 1.5)]
          : ring(spot, ROOM.way + 1.5).toSorted((a, b) => reach.lengthTo(a) - reach.lengthTo(b));
      if (!at || reach.lengthTo(at) === Infinity) continue;
      const heading = atan2(at.x - spot.x, at.z - spot.z);
      const { clearing } = HANGOUTS[kind];
      placed.push({ kind, ...spot, heading, clearing });
      goals.push({ to: kind, at, after: [beside(spot, heading, clearing - 0.6)], turn: heading });
    }
    return placed;
  }

  /** Puts a fire on an isle, and something to find. */
  private settle(random: () => number, isle: Round): { hangout: Hangout; spot: Spot } {
    const kind = SPOTS_APART[Math.floor(random() * SPOTS_APART.length)] ?? 'stones';
    // Both of them beside where people get out of the water
    const turn = atan2(-isle.x, -isle.z) + (random() < 0.5 ? 1 : -1) * between(random, 1.3, 1.8);
    this.leveled.push({ x: isle.x, z: isle.z, inner: APART.inner, outer: APART.outer, height: APART.height });
    // There's room for a fire in a circle of stones, and a boat only gets as far as the beach
    const fire = kind === 'stones' ? isle : beside(isle, turn, APART.fire);
    let away = kind === 'stones' ? 0 : APART.place;
    if (kind === 'wreck')
      while (away < isle.radius && this.coast.get(...spread(beside(isle, turn, -away))) < -4.5) away++;
    const at = beside(isle, turn, -away);
    return {
      hangout: { kind: 'isle', x: fire.x, z: fire.z, heading: turn + Math.PI, clearing: HANGOUTS.isle.clearing },
      spot: { kind, ...at, heading: kind === 'wreck' ? turn + 1.2 : turn, isApart: true },
    };
  }

  /** Finds places for something special where there's nothing else yet, and has a way lead there. */
  private placeSpots(random: () => number, reach: Trails, goals: Goals[], taken?: SpotKind) {
    const { river } = this;
    const placed: Spot[] = [];
    const kinds = SPOT_KINDS.filter((kind) => kind !== taken)
      .map((kind) => ({ kind, at: random() }))
      .sort((a, b) => a.at - b.at)
      .map(({ kind }) => kind);
    const reaches = this.half - 30;
    const candidates = Array.from({ length: FINDS.tries }, () => ({
      x: between(random, -reaches, reaches),
      z: between(random, -reaches, reaches),
    })).filter(({ x, z }) => this.coast.get(x, z) < -4 && hypot(x, z) > this.plan.clearing + FINDS.least);
    const ring = (spot: Point, away: number) =>
      Array.from({ length: 12 }, (_, i) => beside(spot, (i / 12) * Math.PI * 2, away));
    for (const kind of kinds) {
      if (placed.length >= this.plan.spots) break;
      const { room, uneven, level, way, inland } = SPOT_PLACES[kind];
      const others = [...goals.map(({ at }) => at), ...this.hangouts, ...placed];
      const free = candidates
        .filter(({ x, z }) => {
          const coast = -this.coast.get(x, z);
          return coast > inland[0] && coast < inland[1];
        })
        .map((at) => ({ at, gap: Math.min(...others.map((other) => flatDistance(other, at))) }))
        .filter(({ gap }) => gap > FINDS.apart + room)
        .sort((a, b) => b.gap - a.gap + (hypot(b.at.x, b.at.z) - hypot(a.at.x, a.at.z)) * FINDS.far);
      for (const { at: spot } of free) {
        if (river && river.bank(spot.x, spot.z, []).away < FINDS.river + room) continue;
        if (this.crossings.some((crossing) => flatDistance(crossing, spot) < CROSSING.outer + room)) continue;
        const heights = [spot, ...ring(spot, room / 2), ...ring(spot, room)].map(({ x, z }) =>
          this.terrainHeight(x, z),
        );
        const [lowest, highest] = [Math.min(...heights), Math.max(...heights)];
        if (highest - lowest > uneven) continue;
        if (kind === 'wreck' ? lowest < 0.05 || highest > 0.95 || !this.isShore(spot) : lowest < 0.75) continue;
        // From where people get there the easiest
        const [edge] = way ? ring(spot, way + 1.5).toSorted((a, b) => reach.lengthTo(a) - reach.lengthTo(b)) : [spot];
        if (!edge || reach.lengthTo(edge) === Infinity) continue;
        const heading = way ? atan2(edge.x - spot.x, edge.z - spot.z) : 0;
        if (level) {
          const height = heights.reduce((sum, one) => sum + one, 0) / heights.length;
          this.leveled.push({ ...spot, inner: room, outer: room + LEVELED, height });
        }
        const turn = kind === 'wreck' ? this.seaward(spot) + 0.9 : heading;
        placed.push({ kind, ...spot, heading: turn, isApart: false });
        goals.push({ to: kind, at: edge, after: kind === 'stones' ? [spot] : [], turn: heading });
        break;
      }
    }
    return placed;
  }

  /** How high a spot was made that is level now. */
  private levelOf(spot: Point) {
    return (
      this.leveled.find((one) => flatDistance(one, spot) < one.inner)?.height ?? this.terrainHeight(spot.x, spot.z)
    );
  }

  /** What makes a place special, apart from what grows there. */
  private standsAt(spot: Spot): Prop[] {
    const { kind, heading } = spot;
    const stands = STANDS[kind];
    if (stands) return [this.place(stands.kind, spot, stands.radius, heading)];
    // Open to where people come from
    const ring = ({ count, away }: { count: number; away: number }) =>
      Array.from({ length: count }, (_, i) => heading + ((i + 1) / (count + 1)) * Math.PI * 2).map((turn, i) => ({
        i,
        turn,
        at: beside(spot, turn, away),
      }));
    if (kind === 'stones')
      return ring(STONES).map(({ i, turn, at }) => this.place('stone', at, STONES.radius, turn, 1, i));
    if (kind === 'spring')
      return ring(SPRING.rocks).map(({ i, turn, at }) => {
        const { sizes } = SPRING.rocks;
        const size = sizes[i % sizes.length] ?? 1;
        return this.place('rock', at, 0.85 * size, turn * 3, size, i % ROCKS.length);
      });
    return [];
  }

  /** Which way the sea is. */
  private seaward({ x, z }: Point) {
    const [across, along] = [
      this.coast.get(x + 3, z) - this.coast.get(x - 3, z),
      this.coast.get(x, z + 3) - this.coast.get(x, z - 3),
    ];
    return atan2(across, along);
  }

  /** Whether it's on the sand, with nothing but the sea in front of it. */
  private isShore(spot: Point) {
    const height = this.terrainHeight(spot.x, spot.z);
    if (height < SHORE.low || height > SHORE.high) return false;
    const turn = this.seaward(spot);
    return SHORE.water.every((out) => {
      const { x, z } = beside(spot, turn, out);
      return this.terrainHeight(x, z) < 0;
    });
  }

  /** The fire of a smaller camp, and what is around it. */
  private furnish({ kind, x, z, heading }: Hangout): Prop[] {
    const props = [this.place('campfire', { x, z }, 0.95, heading)];
    for (const { kind: what, scale, rotation, ...at } of HANGOUTS[kind].furniture) {
      const [spot, turn] = [beside({ x, z }, heading, at.z, at.x), heading + rotation];
      props.push(what === 'log' ? this.placeLog(spot, 0.75, turn, scale) : this.place(what, spot, 2.4, turn, scale));
    }
    return props;
  }

  /** What stands around the fire, with all that is only there in winter, and how much room it needs. */
  private standing(): Taken[] {
    const { snowman, tree, canes } = this.winter;
    return [
      ...this.tents.map(({ x, z }) => ({ x, z, radius: 2.4 })),
      { ...tree, radius: 1.2 },
      ...[snowman, ...canes].map((spot) => ({ ...spot, radius: TAKES.small })),
    ];
  }

  /** The closest spot that is as far from the fire, but beside the ways and what is there already, and how far it `turned`. */
  private offWays(spot: Point, radius: number, taken: readonly Taken[]): Point & { turned: number } {
    const [turn, away] = [atan2(spot.x, spot.z), hypot(spot.x, spot.z)];
    for (let i = 0; i < ASIDE.tries; i++) {
      const turned = Math.ceil(i / 2) * (i % 2 ? 1 : -1) * ASIDE.turn;
      const at = beside(CAMPFIRE, turn + turned, away);
      if (this.isOnPath(at.x, at.z, radius)) continue;
      if (taken.every((other) => flatDistance(other, at) > other.radius + radius)) return { ...at, turned };
    }
    return { ...spot, turned: 0 };
  }

  private camp(): Prop[] {
    const { heading } = this;
    const props = [this.place('campfire', CAMPFIRE, 0.95, heading)];
    for (const log of SPOTS.logs) {
      const at = beside(CAMPFIRE, heading, log.z, log.x);
      props.push(this.placeLog(at, log.radius, heading + log.rotation, log.scale));
    }
    for (const tent of this.tents) props.push(this.place('tent', tent, 2.4, tent.rotation));
    const { seats } = this.plan;
    if (seats) {
      // More logs around the fire, open towards the ways
      for (let i = 0; i < seats.count; i++) {
        const turn = heading + ((i + 0.5) / seats.count) * Math.PI * 2;
        const at = beside(CAMPFIRE, turn, seats.away);
        if (this.isOnPath(at.x, at.z, 1.2) || flatDistance(at, this.spawn) < 3) continue;
        props.push(this.placeLog(at, 0.75, turn + (i % 2 ? 0.1 : -0.08), 1.05));
      }
    }
    return props;
  }

  /** Where ways leave the camp, and where they fork. */
  private signs(): Prop[] {
    /** Each way as a spot for every metre, from where it leaves the camp. */
    const routes = this.ways.flatMap(({ to, spots }): Route[] => {
      const steps = evenly(spots);
      const out = steps.findIndex((spot) => hypot(spot.x, spot.z) > this.plan.signs);
      return out < 0 ? [] : [{ to, steps: steps.slice(out), past: steps.slice(0, out) }];
    });
    const signs: Prop[] = [];
    const isFree = (at: Point) =>
      this.isSolid(at) &&
      !this.isOnPath(at.x, at.z, 0.6) &&
      this.hangouts.every((one) => flatDistance(one, at) > ROOM.way) &&
      signs.every((one) => flatDistance(one, at) > SIGN.next / 2);
    /** Puts up a sign at the first of some spots where it can stand, for those who walk in the direction of `turn`. */
    const put = (spots: readonly Point[], turn: number, branches: Branch[]) => {
      const at = spots.find(isFree);
      if (!at) return;
      const ends = branches.flatMap(({ group }) => group.flatMap(({ steps }) => steps.at(-1) ?? []));
      if (ends.every((end) => flatDistance(at, end) < SIGN.sight)) return;
      const boards = branches.flatMap(({ way, group }) =>
        group
          .toSorted((a, b) => a.steps.length - b.steps.length)
          .map(({ to }) => GOAL_NAMES[to])
          .filter((name, i, all) => all.indexOf(name) === i)
          .map((name) => ({ name, way })),
      );
      signs.push({ ...this.place('sign', at, 0.35, turn), boards });
    };
    const besideWay = (spots: readonly Point[], turn: number) =>
      spots.flatMap((spot) => {
        // Away from others, or it would seem to be about those
        const sides = [1, -1].map((side) => beside(spot, turn, 0, SIGN.aside * side));
        const room = (at: Point) => {
          const further = beside(at, atan2(at.x - spot.x, at.z - spot.z), SIGN.aside);
          return this.pathDistance(further.x, further.z);
        };
        return sides.toSorted((a, b) => room(b) - room(a));
      });
    /** Tells ways apart that go on from a spot, for those who get there in the direction of `turn`. */
    const fork = (groups: Route[][], from: Point, turn: number, beforehand: readonly Point[]) => {
      const branches = groups
        .map((group) => {
          const ahead = group[0]?.steps[FORK.ahead] ?? from;
          const away = atan2(ahead.x - from.x, ahead.z - from.z) - turn;
          return { group, turned: atan2(sin(away), cos(away)) };
        })
        .sort((a, b) => b.turned - a.turned);
      const [first, second] = branches;
      if (first && second && branches.length === 2) {
        const [left, right] = [first.group[0]?.steps ?? [], second.group[0]?.steps ?? []];
        const between = SIGN.between.flatMap((after) => {
          const [a, b] = [left[after], right[after]];
          return a && b ? [{ x: (a.x + b.x) / 2, z: (a.z + b.z) / 2 }] : [];
        });
        put([...between, ...besideWay(beforehand, turn)], turn, [
          { way: 'left', group: first.group },
          { way: 'right', group: second.group },
        ]);
      } else if (branches.length > 2) {
        const pointing = branches.map(({ group, turned }): Branch => {
          if (Math.abs(turned) < FORK.straight) return { way: 'ahead', group };
          return { way: turned > 0 ? 'left' : 'right', group };
        });
        put(besideWay(beforehand, turn), turn, pointing);
      }
      for (const { group } of branches) {
        // From where they were told apart
        if (group.length > 1) follow(group.map((route) => onwards(route, FORK.ahead)));
      }
    };
    /** Along ways that begin as one, to where they fork. */
    const follow = (group: Route[]) => {
      const [first] = group;
      const at = forkOf(group);
      const spot = first?.steps[at];
      if (!first || !spot) return;
      const { past } = onwards(first, at);
      const from = past.at(-FORK.back) ?? CAMPFIRE;
      // Those that end here have nothing more to be told about
      const rest = group.map((route) => onwards(route, at));
      const turn = atan2(spot.x - from.x, spot.z - from.z);
      const beforehand = SIGN.before.flatMap((back) => past.at(-1 - back) ?? []);
      fork(grouped(rest, FORK.ahead, SIGN.apart), spot, turn, beforehand);
    };
    for (const near of grouped(routes, 0, SIGN.close)) {
      const groups = grouped(near, 0, SIGN.apart);
      const starts = groups.flatMap(([one]) => one?.steps[0] ?? []);
      const middle = {
        x: starts.reduce((sum, { x }) => sum + x, 0) / starts.length,
        z: starts.reduce((sum, { z }) => sum + z, 0) / starts.length,
      };
      if (groups.length > 1) {
        fork(groups, CAMPFIRE, atan2(middle.x, middle.z), [middle]);
        continue;
      }
      const [start, next] = [near[0]?.steps[0], near[0]?.steps[3]];
      if (!start || !next) continue;
      const turn = atan2(next.x - start.x, next.z - start.z);
      const isLone = forkOf(near) > SIGN.next;
      if (isLone) put(besideWay([start, next], turn), turn, [{ way: 'ahead', group: near }]);
      if (near.length > 1) follow(near);
    }
    return signs;
  }

  /** Where people play games with each other, side by side with the fire. */
  private tables(): Prop[] {
    if (this.size !== HUB.size || this.seed !== HUB.seed) return [];
    return TABLES.map(({ game, turn, away }) =>
      this.place('table', beside(CAMPFIRE, turn, away), TABLE_ROOM, turn + Math.PI / 2, 1, GAMES.indexOf(game)),
    );
  }

  /** Logs to sit on where the ways end, with something to look at. */
  private seats(goals: ReturnType<Land['placeGoals']>): Prop[] {
    return goals.flatMap(({ to, at, turn }) => {
      const isSpot = this.spots.some(({ kind }) => kind === to);
      if (to === 'dock' || this.hangouts.some(({ kind }) => kind === to)) return [];
      // There's enough to see at the others
      if (isSpot && to !== 'flowers' && to !== 'birches') return [];
      return [-1, 1].flatMap((side) => {
        const spot = beside(at, turn, to === 'beach' ? 1 : 1.4, side * 1.5);
        return this.isSolid(spot) ? [this.placeLog(spot, 0.75, turn + side * 0.22, 0.95)] : [];
      });
    });
  }

  /** Roofs to wait under until the rain is over: by the fire, and where the ways lead. */
  private shelters(random: () => number, goals: Goals[], taken: readonly Prop[]): Prop[] {
    const placed: Prop[] = [];
    const kept = this.standing();
    const { fire, unique } = this.plan.roofs;
    /** Those that aren't there yet come first. */
    const wish = (kinds: readonly ShelterKind[]) => {
      const mixed = kinds.map((kind) => ({ kind, at: random() })).sort((a, b) => a.at - b.at);
      const count = (kind: ShelterKind) => placed.filter(({ shape }) => shelterKind(shape) === kind).length;
      return mixed.map(({ kind }) => kind).sort((a, b) => count(a) - count(b))[0] ?? 'hut';
    };
    const isThere = (kind: ShelterKind) => placed.some(({ shape }) => shelterKind(shape) === kind);
    const put = (at: Point, near: number, turn: number, kinds: readonly ShelterKind[]) => {
      // There are enough of them on a big island with one of each
      const missing = kinds.filter((kind) => !isThere(kind));
      if (unique && !missing.length) return;
      const kind = wish(unique ? missing : kinds);
      // The small one fits in more places
      if (!tryPut(at, near, turn, kind, ROOFS.further) && !(unique && isThere('hut')))
        tryPut(at, near, turn, 'hut', ROOFS.most);
    };
    const tents = kept.slice(0, this.tents.length);
    /** By the fire it's in the middle of a gap between ways and tents, close to everyone, and not behind the tents. */
    const looks = (spot: Point) => {
      const gap = Math.min(
        this.pathDistance(spot.x, spot.z),
        ...[...tents, ...placed].map((other) => flatDistance(other, spot) - other.radius),
      );
      const behind = (spot.x * sin(this.heading) + spot.z * cos(this.heading)) / hypot(spot.x, spot.z) < ROOFS.behind;
      return Math.min(gap, ROOFS.gap) - hypot(spot.x, spot.z) - (behind ? ROOFS.most : 0);
    };
    const tryPut = (at: Point, near: number, turn: number, kind: ShelterKind, further: number) => {
      const { ground } = SHELTERS[kind];
      const size = Math.max(ground.x, ground.z) + 0.6;
      const wider = size - 2.4;
      let [best, most]: [Prop | null, number] = [null, -Infinity];
      for (let away = near + wider; away <= near + further; away += 0.5) {
        const steps = at === CAMPFIRE ? ROOFS.steps : 24;
        for (let i = 0; i < steps; i++) {
          // To both sides of where it's best to look first
          const spot = beside(at, turn + (Math.ceil(i / 2) * (i % 2 ? 1 : -1) * Math.PI * 2) / steps, away);
          // Open to where everyone is
          const rotation = atan2(at.x - spot.x, at.z - spot.z);
          const y = this.levelAt(spot, rotation, ground);
          if (y === null || this.pathDistance(spot.x, spot.z) < ROOFS.way + wider) continue;
          if (placed.some((other) => flatDistance(other, spot) < ROOFS.apart)) continue;
          if (this.crossings.some((crossing) => flatDistance(crossing, spot) < ROOFS.bridge)) continue;
          if (
            [...taken, ...kept].some(
              (one) => flatDistance(one, spot) < Math.min(2.4, one.radius) + ROOFS.things + wider,
            )
          )
            continue;
          if (flatDistance(this.spawn, spot) < size + 0.5) continue;
          const roof = { ...this.place('shelter', spot, size, rotation, 1, SHELTER_KINDS.indexOf(kind)), y };
          // Anywhere else the first one will do
          const nice = at === CAMPFIRE ? looks(spot) : Infinity;
          if (nice > most) [best, most] = [roof, nice];
          if (most === Infinity) break;
        }
        if (most === Infinity) break;
      }
      if (best) placed.push(best);
      return best !== null;
    };
    const edge = this.clearing + 0.6;
    // Beside the fire rather than in front of the tents
    put(CAMPFIRE, edge, this.heading + Math.PI / 2, ROOFS_BY.fire);
    if (fire > 1) put(CAMPFIRE, edge, this.heading - Math.PI / 2, ROOFS_BY.fire);
    for (const { to, at, turn } of goals) {
      const roofs = isRoofed(to) ? ROOFS_BY[to] : [];
      if (!roofs.length) continue;
      const camp = this.hangouts.find(({ kind }) => kind === to);
      if (camp) put(camp, camp.clearing + 0.4, camp.heading + Math.PI / 2, roofs);
      else put(at, ROOFS.near, turn + Math.PI / 2, roofs);
    }
    return placed;
  }

  /** Evens out the ground around what has a step, or it would be under the grass on one side of it. */
  private levelAround(shelters: readonly Prop[], others: readonly Prop[]) {
    const { below, margin, slope } = LEVEL_AROUND;
    const flat = shelters.flatMap((shelter) => {
      const { step, floor } = SHELTERS[shelterKind(shelter.shape)];
      return step ? [{ shelter, step: { ...step, round: floor?.round ?? false }, height: shelter.y - below }] : [];
    });
    const before = this.terrain;
    const leveled = (x: number, z: number) => {
      let height = before.get(x, z);
      for (const { shelter, step, height: level } of flat) {
        if (hypot(x - shelter.x, z - shelter.z) > hypot(step.half, step.depth) + margin + slope) continue;
        const { along, across } = seenFrom(shelter, shelter.rotation, { x, z });
        const away = step.round
          ? hypot(across, along) - step.half
          : hypot(Math.max(0, Math.abs(across) - step.half), Math.max(0, Math.abs(along) - step.depth));
        height += (level - height) * (1 - smoothstep(margin, margin + slope, away));
      }
      return height;
    };
    this.terrain = new Field(before.half, leveled, this.grids);
    // What stands close by goes up or down along with it
    for (const other of others) other.y += this.terrainHeight(other.x, other.z) - before.get(other.x, other.z);
  }

  /** How high the ground is for a roof, or null where it's too uneven or too wet for one. */
  private levelAt(spot: Point, rotation: number, ground: Shelter['ground']) {
    const heights = [-1, 0, 1].flatMap((along) =>
      [-1, 0, 1]
        .map((across) => beside(spot, rotation, along * ground.z, across * ground.x))
        .map((at) => {
          return this.deckAt(at.x, at.z) ? -Infinity : this.terrainHeight(at.x, at.z);
        }),
    );
    const [lowest, highest] = [Math.min(...heights), Math.max(...heights)];
    return lowest < ROOFS.low || highest - lowest > ROOFS.level ? null : highest;
  }

  /** Whether it's dry enough at a spot to put something there by hand. */
  private isSolid = ({ x, z }: Point) => this.terrainHeight(x, z) > 0.4 && !this.deckAt(x, z);

  private rails(): Prop[] {
    return this.decks.flatMap((deck) => {
      if (deck.kind !== 'bridge') return [];
      return [-1, 1].map((side): Prop => {
        const { x, z } = beside(deck, deck.rotation, deck.length / 2, side * (deck.half - BRIDGE.thick));
        // Turned to have its length along x, as logs do
        return {
          kind: 'rail',
          x,
          z,
          y: deck.top,
          radius: deck.length / 2,
          rotation: deck.rotation - Math.PI / 2,
          scale: 1,
          shape: 0,
        };
      });
    });
  }

  /** What docks stand on, on both sides. */
  private posts(): Prop[] {
    return this.decks.flatMap((dock) => {
      if (dock.kind !== 'dock') return [];
      return postsAlong(dock).flatMap((along) =>
        [-1, 1].map((side) =>
          this.place(
            'post',
            beside(dock, dock.rotation, along, side * (dock.half + DOCK.posts.aside)),
            DOCK.posts.radius,
          ),
        ),
      );
    });
  }

  private scatter(random: () => number, taken: readonly Prop[]) {
    const placed: Prop[] = [];
    /** How far the branches and the trunk of each reach, as if all of them were as big as in the middle of a wood. */
    const cells = new Map<number, { x: number; z: number; branches: number; radius: number; isRock: boolean }[]>();
    const rocks = () => placed.reduce((count, prop) => count + Number(prop.kind === 'rock'), 0);
    /** It has room for its `size`, and got as big as `grown` of that. */
    const add = (
      kind: 'pine' | 'oak' | 'birch' | 'rock',
      x: number,
      z: number,
      size: number,
      lowest: number,
      grown = 1,
    ) => {
      const isRock = kind === 'rock';
      const branches = (BRANCHES[kind] ?? 0) * size;
      const radius = (kind === 'rock' ? 0.85 : 0.45) * size;
      if (this.terrainHeight(x, z) < lowest) return false;
      const [level] = this.plan.level;
      if (hypot(x, z) < level + 1.5 || this.isOnPath(x, z, 1.8)) return false;
      if (this.hangouts.length && this.campDistance(x, z) < 1.8) return false;
      if (this.onStrand(x, z) > STRAND_BARE) return false;
      for (const spot of this.spots) {
        const away = hypot(spot.x - x, spot.z - z);
        if (away < SPOT_PLACES[spot.kind].keep + radius) return false;
        // Birches keep to themselves
        if (spot.kind === 'birches' && kind !== 'birch' && kind !== 'rock' && away < BIRCHES.apart) return false;
      }
      if (this.crossings.some((crossing) => hypot(crossing.x - x, crossing.z - z) < 7)) return false;
      if (taken.some((prop) => hypot(prop.x - x, prop.z - z) < Math.min(2.4, prop.radius) + radius + 1.4)) return false;
      // Branches may touch, but not grow through each other
      const [column, row] = [Math.floor(x / NEARBY), Math.floor(z / NEARBY)];
      for (let dx = -2; dx <= 2; dx++) {
        for (let dz = -2; dz <= 2; dz++) {
          for (const other of cells.get(keyOf(column + dx, row + dz)) ?? []) {
            const room = isRock || other.isRock ? radius + other.radius + 0.2 : branches + other.branches;
            if (hypot(other.x - x, other.z - z) < room) return false;
          }
        }
      }
      // One after the other, for no two next to each other to be the same
      const shape = isRock ? rocks() % ROCKS.length : 0;
      const scale = size * grown;
      const trunk = isRock ? radius : trunkOf(kind, scale);
      placed.push(this.place(kind, { x, z }, trunk, random() * Math.PI * 2, scale, shape));
      const cell = keyOf(column, row);
      cells.set(cell, [...(cells.get(cell) ?? []), { x, z, branches, radius, isRock }]);
      return true;
    };
    const fill = (many: number, put: (x: number, z: number) => boolean) => {
      let left = Math.round((many * this.area) / 100);
      for (let attempt = left * 60; attempt > 0 && left > 0; attempt--) {
        const { x, z } = this.anywhere(random);
        if (put(x, z)) left--;
      }
    };

    for (const wood of this.spots.filter(({ kind }) => kind === 'birches')) {
      let left = Math.round(BIRCHES.per * BIRCHES.reach ** 2 * Math.PI);
      for (let attempt = left * 40; attempt > 0 && left > 0; attempt--) {
        // Fewer and smaller ones further out
        const turn = random() * Math.PI * 2;
        const out = random();
        const { x, z } = beside(wood, turn, out * BIRCHES.reach);
        if (add('birch', x, z, between(random, 0.8, 1.25), 1, 1 - (1 - AT_EDGE.birch) * out * out)) left--;
      }
    }
    // Oaks out in the open, pines close together and lower towards the edge of the woods
    fill(DENSITY.oak, (x, z) => this.woods(x, z) < 0.4 && add('oak', x, z, between(random, 0.85, 1.4), 1.2));
    fill(DENSITY.pine, (x, z) => {
      const depth = this.woods(x, z);
      if (random() > depth * depth) return false;
      const grown = AT_EDGE.pine + (1 - AT_EDGE.pine) * smoothstep(0.2, 0.95, depth);
      return add('pine', x, z, between(random, 0.6, 0.95) + depth * 0.4, 1, grown);
    });
    // Rocks lie together, a big one with smaller ones around it
    fill(DENSITY.rock, (x, z) => {
      if (!add('rock', x, z, between(random, 0.95, 1.4), 0.1)) return false;
      for (let i = Math.floor(between(random, 0, 3)); i > 0; i--) {
        const { x: besideX, z: besideZ } = beside({ x, z }, random() * Math.PI * 2, 2.1);
        add('rock', besideX, besideZ, between(random, 0.45, 0.75), 0.1);
      }
      return true;
    });
    // Young trees come up last, wherever there's still room: pines around the woods and a few of them inside, oaks in the open
    const young = (kind: 'pine' | 'oak', x: number, z: number) => {
      const [least, most] = YOUNG[kind];
      const size = between(random, least, most);
      return add(kind, x, z, size + YOUNG.room, 1, size / (size + YOUNG.room));
    };
    fill(DENSITY.youngPine, (x, z) => {
      const depth = this.woods(x, z);
      return random() < Math.max(4 * depth * (1 - depth), depth * YOUNG.inWoods) && young('pine', x, z);
    });
    fill(DENSITY.youngOak, (x, z) => this.woods(x, z) < 0.4 && young('oak', x, z));
    return placed;
  }

  private sort(prop: Prop) {
    // Its size, and that of a player who walks into it
    const reach = Math.max(prop.radius, 2.5 * prop.scale) + 0.5;
    const [least, most] = [-reach, reach].map((by) => [
      Math.floor((prop.x + by) / NEARBY),
      Math.floor((prop.z + by) / NEARBY),
    ]);
    for (let column = least?.[0] ?? 0; column <= (most?.[0] ?? 0); column++) {
      for (let row = least?.[1] ?? 0; row <= (most?.[1] ?? 0); row++) {
        const key = keyOf(column, row);
        const there = this.nearby.get(key);
        if (there) there.push(prop);
        else this.nearby.set(key, [prop]);
      }
    }
  }
}

const spread = ({ x, z }: Point) => [x, z] as const;
const keyOf = (column: number, row: number) => (column + 512) * 1024 + row + 512;
const squareOf = (x: number, z: number) => keyOf(Math.floor(x / NEARBY), Math.floor(z / NEARBY));

/** What becomes of the beach under water: it stays shallow for a while, and then it suddenly gets deep. */
function shallows(height: number) {
  const { beach, floor } = SHALLOWS;
  if (height > -beach) return height;
  const room = floor - beach;
  const shallow = beach + room * (1 - exp((height + beach) / room));
  const drop = smoothstep(DROP.from, DROP.to, -height);
  return -(shallow + (Math.max(-height, floor - SEABED / 2) - shallow) * drop);
}

function distanceTo(spots: readonly Point[], { x, z }: Point) {
  let least = Infinity;
  for (let i = 1; i < spots.length; i++) {
    const a = spots[i - 1];
    const b = spots[i];
    if (!a || !b) continue;
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const length = dx * dx + dz * dz;
    const part = length ? Math.min(1, Math.max(0, ((x - a.x) * dx + (z - a.z) * dz) / length)) : 0;
    const px = x - a.x - dx * part;
    const pz = z - a.z - dz * part;
    least = Math.min(least, px * px + pz * pz);
  }
  return Math.sqrt(least);
}

/** Where the river can be crossed: close to the camp first, and then far away from the other bridges. */
function placeBridges(random: () => number, river: River, coast: Field, plan: Plan): Deck[] {
  const [least, closest] = plan.river;
  const sites = river.bends.flatMap((bend, i) => {
    const [before, after] = [river.bends[i - 2], river.bends[i + 2]];
    const far = hypot(bend.x, bend.z);
    if (!before || !after || far < least || coast.get(bend.x, bend.z) > -10) return [];
    if (river.pond && flatDistance(river.pond, bend) < river.pond.radius + 7) return [];
    const bent = Math.abs(sin(after.turn - before.turn));
    if (bent > 0.75) return [];
    // Land on both sides
    const rotation = bend.turn + Math.PI / 2;
    const ends = [-10, 10].map((along) => beside(bend, rotation, along));
    if (ends.some((end) => coast.get(end.x, end.z) > -8)) return [];
    return [{ bend, rotation, score: Math.max(0, far - closest) + bent * 12 + random() * 6 }];
  });
  const chosen: typeof sites = [];
  for (const site of sites.toSorted((a, b) => a.score - b.score)) {
    if (chosen.length >= plan.bridges) break;
    if (chosen.every(({ bend }) => flatDistance(bend, site.bend) > 34)) chosen.push(site);
  }
  return chosen.map(({ bend, rotation }) => {
    const { length, half, top, arch } = BRIDGE;
    return { kind: 'bridge', ...beside(bend, rotation, -length / 2), rotation, length, half, top, arch };
  });
}

/** Whether most of the land is in one piece with the camp, rivers and an isle aside. */
function isWhole(coast: Field, isle: Round | null, { half }: Plan) {
  const isLand = (x: number, z: number) =>
    coast.get(x, z) < -2 && !(isle && hypot(isle.x - x, isle.z - z) < isle.radius + 4);
  const step = 6;
  const seen = new Set<number>();
  const next = [CAMPFIRE];
  for (let spot = next.pop(); spot; spot = next.pop()) {
    const key = keyOf(Math.round(spot.x / step), Math.round(spot.z / step));
    if (seen.has(key) || !isLand(spot.x, spot.z)) continue;
    seen.add(key);
    const { x, z } = spot;
    next.push({ x: x + step, z }, { x: x - step, z }, { x, z: z + step }, { x, z: z - step });
  }
  let all = 0;
  const steps = Math.floor(half / step);
  for (let i = -steps; i <= steps; i++) for (let j = -steps; j <= steps; j++) all += Number(isLand(i * step, j * step));
  return seen.size > all * WHOLE;
}
