import { cos, hypot, sin } from '../math/exact';

/** Everything there is to wait under until the rain is over. */
export const SHELTER_KINDS = ['hut', 'long', 'round', 'mushroom', 'boat'] as const;
export type ShelterKind = (typeof SHELTER_KINDS)[number];

/** Half its width and depth, how high the middle is, and how high its edge. */
interface Roof {
  half: number;
  depth: number;
  ridge: number;
  eaves: number;
  /** Whether it goes down to the left and the right, to the front and the back, or to all sides. */
  falls: 'sides' | 'front' | 'around';
}

/** Something round, as high as `height`, or a post without that. */
interface Round {
  x: number;
  z: number;
  radius: number;
  height?: number;
}

/** Something with corners, turned by `turn`. */
interface Block {
  x: number;
  z: number;
  halfX: number;
  halfZ: number;
  height: number;
  turn?: number;
}

export interface Shelter {
  roof: Roof;
  /** How high the top of its roof is at a spot, which is where people stand on it. */
  top: (x: number, z: number) => number;
  /** Half the width and depth of what it stands on, where the ground has to be level. */
  ground: { x: number; z: number };
  /** Its planks, which reach as far as `radius` for a round one. */
  floor: { half: number; depth: number; round?: boolean } | null;
  /** What is a little lower than the planks, as far as that reaches, in front or all around. */
  step: { half: number; depth: number; around?: boolean } | null;
  /** What people walk around, or hop onto. */
  rounds: readonly Round[];
  blocks: readonly Block[];
}

/** How high the planks are, and the step before them. Heights are counted from the highest ground below. */
export const PLANKS = { floor: 0.13, step: -0.02 };
/** As high as anything that nobody gets over. */
const WALL = 9;
const four = (x: number, z: number, radius: number): Round[] =>
  [-1, 1].flatMap((sideX) => [-1, 1].map((sideZ) => ({ x: x * sideX, z: z * sideZ, radius })));
/** Places around the middle, at an angle from the front. */
const around = (angle: number, away: number) => ({ x: sin(angle) * away, z: cos(angle) * away });

/** Open all around, with a bench at the back and what people lean on behind that. */
export const HUT = {
  roof: { half: 2.15, depth: 1.8, ridge: 3.1, eaves: 2.25, falls: 'sides' },
  floor: { half: 1.8, depth: 1.5 },
  step: { half: 1.5, depth: 1.8 },
  posts: { x: 1.6, z: 1.3, radius: 0.1 },
  bench: { half: 1.35, back: -1.22, front: -0.74, height: 0.48 },
  rest: { back: -1.32, front: -1.24 },
} as const;
/** A wide one, with a table and a bench on each side of it. */
export const LONG = {
  roof: { half: 3.3, depth: 2.15, ridge: 3.25, eaves: 2.25, falls: 'front' },
  floor: { half: 2.9, depth: 1.75 },
  step: { half: 2.6, depth: 2.05 },
  posts: { x: 2.65, z: 1.5, radius: 0.1 },
  table: { half: 1.4, depth: 0.38, height: 0.76 },
  bench: { half: 1.35, depth: 0.17, away: 0.92, height: 0.46 },
} as const;
/** Six posts under a pointed roof of straw, with benches between them everywhere but in front, around a stump. */
export const ROUND = {
  roof: { half: 2.55, depth: 2.55, ridge: 3.5, eaves: 2.15, falls: 'around' },
  floor: 2.1,
  step: 2.42,
  posts: { away: 1.86, radius: 0.09 },
  bench: { away: 1.38, half: 0.72, depth: 0.2, height: 0.46 },
  rest: { away: 1.63, half: 0.82, depth: 0.04 },
  stump: { radius: 0.32, height: 0.5 },
} as const;
/** A huge mushroom. */
export const MUSHROOM = {
  roof: { half: 2.35, depth: 2.35, ridge: 2.25, eaves: 1.95, falls: 'around' },
  /** How high its cap is on top. */
  top: 3.25,
  stem: 0.4,
} as const;
/** Its cap is half of a ball, pressed flat: how high its middle is, and how much higher its top. */
export const CAP = { from: MUSHROOM.roof.eaves + 0.12, high: MUSHROOM.top - MUSHROOM.roof.eaves - 0.12 };
/** An old rowing boat, upside down on four posts, with a log below it. */
export const BOAT = {
  roof: { half: 2.75, depth: 1.6, ridge: 2.75, eaves: 2, falls: 'around' },
  posts: { x: 1.45, z: 0.98, radius: 0.085 },
  bench: { half: 1.1, z: -0.5, depth: 0.2, height: 0.42 },
} as const;

