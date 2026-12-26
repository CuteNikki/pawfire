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
/** What else is too high to float over. */
const POSTS = new Set<PropKind>(['sign', 'rack', 'stone', 'lighthouse', 'lanternPole']);

interface Obstacle {
  x: number;
  z: number;
  /** How far it is from its middle to its sides, and how high up it ends, in metres. */
  reach: number;
  top: number;
  isRoof: boolean;
}

function obstacleOf({ kind, shape, x, y, z, scale, radius }: Prop): Obstacle | null {
  const tree = TREES[kind];
  if (tree) return { x, z, reach: tree.reach * scale, top: y + tree.high * scale, isRoof: false };
  if (POSTS.has(kind)) return { x, z, reach: radius, top: y, isRoof: false };
  if (kind === 'tent')
    return { x, z, reach: hypot(TENT.half, TENT.depth) * scale, top: y + TENT.height * scale, isRoof: true };
  if (kind !== 'shelter') return null;
  const { half, depth, ridge } = SHELTERS[shelterKind(shape)].roof;
  return { x, z, reach: hypot(half, depth) * scale, top: y + ridge * scale, isRoof: true };
}
/** Everything in the way of what flies, up to so many metres from the middle of the island. */
const obstacles = (within: number, more: readonly Prop[] = []) =>
  [...land.props, ...more].filter(({ x, z }) => hypot(x, z) < within).flatMap((prop) => obstacleOf(prop) ?? []);

/** Tells whether a spot has nothing above it for `margin` metres around, up to `within` metres from the middle. */
export function openSky(within: number, margin: number) {
  const all = obstacles(within + margin);
  return (x: number, z: number) => all.every((one) => hypot(x - one.x, z - one.z) > one.reach + margin);
}

/** How steep the way over something is. */
const CLIMB = 1.1;
/** Tells how high something has to fly at a spot to get over all the trees, `above` metres from their tops. */
export function overTrees(within: number, above: number) {
  const trees = obstacles(within).filter(({ isRoof }) => !isRoof);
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
const WAY = { parts: 360, from: 4, to: 20, step: 0.25 };
/** How bad it is to fly through trees, over roofs, closer or further away than wanted, and not straight ahead. */
const COSTS = { tree: 400, roof: 5, far: 0.15, turn: 0.4 };

/**
 * Ways around the camp for what's `wide` metres from its middle to its sides. They lead around trees, and over roofs
 * where there's no way around those. Each starts out `away` metres from the fire and stays as close to that as it can.
 */
export function waysAround(aways: readonly number[], wide: number, more: readonly Prop[]) {
  const { parts, from, to, step } = WAY;
  const lanes = Math.round((to - from) / step) + 1;
  const all = obstacles(to + 6, more);
  const spotOf = (part: number, far: number) => {
    const turn = (part / parts) * PI * 2;
    return [sin(turn) * far, cos(turn) * far] as const;
  };
  const costs = Array.from({ length: parts }, (_, part) =>
    Float64Array.from({ length: lanes }, (__, lane) => {
      const [x, z] = spotOf(part, from + lane * step);
      let cost = 0;
      for (const one of all) {
        const inside = one.reach + wide - Math.sqrt((x - one.x) ** 2 + (z - one.z) ** 2);
        if (inside > 0) cost += one.isRoof ? COSTS.roof : COSTS.tree * (1 + inside);
      }
      return cost;
    }),
  );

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
    const smooth = (values: readonly number[], reach: number) =>
      values.map((_, i) => {
        let sum = 0;
        for (let k = -reach; k <= reach; k++) sum += values[(i + k + parts) % parts] ?? 0;
        return sum / (reach * 2 + 1);
      });
    const far = smooth(fars, 3);
    const roofs = all.filter(({ isRoof }) => isRoof);
    const lowest = far.map((one, part) => {
      const [x, z] = spotOf(part, one);
      return max(
        0,
        ...roofs.map(({ x: roofX, z: roofZ, reach, top }) => {
          const beside = max(0, hypot(x - roofX, z - roofZ) - reach - wide);
          return top + wide - beside * CLIMB;
        }),
      );
    });
    /** Where it is for someone who looks that way from the fire, and how high it has to be there at least. */
    return (turn: number) => {
      const at = (((turn / (PI * 2)) % 1) + 1) * parts;
      const [part, share] = [Math.floor(at), at % 1];
      const mix = (values: readonly number[]) =>
        (values[part % parts] ?? 0) * (1 - share) + (values[(part + 1) % parts] ?? 0) * share;
      const distance = mix(far);
      return { x: sin(turn) * distance, z: cos(turn) * distance, lowest: mix(lowest) };
    };
  });
}
