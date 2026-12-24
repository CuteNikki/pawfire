import { between } from './random';
import { isOverDock, terrainHeight, type Point } from './world';

export const CATCHES = [
  'minnow',
  'perch',
  'mackerel',
  'clownfish',
  'pufferfish',
  'starfish',
  'boot',
  'tuna',
  'goldfish',
  'blahaj',
] as const;
export type CatchKind = (typeof CATCHES)[number];

/** Something that was pulled out of the water. */
export interface Catch {
  kind: CatchKind;
  /** Its length in centimetres. */
  size: number;
  /** Which color and style it comes in, below `STYLES`. */
  style: number;
}

/** Divisible by everything up to 6, so that every number of styles gets an even share. */
export const STYLES = 60;

interface CatchInfo {
  name: string;
  /** How often it bites, next to the others. */
  chance: number;
  size: readonly [min: number, max: number];
  /** Worth some extra joy. */
  rare?: boolean;
}

/** What people lose in the sea, by style. */
const SHOES = ['Old boot', 'Rain boot', 'Sneaker'] as const;

export const CATCH_INFO: Record<CatchKind, CatchInfo> = {
  minnow: { name: 'Minnow', chance: 24, size: [5, 11] },
  perch: { name: 'Perch', chance: 20, size: [14, 32] },
  mackerel: { name: 'Mackerel', chance: 18, size: [22, 45] },
  clownfish: { name: 'Clownfish', chance: 11, size: [7, 13] },
  pufferfish: { name: 'Pufferfish', chance: 8, size: [18, 36] },
  starfish: { name: 'Starfish', chance: 8, size: [10, 22] },
  boot: { name: 'Old boot', chance: 6, size: [26, 31] },
  tuna: { name: 'Tuna', chance: 4, size: [70, 140], rare: true },
  goldfish: { name: 'Golden fish', chance: 1, size: [20, 40], rare: true },
  // A secret: don't list it anywhere before someone has caught it
  blahaj: { name: 'Blåhaj', chance: 0.5, size: [100, 100], rare: true },
};

/** How far someone can cast, in metres, and what else that has to do with. */
export const CAST_REACH = 6;
/** How deep the water has to be for fish. */
const FISH_DEPTH = 0.4;
/** How long there is to reel in once something bites, in ms. */
export const BITE_TIME = 1400;

export const hasFish = ({ x, z }: Point) => terrainHeight(x, z) < -FISH_DEPTH && !isOverDock(x, z);

/** Who's on the hook. */
export function pickCatch(random: () => number): Catch {
  const total = CATCHES.reduce((sum, kind) => sum + CATCH_INFO[kind].chance, 0);
  let left = random() * total;
  const kind = CATCHES.find((one) => (left -= CATCH_INFO[one].chance) < 0) ?? 'minnow';
  // Big ones are rarer than small ones
  const [min, max] = CATCH_INFO[kind].size;
  return {
    kind,
    size: Math.round(min + (max - min) * between(random, 0, 1) ** 1.6),
    style: Math.floor(random() * STYLES),
  };
}

export const nameOf = ({ kind, style }: Catch) =>
  kind === 'boot' ? (SHOES[style % SHOES.length] ?? SHOES[0]) : CATCH_INFO[kind].name;
