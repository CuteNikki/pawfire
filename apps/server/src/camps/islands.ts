import type { CampDetails } from '@campfire/shared';

import { RateLimit } from '../rate-limit';
import type { Camp } from './camp';

/** How many islands a camp can have right after each other, and in how many ms it gets as many again. */
const PICKS = [5, 15_000] as const;
/** After making an island, the server does everything else for this many times as long before it makes the next one. */
const RESTS = 2;

/**
 * Which camps go to another island next. Making one takes a third of a second, in which the server does nothing else. So
 * they're made one after the other, and whoever picks one after the other quickly gets the last one.
 */
export class Islands {
  private wanted = new Map<Camp, CampDetails>();
  private picks = new WeakMap<Camp, RateLimit>();
  private restsUntil = -Infinity;

  constructor(private now: () => number) {}

  /** What a camp will soon be like, or null if nobody waits for that. */
  wantedAt(camp: Camp) {
    return this.wanted.get(camp) ?? null;
  }

  /** Takes a camp to the island its owner wants, now or soon. False if it stays where it is, and only the rest changes. */
  pick(camp: Camp, details: CampDetails) {
    const { island, seed } = camp.about;
    if (details.island === island && details.seed === seed) {
      this.wanted.delete(camp);
      return false;
    }
    this.wanted.set(camp, details);
    this.goOn();
    return true;
  }

  /** For calling again and again: the next one whose turn it is. */
  goOn() {
    const now = this.now();
    if (now < this.restsUntil) return;
    for (const [camp, details] of this.wanted) {
      const picks = this.picks.get(camp) ?? new RateLimit(...PICKS, now);
      this.picks.set(camp, picks);
      if (!picks.take(now)) continue;
      this.wanted.delete(camp);
      camp.change(details, []);
      const done = this.now();
      this.restsUntil = done + (done - now) * RESTS;
      return;
    }
  }
}
