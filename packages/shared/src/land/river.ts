import { atan2, cos, hypot, sin } from '../math/exact';
import { makeNoise, type Noise } from '../math/noise';
import { between } from '../math/random';
import type { Plan } from './coast';
import type { Field } from './field';
import { smoothstep, type Point } from './props';

/** How far apart the spots are that its middle goes through, in metres. */
const STEP = 2.5;
/** Half its width, in metres: where it's narrow and where it's wide. */
const WIDTH = { narrow: 1.8, wide: 3.9, mouth: 4.8, bridge: 2.6 };
/** How far its edges, and those of a pond, are from smooth, in metres, and how wide the waves of that are. */
const UNEVEN = { river: 1.7, waves: 5, pond: 5.5, bays: 7.5, fine: 0.8, ripples: 2.2 };
/** Where a pond and its brook meet, their edges run into each other over this many metres. */
const MEETS = 4;
/** How far below the sea its bed is. Players can wade through it, and fish can swim in it. */
const BED = 0.72;
/** How far its banks go up beside the water, in metres, and how far next to a bridge. */
const BANKS = { steep: 2.6, gentle: 8.5, wide: 13, bridge: 2.5 };

/**
 * This close to the coast, in metres, a river turns to the sea, for as much of that as it can on each metre. It doesn't
 * flow `along` it for longer than that before it's there.
 */
const COAST = { near: 17, there: 9, turns: 0.16, along: 32 };

/** Nobody asks about anything further away from it than this, in metres. */
const REACH = 24;
const SQUARE = 8;

interface Bend extends Point {
  /** Half its width there. */
  width: number;
  /** How far it's from its beginning, in metres. */
  along: number;
  /** Which way it flows. */
  turn: number;
}

/** A river, or the brook that comes out of a pond, as the spots its middle goes through. */
export class River {
  private squares = new Map<number, number[]>();

  constructor(
    readonly bends: readonly Bend[],
    /** Where it begins, if that isn't the sea. */
    readonly pond: (Point & { radius: number }) | null,
    private noise: Noise,
  ) {}

  get length() {
    return this.bends.at(-1)?.along ?? 0;
  }

  /** Which of its pieces are close enough to matter in a square of `SQUARE` metres. */
  private closeTo(x: number, z: number) {
    const [column, row] = [Math.floor(x / SQUARE), Math.floor(z / SQUARE)];
    const key = (column + 512) * 1024 + row + 512;
    const known = this.squares.get(key);
    if (known) return known;
    const [middleX, middleZ] = [(column + 0.5) * SQUARE, (row + 0.5) * SQUARE];
    const pieces = this.bends.flatMap((bend, i) =>
      i && hypot(bend.x - middleX, bend.z - middleZ) < REACH + SQUARE ? [i] : [],
    );
    this.squares.set(key, pieces);
    return pieces;
  }

