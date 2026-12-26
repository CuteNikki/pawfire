import { atan2 } from './exact';
import { CAMPFIRE, type Land } from './land';
import type { Point, Prop, PropKind } from './props';
import type { Season } from './season';

/** What only stands at a camp for part of the year. */
export class Extras {
  private bySeason: Partial<Record<Season, readonly Prop[]>>;

  constructor(land: Land) {
    const extra = (kind: PropKind, spot: Point, radius: number, scale = 1): Prop => {
      // Everything looks towards the fire
      return land.place(kind, spot, radius, atan2(CAMPFIRE.x - spot.x, CAMPFIRE.z - spot.z), scale);
    };
    // Every season has the same few spots, which the ways and the tables leave free
    const { tree, snowman: beside, canes } = land.winter;
    /** What holds up the lights, around the camp from the left tent to the right one. */
    const poles = (kind: PropKind) => canes.map((spot) => extra(kind, spot, 0.1));
    const snowman = extra('snowman', beside, 0.42);
    const christmas = [snowman, extra('christmasTree', tree, 0.95, 0.95), ...poles('cane')];
    this.bySeason = {
      winter: [snowman],
      valentines: [extra('balloons', beside, 0.25), extra('heart', tree, 0.2), ...poles('heartPole')],
      easter: [extra('eggBasket', beside, 0.55), extra('eggTree', tree, 0.25), ...poles('ribbonPole')],
      halloween: [extra('pumpkins', beside, 0.6), extra('grinningTree', tree, 0.45), ...poles('lanternPole')],
      christmas,
      newyear: christmas,
    };
  }

  /** Only players walk into these. The server lets them be anywhere, as it's their season and not their reach. */
  in(season: Season) {
    return this.bySeason[season] ?? NONE;
  }
}
const NONE: readonly Prop[] = [];
