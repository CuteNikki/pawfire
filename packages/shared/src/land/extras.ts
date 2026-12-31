import { atan2 } from '../math/exact';
import type { Season } from '../sky/season';
import { CAMPFIRE, type Land } from './land';
import { beside, type Point, type Prop, type PropKind } from './props';

/** An arch to walk through: how far its feet are from its middle, and how thick they are, in metres. */
export const ARCH = { half: 1.35, foot: 0.25 };

/** What only stands at a camp for part of the year. */
export class Extras {
  private bySeason: Partial<Record<Season, readonly Prop[]>>;

  constructor(land: Land) {
    const extra = (kind: PropKind, spot: Point, radius: number, scale = 1): Prop => {
      // Everything looks towards the fire
      return land.place(kind, spot, radius, atan2(CAMPFIRE.x - spot.x, CAMPFIRE.z - spot.z), scale);
    };
    // Every season has the same few spots, which the ways and the tables leave free
    const { tree, snowman: corner, canes } = land.winter;
    /** What holds up the lights, around the camp from the left tent to the right one. */
    const poles = (kind: PropKind) => canes.map((spot) => extra(kind, spot, 0.1));
    const snowman = extra('snowman', corner, 0.42);
    const christmas = [snowman, extra('christmasTree', tree, 0.95, 0.95), ...poles('cane')];
    const heading = atan2(CAMPFIRE.x - tree.x, CAMPFIRE.z - tree.z);
    const arch = [-ARCH.half, ARCH.half].map((aside, foot) =>
      land.place('arch', beside(tree, heading, 0, aside), ARCH.foot, heading, 1, foot),
    );
    this.bySeason = {
      winter: [snowman],
      valentines: [extra('balloons', corner, 0.25), extra('heart', tree, 0.2), ...poles('heartPole')],
      easter: [extra('eggBasket', corner, 0.55), extra('eggTree', tree, 0.45), ...poles('ribbonPole')],
      pride: [extra('balloons', corner, 0.25), ...arch, ...poles('flagPole')],
      halloween: [extra('pumpkins', corner, 0.6), extra('grinningTree', tree, 0.52, 1.15), ...poles('lanternPole')],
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
