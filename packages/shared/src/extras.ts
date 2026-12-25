import { atan2 } from './exact';
import { CAMPFIRE, SPOTS, type Land } from './land';
import type { Point, Prop, PropKind } from './props';
import type { Season } from './season';

/** What only stands at a camp for part of the year. */
export class Extras {
  readonly snowman: Prop;
  /** Presents lie around it. */
  readonly tree: Prop;
  /** Candy canes that hold up the lights, around the camp from the left tent to the right one. */
  readonly canes: readonly Prop[];
  private bySeason: Partial<Record<Season, readonly Prop[]>>;

  constructor(land: Land) {
    const extra = (kind: PropKind, spot: Point, radius: number, scale = 1): Prop => {
      const at = land.atCamp(spot);
      // Everything looks towards the fire
      return land.place(kind, at, radius, atan2(CAMPFIRE.x - at.x, CAMPFIRE.z - at.z), scale);
    };
    this.snowman = extra('snowman', SPOTS.snowman, 0.42);
    this.tree = extra('christmasTree', SPOTS.tree, 0.95, 0.95);
    this.canes = SPOTS.canes.map((spot) => extra('cane', spot, 0.1));
    this.bySeason = { winter: [this.snowman], christmas: [this.snowman, this.tree, ...this.canes] };
  }

  /** Only players walk into these. The server lets them be anywhere, as it's their season and not their reach. */
  in(season: Season) {
    return this.bySeason[season] ?? NONE;
  }
}
const NONE: readonly Prop[] = [];