/** The hull of the boat: half its width, how low its sides and how high its keel are, at `along` from -1 to 1. */
export const HULL = {
  wide: (along: number) => BOAT.roof.depth * Math.max(0, 1 - Math.abs(along) ** 2.6) ** 0.6,
  side: (along: number) => BOAT.roof.eaves - along ** 2 * 0.1,
  keel: (along: number) => BOAT.roof.ridge - Math.abs(along) ** 3 * 0.42,
  /** How round it is: the power of how much of the way up to the keel is left. */
  round: 0.75,
};
function hullTop(x: number, z: number) {
  const along = Math.max(-1, Math.min(1, x / BOAT.roof.half));
  const [wide, side] = [HULL.wide(along), HULL.side(along)];
  const across = wide ? Math.min(1, Math.abs(z) / wide) : 1;
  return side + (HULL.keel(along) - side) * (1 - across * across) ** (HULL.round / 2);
}

/** How much higher than what it lies on the top of boards and of straw is, and the bundle at the top of the straw. */
const [BOARDS, STRAW] = [0.085, 0.15];
const TIP = { radius: 0.34, high: 0.43 };
/** The top of a roof that is the same everywhere as what's below it, and so much higher. */
const above = (roof: Roof, thick: number) => (x: number, z: number) => bottomOf(roof, x, z) + thick;
const straw = above(ROUND.roof, STRAW);

/** Between which posts there are benches. */
export const ROUND_SIDES = [1, 2, 3, 4, 5].map((side) => (side * Math.PI) / 3);
export const ROUND_POSTS = [0, 1, 2, 3, 4, 5].map((side) => ((side + 0.5) * Math.PI) / 3);

const hut: Shelter = {
  roof: HUT.roof,
  top: above(HUT.roof, BOARDS),
  ground: { x: 1.8, z: 1.5 },
  floor: HUT.floor,
  step: HUT.step,
  rounds: four(HUT.posts.x, HUT.posts.z, HUT.posts.radius),
  blocks: [
    {
      x: 0,
      z: (HUT.bench.back + HUT.bench.front) / 2,
      halfX: HUT.bench.half,
      halfZ: (HUT.bench.front - HUT.bench.back) / 2,
      height: HUT.bench.height,
    },
    // There's no way over it, for those who hop onto the bench
    {
      x: 0,
      z: (HUT.rest.back + HUT.rest.front) / 2,
      halfX: HUT.posts.x,
      halfZ: (HUT.rest.front - HUT.rest.back) / 2,
      height: WALL,
    },
  ],
};

export const SHELTERS: Record<ShelterKind, Shelter> = {
  hut,
  long: {
    roof: LONG.roof,
    top: above(LONG.roof, BOARDS),
    ground: { x: 2.9, z: 1.75 },
    floor: LONG.floor,
    step: { ...LONG.step, around: true },
    rounds: [
      ...four(LONG.posts.x, LONG.posts.z, LONG.posts.radius),
      ...[-1, 1].map((side) => ({ x: 0, z: side * LONG.posts.z, radius: LONG.posts.radius })),
    ],
    blocks: [
      { x: 0, z: 0, halfX: LONG.table.half, halfZ: LONG.table.depth, height: LONG.table.height },
      ...[-1, 1].map((side) => ({
        x: 0,
        z: side * LONG.bench.away,
        halfX: LONG.bench.half,
        halfZ: LONG.bench.depth,
        height: LONG.bench.height,
      })),
    ],
  },
  round: {
    roof: ROUND.roof,
    top: (x, z) => Math.max(straw(x, z), ROUND.roof.ridge + TIP.high * (1 - hypot(x, z) / TIP.radius)),
    ground: { x: 1.9, z: 1.9 },
    floor: { half: ROUND.floor, depth: ROUND.floor, round: true },
    step: { half: ROUND.step, depth: ROUND.step, around: true },
    rounds: [
      ...ROUND_POSTS.map((angle) => ({ ...around(angle, ROUND.posts.away), radius: ROUND.posts.radius })),
      { x: 0, z: 0, ...ROUND.stump },
    ],
    blocks: ROUND_SIDES.flatMap((turn) => [
      {
        ...around(turn, ROUND.bench.away),
        halfX: ROUND.bench.half,
        halfZ: ROUND.bench.depth,
        height: ROUND.bench.height,
        turn,
      },
      { ...around(turn, ROUND.rest.away), halfX: ROUND.rest.half, halfZ: ROUND.rest.depth, height: WALL, turn },
    ]),
  },
  mushroom: {
    roof: MUSHROOM.roof,
    top: (x, z) => CAP.from + CAP.high * Math.sqrt(Math.max(0, 1 - (x * x + z * z) / MUSHROOM.roof.half ** 2)),
    ground: { x: 1.6, z: 1.6 },
    floor: null,
    step: null,
    rounds: [{ x: 0, z: 0, radius: MUSHROOM.stem }],
    blocks: [],
  },
  boat: {
    roof: BOAT.roof,
    top: hullTop,
    ground: { x: 1.6, z: 1.1 },
    floor: null,
    step: null,
    rounds: four(BOAT.posts.x, BOAT.posts.z, BOAT.posts.radius),
    blocks: [{ x: 0, z: BOAT.bench.z, halfX: BOAT.bench.half, halfZ: BOAT.bench.depth, height: BOAT.bench.height }],
  },
};

export const shelterKind = (shape: number): ShelterKind => SHELTER_KINDS[shape] ?? 'hut';

