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
  private wanted = new Map<Camp, Pick<CampDetails, 'island' | 'seed'>>();
  /** What each owner said last, to know when they only say it again. */
  private last = new WeakMap<Camp, CampDetails>();
  private picks = new WeakMap<Camp, RateLimit>();
  private restsUntil = -Infinity;

  constructor(private now: () => number) {}

  /** The island that a camp will soon be on, or null if nobody waits for that. */
  wantedAt(camp: Camp) {
    return this.wanted.get(camp) ?? null;
  }

  /** Does what a camp's owner wants: `change` right away with everything but the island, and that one now or soon. */
  pick(camp: Camp, details: CampDetails, change: (details: CampDetails) => void) {
    const { island, seed } = camp.about;
    const isElsewhere = details.island !== island || details.seed !== seed;
    const rest = { ...details, island, seed };
    const isRepeated = Bun.deepEquals(this.last.get(camp), details);
    this.last.set(camp, details);
    const isRestSame = Bun.deepEquals({ ...camp.about, ...rest }, camp.about);
    if (!isElsewhere || !isRestSame) change(rest);
    if (isElsewhere) this.wanted.set(camp, { island: details.island, seed: details.seed });
    // Older games send the island they know with everything, so they only want to stay there if that's all they say, and not again
    else if (isRestSame && !isRepeated) this.wanted.delete(camp);
    this.goOn();
  }

  /** For calling again and again: the next one whose turn it is. */
  goOn() {
    const now = this.now();
    if (now < this.restsUntil) return;
    for (const [camp, wanted] of this.wanted) {
      const picks = this.picks.get(camp) ?? new RateLimit(...PICKS, now);
      this.picks.set(camp, picks);
      if (!picks.take(now)) continue;
      this.wanted.delete(camp);
      camp.change({ ...camp.about, ...wanted }, []);
      const done = this.now();
      this.restsUntil = done + (done - now) * RESTS;
      return;
    }
  }
}