  /** How far a spot is from its middle, below 0 on its left, and where along it that is. Null if it's far away. */
  near(x: number, z: number) {
    const { bends } = this;
    let [least, piece, part, left] = [Infinity, 0, 0, false];
    for (const i of this.closeTo(x, z)) {
      const [a, b] = [bends[i - 1], bends[i]];
      if (!a || !b) continue;
      const [dx, dz] = [b.x - a.x, b.z - a.z];
      const at = Math.min(1, Math.max(0, ((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz)));
      const [px, pz] = [x - a.x - dx * at, z - a.z - dz * at];
      const square = px * px + pz * pz;
      if (square < least) [least, piece, part, left] = [square, i, at, dx * pz - dz * px < 0];
    }
    const [a, b] = [bends[piece - 1], bends[piece]];
    if (!a || !b) return null;
    return {
      distance: Math.sqrt(least) * (left ? -1 : 1),
      along: a.along + (b.along - a.along) * part,
      width: a.width + (b.width - a.width) * part,
    };
  }

  /** How far a spot is from its water, below 0 in it, and how far its banks go up there. */
  bank(x: number, z: number, bridges: readonly Point[]) {
    const near = this.near(x, z);
    const { pond } = this;
    const wave = (wide: number, part: number) => this.noise(x / wide + part * 100, z / wide) - 0.5;
    // Bridges are all equally long, so it's calm and not too wide below them
    const free = smoothstep(6, 12, Math.min(Infinity, ...bridges.map((one) => hypot(one.x - x, one.z - z))));
    const { river, waves, pond: lobes, bays, fine, ripples } = UNEVEN;
    const small = wave(ripples, 1) * fine;
    let away = REACH;
    if (near) {
      const width = Math.min(near.width, WIDTH.bridge) * (1 - free) + near.width * free;
      away = Math.abs(near.distance) - width + (wave(waves, 2) * river + small) * free;
    }
    if (pond) {
      const shore = hypot(x - pond.x, z - pond.z) - pond.radius + wave(bays, 3) * lobes + small;
      const apart = Math.max(0, 1 - Math.abs(away - shore) / MEETS);
      away = Math.min(away, shore) - (apart * apart * MEETS) / 4;
    }
    // Grass down to the water in some places, and sand in others
    const gentle = BANKS.steep + (BANKS.gentle - BANKS.steep) * this.noise(x / BANKS.wide, z / BANKS.wide + 400);
    return { away, banks: BANKS.bridge + (gentle - BANKS.bridge) * free };
  }

  /** Cuts its way through land of some height. */
  carve(height: number, away: number, banks: number) {
    const bed = -BED * smoothstep(0, 1.5, -away);
    return height <= bed ? height : bed + (height - bed) * smoothstep(0, banks, away);
  }
}

/** Follows the river from a spot, in bends, until it's in the sea or as long as it may be. */
function follow(
  shore: (x: number, z: number) => number,
  wind: (along: number) => number,
  start: Point,
  turn: number,
  least: number,
  most: number,
) {
  const spots: Point[] = [];
  let { x, z } = start;
  let close = 0;
  for (let along = STEP; along < most; along += STEP) {
    turn += wind(along) * STEP;
    // Around the camp, not through it
    const [far, out] = [hypot(x, z), atan2(x, z)];
    if (far < least + 5) {
      const side = sin(turn - out) < 0 ? -1 : 1;
      const wanted = out + side * (Math.PI / 2 - 0.35);
      turn += atan2(sin(wanted - turn), cos(wanted - turn)) * smoothstep(least + 5, least, far) * 0.6;
    }
    // Straight into the sea once it's close, or it would flow along the beach
    const near = smoothstep(-COAST.near, -COAST.there, shore(x, z));
    if (near > 0) {
      const sea = atan2(shore(x + 3, z) - shore(x - 3, z), shore(x, z + 3) - shore(x, z - 3));
      const off = atan2(sin(sea - turn), cos(sea - turn));
      const most = COAST.turns * STEP * near;
      turn += Math.min(most, Math.max(-most, off));
      close += STEP;
      if (close > COAST.along) return { spots, reaches: false };
    }
    x += sin(turn) * STEP;
    z += cos(turn) * STEP;
    spots.push({ x, z });
    if (shore(x, z) > 5) return { spots, reaches: true };
  }
  return { spots, reaches: false };
}

/** Lets a river flow past the camp and into the sea at both of its ends, or out of a pond at one of them. */
export function makeRiver(random: () => number, coast: Field, plan: Plan) {
  const [least, closest] = plan.river;
  const shore = (x: number, z: number) => coast.get(x, z);
  const hasPond = random() < 0.4;
  let best: { river: River; score: number } | null = null;
  for (let attempt = 0; attempt < 80; attempt++) {
    const out = random() * Math.PI * 2;
    const reach = between(random, least + 2, closest);
    const start = { x: sin(out) * reach, z: cos(out) * reach };
    if (shore(start.x, start.z) > -13) continue;
    const noise = makeNoise(Math.floor(random() * 2 ** 31));
    const curl = between(random, 0.05, 0.085);
    const wind = (way: number) => (along: number) => (noise(along / 11, way * 9) - 0.5) * 2 * curl * 1.6;
    const flows = out + Math.PI / 2 + between(random, -0.45, 0.45);
    const down = follow(shore, wind(1), start, flows, least, 150);
    const up = follow(shore, wind(2), start, flows + Math.PI, least, hasPond ? between(random, 9, 22) : 150);
    if (!down.reaches || (!hasPond && !up.reaches)) continue;
    const source = up.spots.at(-1) ?? start;
    if (hasPond && (up.reaches || shore(source.x, source.z) > -15 || hypot(source.x, source.z) < least + 8)) continue;
    const spots = [...up.spots.toReversed(), start, ...down.spots];
    // Not twice through the same place
    const isTangled = spots.some((a, i) => spots.some((b, j) => j > i + 9 && hypot(a.x - b.x, a.z - b.z) < 15));
    if (isTangled) continue;
    const onLand = spots.filter(({ x, z }) => shore(x, z) < -6).length * STEP;
    const score = Math.min(onLand, 95) + random() * 12;
    if (best && score < best.score) continue;
    const wide = makeNoise(Math.floor(random() * 2 ** 31));
    const bends = spots.map(({ x, z }, i): Bend => {
      const [a, b] = [spots[Math.max(0, i - 1)] ?? start, spots[Math.min(spots.length - 1, i + 1)] ?? start];
      const width = WIDTH.narrow + (WIDTH.wide - WIDTH.narrow) * wide(i / 5, 0);
      return {
        x,
        z,
        along: i * STEP,
        width: width + (WIDTH.mouth - width) * smoothstep(-12, 2, shore(x, z)),
        turn: atan2(b.x - a.x, b.z - a.z),
      };
    });
    const pond = hasPond ? { ...source, radius: between(random, 5.5, 8) } : null;
    best = { river: new River(bends, pond, makeNoise(Math.floor(random() * 2 ** 31))), score };
  }
  return best?.river ?? null;
}