/** How far a spot is from the middle of a roof to its edge, where 1 is right below that. */
function outward({ half, depth, falls }: Roof, x: number, z: number) {
  if (falls === 'around') return hypot(x / half, z / depth);
  if (falls === 'sides') return Math.max(Math.abs(x) / half, Math.abs(z) > depth ? 2 : 0);
  return Math.max(Math.abs(z) / depth, Math.abs(x) > half ? 2 : 0);
}

function bottomOf(roof: Roof, x: number, z: number) {
  return roof.ridge - (roof.ridge - roof.eaves) * Math.min(1, outward(roof, x, z));
}

/** How high the bottom of a roof is above a spot, or null for one that isn't below it or within `margin` of that. */
export function roofOver({ roof }: Shelter, x: number, z: number, margin = 0) {
  const wider = margin ? { ...roof, half: roof.half + margin, depth: roof.depth + margin } : roof;
  if (outward(wider, x, z) > 1) return null;
  return bottomOf(roof, x, z);
}

/** A spot as seen from the middle of a block, along its sides. */
function seenFrom({ x: midX, z: midZ, turn = 0 }: Block, x: number, z: number) {
  const [dx, dz] = [x - midX, z - midZ];
  return { across: dx * cos(turn) - dz * sin(turn), along: dx * sin(turn) + dz * cos(turn) };
}

const reaches = (area: { half: number; depth: number; round?: boolean }, x: number, z: number) =>
  area.round ? hypot(x, z) < area.half : Math.abs(x) < area.half && Math.abs(z) < area.depth;

/** How high the highest there is to stand on below a roof is at a spot, or null for the ground. */
export function floorBelow({ floor, step, rounds, blocks }: Shelter, x: number, z: number) {
  const heights = [
    ...blocks.flatMap((block) => {
      const { across, along } = seenFrom(block, x, z);
      return Math.abs(across) < block.halfX && Math.abs(along) < block.halfZ ? [block.height] : [];
    }),
    ...rounds.flatMap(({ radius, height, ...at }) =>
      height !== undefined && hypot(x - at.x, z - at.z) < radius ? [height] : [],
    ),
  ];
  if (heights.length) return Math.max(...heights);
  if (floor && reaches(floor, x, z)) return PLANKS.floor;
  if (step && (step.around || z > 0) && reaches({ ...step, round: floor?.round ?? false }, x, z)) return PLANKS.step;
  return null;
}

/** The furthest of all ways out in one direction. Whoever is between two things ends up in the middle, and stays there. */
function together(ways: number[]) {
  const [back, ahead] = [Math.min(0, ...ways), Math.max(0, ...ways)];
  return back && ahead ? (back + ahead) / 2 : back + ahead;
}

/** Getting out of one thing can end in another one, so the way out of a corner takes a few tries. */
const TRIES = 8;

/** The way out for someone whose feet are at `y`, `feet` wide down there and `radius` further up, if one is needed. */
export function pushOutOf(shelter: Shelter, x: number, z: number, y: number, feet: number, radius: number) {
  const way = { x: 0, z: 0 };
  for (let i = 0; i < TRIES; i++) {
    const push = pushOnce(shelter, x + way.x, z + way.z, y, feet, radius);
    if (!push) break;
    way.x += push.x;
    way.z += push.z;
  }
  return way.x || way.z ? way : null;
}

function pushOnce({ floor, rounds, blocks }: Shelter, x: number, z: number, y: number, feet: number, radius: number) {
  const pushes: { x: number; z: number }[] = [];
  const fromRound = (round: Round, wide: number) => {
    const [dx, dz] = [x - round.x, z - round.z];
    const far = hypot(dx, dz);
    const depth = round.radius + wide - far;
    if (y >= (round.height ?? WALL) || depth <= 0) return;
    pushes.push(far ? { x: (dx / far) * depth, z: (dz / far) * depth } : { x: depth, z: 0 });
  };
  const fromBlock = (block: Block) => {
    if (y >= block.height) return;
    const { across, along } = seenFrom(block, x, z);
    const [aside, ahead] = [block.halfX + feet - Math.abs(across), block.halfZ + feet - Math.abs(along)];
    if (aside <= 0 || ahead <= 0) return;
    const [outX, outZ] = aside < ahead ? [(across < 0 ? -1 : 1) * aside, 0] : [0, (along < 0 ? -1 : 1) * ahead];
    const { turn = 0 } = block;
    pushes.push({ x: outX * cos(turn) + outZ * sin(turn), z: outZ * cos(turn) - outX * sin(turn) });
  };
  // Those with a height are only as high as feet are
  for (const round of rounds) fromRound(round, round.height === undefined ? radius : feet);
  blocks.forEach(fromBlock);
  // Planks that are too high to step on
  if (floor?.round) fromRound({ x: 0, z: 0, radius: floor.half, height: PLANKS.floor }, feet);
  else if (floor) fromBlock({ x: 0, z: 0, halfX: floor.half, halfZ: floor.depth, height: PLANKS.floor });
  if (!pushes.length) return null;
  return { x: together(pushes.map(({ x }) => x)), z: together(pushes.map(({ z }) => z)) };
}
