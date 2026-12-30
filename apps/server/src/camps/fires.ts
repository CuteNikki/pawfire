import { KINDLE_REACH, type Land, type Player } from '@campfire/shared';

import type { Crowd } from './crowd';

/**
 * How close someone has to be for a smaller fire to go on burning, in metres, and how long it does after everyone has
 * left, in ms. The one in the middle never goes out.
 */
const KEPT = { near: 14, after: 15_000 };

/** The fires of a camp: the one in the middle always burns, and the smaller ones after someone has lit them. */
export class Fires {
  /** The smaller fires that burn, and when someone was last there. */
  private lit = new Map<number, number>();

  constructor(
    private crowd: Crowd,
    private land: () => Land,
    private now: () => number,
  ) {}

  /** Which of the smaller ones burn. */
  get burning() {
    return [...this.lit.keys()];
  }

  clear() {
    this.lit.clear();
  }

  burns(fire: number) {
    return fire === 0 || this.lit.has(fire);
  }

  kindle({ pose }: Player) {
    const fire = this.land().fireNear(pose.x, pose.z);
    const index = this.land().fires.indexOf(fire);
    const near = Math.hypot(pose.x - fire.x, pose.z - fire.z) < KINDLE_REACH;
    if (!near || !pose.grounded || this.burns(index)) return;
    this.lit.set(index, this.now());
    this.crowd.broadcast({ type: 'fire', fire: index, lit: true });
  }

  /** Smaller fires go out a while after everyone has left. */
  burnDown() {
    const now = this.now();
    for (const [index, seen] of this.lit) {
      const fire = this.land().fires[index];
      const isKept = this.crowd
        .values()
        .some(
          ({ player: { pose }, hidden }) => !hidden && fire && Math.hypot(pose.x - fire.x, pose.z - fire.z) < KEPT.near,
        );
      if (isKept) this.lit.set(index, now);
      else if (now - seen > KEPT.after) {
        this.lit.delete(index);
        this.crowd.broadcast({ type: 'fire', fire: index, lit: false });
      }
    }
  }
}
