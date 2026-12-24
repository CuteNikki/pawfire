import type { Season } from './season';
import { CAMPFIRE, terrainHeight, type Prop, type PropKind } from './world';

/** What only stands at the camp for part of the year. */
function extra(kind: PropKind, x: number, z: number, radius: number, scale = 1): Prop {
  // Everything looks towards the fire
  const rotation = Math.atan2(CAMPFIRE.x - x, CAMPFIRE.z - z);
  return { kind, x, z, y: terrainHeight(x, z), radius, rotation, scale, shape: 0 };
}

const SNOWMAN = extra('snowman', -4.9, 2.7, 0.42);
/** Presents lie around it. */
export const CHRISTMAS_TREE = extra('christmasTree', 0.15, -7, 0.95, 0.95);
/** Candy canes that hold up the lights, around the camp from the left tent to the right one. */
export const CANES = [
  extra('cane', -6.7, -0.3, 0.1),
  extra('cane', -4.7, 5, 0.1),
  extra('cane', 4.7, 5, 0.1),
  extra('cane', 6.7, -0.2, 0.1),
] as const;

const EXTRAS: Partial<Record<Season, readonly Prop[]>> = {
  winter: [SNOWMAN],
  christmas: [SNOWMAN, CHRISTMAS_TREE, ...CANES],
};
const NONE: readonly Prop[] = [];

/** Only players walk into these. The server lets them be anywhere, as it's their season and not their reach. */
export const extrasIn = (season: Season) => EXTRAS[season] ?? NONE;
