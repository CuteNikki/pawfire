import { landOf, type CampDetails, type Land, type LandSeed } from '@campfire/shared';

import { RateLimit } from '../rate-limit';
import type { Camp } from './camp';

/** How many islands a camp can have right after each other, and in how many ms it gets as many again. */
const PICKS = [5, 15_000] as const;
/** After a camp went to another island, the server does everything else for this many times as long before the next one does. */
const RESTS = 2;

/** Makes an island without the server having to wait for that. Null if that didn't work. */
export type MakeIsland = (seed: LandSeed) => Promise<Land | null>;
type Picked = Pick<CampDetails, 'island' | 'seed'>;

/**
 * Which camps go to another island next. They're made one after the other, and whoever picks one after the other quickly gets the
 * last one.
 */
export class Islands {
  private wanted = new Map<Camp, Picked>();
  /** What each owner said last, to know when they only say it again. */
  private last = new WeakMap<Camp, CampDetails>();
  private picks = new WeakMap<Camp, RateLimit>();
  private restsUntil = -Infinity;
  /** Whether one is being made. */
  private isMaking = false;

  /** Without `make`, the server does nothing else while it makes one. */
  constructor(
    private now: () => number,
    private make: MakeIsland | null = null,
  ) {}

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
    if (this.isMaking || now < this.restsUntil) return;
    for (const [camp, wanted] of this.wanted) {
      const picks = this.picks.get(camp) ?? new RateLimit(...PICKS, now);
      this.picks.set(camp, picks);
      if (!picks.take(now)) continue;
      // Nobody needs one where nobody is
      if (this.make && camp.size) void this.bring(camp, wanted, this.make);
      else this.move(camp, wanted);
      return;
    }
  }

  private async bring(camp: Camp, picked: Picked, make: MakeIsland) {
    this.isMaking = true;
    const land = await make(landOf(picked));
    this.isMaking = false;
    // They may rather want to stay by now
    if (!this.wanted.has(camp)) return;
    camp.prepare(land);
    this.move(camp, picked);
  }

  private move(camp: Camp, picked: Picked) {
    const began = this.now();
    const next = this.wanted.get(camp);
    this.wanted.delete(camp);
    // Another one may have been picked meanwhile, which comes after those of everyone else
    if (next && !Bun.deepEquals(next, picked)) this.wanted.set(camp, next);
    camp.change({ ...camp.about, ...picked }, []);
    const done = this.now();
    this.restsUntil = done + (done - began) * RESTS;
  }
}
