import { shelterKind, SHELTERS, TENT, type Prop, type PropKind } from '@campfire/shared';

import { land } from './here';

const { abs, cos, hypot, max, min, PI, sin } = Math;

/** How far the branches of trees reach, and how high they are, in metres. */
const TREES: Partial<Record<PropKind, { reach: number; high: number }>> = {
  pine: { reach: 2, high: 6.4 },
  oak: { reach: 1.9, high: 4.8 },
  birch: { reach: 1.1, high: 5.4 },
  oldTree: { reach: 4.8, high: 9.3 },
  grinningTree: { reach: 1.75, high: 4.1 },
};
/** How far everything else reaches that stands or hangs in the air, or null for as far as players can't walk. */
const REACHES: Partial<Record<PropKind, number | null>> = {
  tent: hypot(TENT.half, TENT.depth),
  // To the ends of its boards
  sign: 0.8,
  table: 0.9,
  rack: null,
  post: null,
  rock: null,
  stone: null,
  wreck: null,
  lighthouse: null,
  // With the lantern on its arm
  lanternPole: 0.9,
  pumpkins: 0.85,
  heart: 1.5,
  heartPole: 0.5,
  balloons: 0.7,
};

/** What's only in the way of what comes out of the ground: how far that reaches. */
const LOW: Partial<Record<PropKind, number>> = { log: 1, campfire: 1 };

interface Obstacle {
  x: number;
  z: number;
  /** How far it is from its middle to its sides, in metres. */
  reach: number;
  /** How high up it ends, for trees. */
  top: number;
}

function obstacleOf({ kind, shape, x, y, z, scale, radius }: Prop): Obstacle | null {
  const tree = TREES[kind];
  if (tree) return { x, z, reach: tree.reach * scale, top: y + tree.high * scale };
  if (kind === 'shelter') {
    const { half, depth } = SHELTERS[shelterKind(shape)].roof;
    return { x, z, reach: hypot(half, depth) * scale, top: 0 };
  }
  const reach = REACHES[kind];
  return reach === undefined ? null : { x, z, reach: reach === null ? radius : reach * scale, top: 0 };
}
/** Everything in the way of what flies, up to so many metres from the middle of the island. */
const obstacles = (within: number, more: readonly Prop[] = []) =>
  [...land.props, ...more].filter(({ x, z }) => hypot(x, z) < within).flatMap((prop) => obstacleOf(prop) ?? []);

/** Tells whether a spot has nothing on or above it for `margin` metres around, up to `within` metres from the middle. */
export function openSky(within: number, margin: number, more: readonly Prop[]) {
  const low = land.props.flatMap(({ kind, x, z, scale }) => {
    const reach = LOW[kind];
    return reach && hypot(x, z) < within + margin ? { x, z, reach: reach * scale } : [];
  });
  const all = [...obstacles(within + margin, more), ...low];
  return (x: number, z: number) => all.every((one) => hypot(x - one.x, z - one.z) > one.reach + margin);
}

/** How steep the way over something is. */
const CLIMB = 1.1;
/** Tells how high something has to fly at a spot to get over all the trees, `above` metres from their tops. */
export function overTrees(within: number, above: number, more: readonly Prop[]) {
  const trees = obstacles(within, more).filter(({ top }) => top > 0);
  return (x: number, z: number) => {
    let height = 0;
    // For everything that flies in every picture, which Math.hypot is too slow for
    for (const one of trees) {
      const away = Math.sqrt((x - one.x) ** 2 + (z - one.z) ** 2);
      height = max(height, one.top + above - away * CLIMB);
    }
    return height;
  };
}

/** A way around the camp is made of this many parts, and this far from the middle at least and at most, in metres. */
const WAY = { parts: 360, from: 4, to: 24, step: 0.25 };
/** How bad it is to fly through something, closer or further away than wanted, and not straight ahead. */
const COSTS = { through: 400, far: 0.15, turn: 0.4 };

/**
 * Ways around the camp for what's `wide` metres from its middle to its sides, which lead around everything that stands
 * there. Each of them stays as close to being `away` metres from the fire as it can.
 */
export function waysAround(aways: readonly number[], wide: number, more: readonly Prop[]) {
  const { parts, from, to, step } = WAY;
  const lanes = Math.round((to - from) / step) + 1;
  const all = obstacles(to + 6, more);
  const costs = Array.from({ length: parts }, (_, part) => {
    const turn = (part / parts) * PI * 2;
    return Float64Array.from({ length: lanes }, (__, lane) => {
      const far = from + lane * step;
      const [x, z] = [sin(turn) * far, cos(turn) * far];
      let cost = 0;
      for (const one of all) {
        // For so many spots, which Math.hypot is too slow for
        const inside = one.reach + wide - Math.sqrt((x - one.x) ** 2 + (z - one.z) ** 2);
        if (inside > 0) cost += COSTS.through * (1 + inside);
      }
      return cost;
    });
  });

  return aways.map((away) => {
    // Three times around, for the one in the middle to end where it started
    let best = new Float64Array(lanes);
    const cameFrom: Int16Array[] = [];
    for (let i = 0; i < parts * 3; i++) {
      const next = new Float64Array(lanes);
      const back = new Int16Array(lanes);
      for (let lane = 0; lane < lanes; lane++) {
        let [least, chosen] = [Infinity, lane];
        for (let other = max(0, lane - 1); other <= min(lanes - 1, lane + 1); other++) {
          const cost = (best[other] ?? 0) + abs(other - lane) * COSTS.turn;
          if (cost < least) [least, chosen] = [cost, other];
        }
        const far = from + lane * step - away;
        next[lane] = least + (costs[i % parts]?.[lane] ?? 0) + far * far * COSTS.far;
        back[lane] = chosen;
      }
      best = next;
      cameFrom.push(back);
    }
    let lane = best.indexOf(min(...best));
    const fars: number[] = Array.from({ length: parts }, () => away);
    for (let i = parts * 3 - 1; i >= parts; i--) {
      if (i < parts * 2) fars[i - parts] = from + lane * step;
      lane = cameFrom[i]?.[lane] ?? lane;
    }
    // Without corners
    const smooth = fars.map((_, i) => {
      let sum = 0;
      for (let k = -ROUNDED; k <= ROUNDED; k++) sum += fars[(i + k + parts) % parts] ?? 0;
      return sum / (ROUNDED * 2 + 1);
    });
    /** Where it is for someone who looks that way from the fire. */
    return (turn: number) => {
      const at = (((turn / (PI * 2)) % 1) + 1) * parts;
      const [part, share] = [Math.floor(at), at % 1];
      const far = (smooth[part % parts] ?? 0) * (1 - share) + (smooth[(part + 1) % parts] ?? 0) * share;
      return { x: sin(turn) * far, z: cos(turn) * far };
    };
  });
}
/** Over how many parts to both sides a way is smoothed. */
const ROUNDED = 3;
