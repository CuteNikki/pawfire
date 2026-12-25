import { cos, hypot, sin } from './exact';
import type { HangoutKind } from './hangouts';
import { makeNoise } from './noise';
import { smoothstep, type Point } from './props';
import { between } from './random';

/** What makes islands of one size different from others. */
export interface Plan {
  /** Half the width of the square that holds it with its shallows, in metres. */
  half: number;
  /** How much land there is, in square metres. */
  area: number;
  /** The round piece of land the camp is on. */
  core: number;
  /** How many arms of land it has. */
  arms: readonly [number, number];
  /** Level ground around the fire: all of it up to here, and nothing of it from there on. */
  level: readonly [number, number];
  /** How far from the fire the river is at least, and how far where it comes closest. */
  river: readonly [number, number];
  hills: readonly [number, number];
  docks: number;
  bridges: number;
  /** How far the bare ground around the fire reaches, in metres. */
  clearing: number;
  /** How much further apart everything stands at the camp than usual. */
  wider: number;
  /** How far from the fire players start, in metres. */
  spawn: number;
  /** The same for the signs, where ways leave the camp. */
  signs: number;
  /** More logs around the fire, and how far away. */
  seats: { count: number; away: number } | null;
  /** Its smaller camps. */
  hangouts: readonly HangoutKind[];
  /** How many roofs there are by the fire at most, and whether there's only one of each kind on the whole island. */
  roofs: { fire: number; unique: boolean };
}

interface Round extends Point {
  radius: number;
}

/** How softly round pieces of land grow together, in metres. */
const SOFT = 9;
/** How far the coast wanders in and out, in metres: in long curves and in short ones. */
const WANDERS = { far: 11, long: 27, near: 4.5, short: 9.5 };

/** At the edge of its square it's at least this far to the coast, in metres. */
const EDGE = 32;

/** The smaller of two distances, rounded off where they are nearly the same. */
function softMin(a: number, b: number, soft: number) {
  const h = Math.max(0, soft - Math.abs(a - b)) / soft;
  return Math.min(a, b) - (h * h * soft) / 4;
}

const area = (inside: (x: number, z: number) => boolean, half: number, step = 4) => {
  let count = 0;
  for (let x = -half; x <= half; x += step) for (let z = -half; z <= half; z += step) if (inside(x, z)) count++;
  return count * step * step;
};

/** Where a line from the middle outwards last crosses the coast. */
export function lastShore(shore: (x: number, z: number) => number, angle: number, half: number) {
  for (let distance = half; distance > 0; distance -= 1) {
    if (shore(sin(angle) * distance, cos(angle) * distance) < 0) return distance;
  }
  return 0;
}

/**
 * The shape of an island: about how many metres a spot is from its coast, below 0 on land. It's made of round pieces
 * of land in a few arms that grow into each other, with coves cut out of it, and a coast that wanders.
 */
export function makeCoast(random: () => number, plan: Plan) {
  const { half, core } = plan;
  const far = half - 34;
  const arms: Round[] = [];
  const count = Math.round(between(random, ...plan.arms));
  const start = random() * Math.PI * 2;
  for (let arm = 0; arm < count; arm++) {
    let turn = start + ((arm + between(random, -0.28, 0.28)) / count) * Math.PI * 2;
    let [x, z] = [sin(turn) * core * 0.5, cos(turn) * core * 0.5];
    const bend = between(random, -0.75, 0.75);
    const pieces = Math.floor(between(random, 1, 4.6));
    for (let i = 0; i < pieces; i++) {
      const radius = between(random, 10, 21) * (1 - i * 0.1);
      const stride = radius * between(random, 0.75, 1.25) + 5;
      x += sin(turn) * stride;
      z += cos(turn) * stride;
      turn += bend + between(random, -0.3, 0.3);
      arms.push({ x, z, radius });
    }
  }
  // Stretched until it's as big as it should be, apart from the camp's own piece
  const noises = [makeNoise(Math.floor(random() * 2 ** 31)), makeNoise(Math.floor(random() * 2 ** 31))] as const;
  let land: Round[] = [];
  let cuts: Round[] = [];
  let islets: Round[] = [];
  const shore = (x: number, z: number) => {
    const wander =
      (noises[0](x / WANDERS.long, z / WANDERS.long) - 0.5) * 2 * WANDERS.far +
      (noises[1](x / WANDERS.short, z / WANDERS.short) - 0.5) * 2 * WANDERS.near;
    let distance = hypot(x, z) - core;
    for (const one of land) distance = softMin(distance, hypot(x - one.x, z - one.z) - one.radius, SOFT);
    // Less of it at the camp, which needs its room
    distance += wander * smoothstep(core * 0.5, core * 1.1, hypot(x, z));
    for (const cut of cuts) distance = -softMin(-distance, hypot(x - cut.x, z - cut.z) - cut.radius, SOFT * 0.8);
    for (const islet of islets)
      distance = Math.min(distance, hypot(x - islet.x, z - islet.z) - islet.radius + wander * 0.3);
    // Whatever happens, it ends in time
    return Math.max(distance, Math.max(Math.abs(x), Math.abs(z)) - half + EDGE);
  };
  let scale = 1;
  for (let i = 0; i < 5; i++) {
    land = arms.map((one) => {
      const reach = hypot(one.x, one.z) * scale;
      const radius = one.radius * scale;
      const pull = Math.min(1, (far - radius) / Math.max(1, reach));
      return { x: one.x * scale * pull, z: one.z * scale * pull, radius };
    });
    // Not all of the way at once, or it goes too far
    scale *= 1 + (Math.min(1.3, Math.sqrt(plan.area / area((x, z) => shore(x, z) < -3, half))) - 1) * 0.9;
  }

  const coves: Round[] = [];
  for (let left = Math.round(between(random, 1, 3)); left > 0; left--) {
    const turn = random() * Math.PI * 2;
    const reach = lastShore(shore, turn, half);
    const radius = between(random, 7, 14);
    if (reach - radius < core + 6) continue;
    coves.push({ x: sin(turn) * reach, z: cos(turn) * reach, radius });
  }
  cuts = coves;
  const small: Round[] = [];
  for (let left = Math.round(between(random, 0, 3)); left > 0; left--) {
    const turn = random() * Math.PI * 2;
    const radius = between(random, 6, 9);
    const reach = lastShore(shore, turn, half) + radius + between(random, 8, 15);
    if (reach < half - 32) small.push({ x: sin(turn) * reach, z: cos(turn) * reach, radius });
  }
  islets = small;
  return shore;
}
