import { createRandom } from '@campfire/shared';

/** A number out of anything, the same one on every screen. */
export function seedOf(...parts: readonly (string | number)[]) {
  let hash = 0x811c9dc5;
  for (const char of parts.join(' ')) hash = Math.imul(hash ^ (char.codePointAt(0) ?? 0), 0x01000193);
  return hash >>> 0;
}

/** One number between 0 and 1 for that, always the same. */
export const chanceOf = (...parts: readonly (string | number)[]) => createRandom(seedOf(...parts))();

/** What's on at some time. */
export interface Turn {
  /** Which of them it is. */
  which: number;
  /** How many there were before it, which no other turn shares. */
  count: number;
  /** Between 0 and 1, for anything else that's up to chance about it. */
  chance: number;
  /** For how long it has been on, in seconds. */
  since: number;
}

/**
 * Goes through several things over and over, in another order every time, and never the same one twice in a row. What's on
 * only depends on the time and the seed, so everyone who has these sees the same, whenever they start to watch.
 */
export class Rounds {
  /** How long a round is, in seconds. All of them are the same, or one would have to know those before it. */
  private readonly long: number;
  private round = NaN;
  private seed = NaN;
  private turns: { which: number; from: number; chance: number }[] = [];

  /** `lengths` is how long each of them takes, and `gap` how much longer it stays until the next one, in seconds. */
  constructor(
    private lengths: readonly number[],
    private gap: readonly [min: number, max: number] = [0, 0],
  ) {
    this.long = lengths.reduce((sum, length) => sum + length, 0) + (lengths.length * (gap[0] + gap[1])) / 2;
  }

  at(seed: number, time: number): Turn {
    const round = Math.floor(time / this.long);
    if (round !== this.round || seed !== this.seed) {
      this.turns = this.shuffle(seed, round);
      this.round = round;
      this.seed = seed;
    }
    const passed = time - round * this.long;
    let index = this.turns.length - 1;
    while (index > 0 && (this.turns[index]?.from ?? 0) > passed) index--;
    const { which, from, chance } = this.turns[index] ?? { which: 0, from: 0, chance: 0 };
    return { which, count: round * this.lengths.length + index, since: passed - from, chance };
  }

  private shuffle(seed: number, round: number) {
    const order = this.orderOf(seed, round);
    const { length } = order;
    // Two of them could only change places by coming twice in a row
    if (length > 2 && order[0] === this.orderOf(seed, round - 1).at(-1))
      order.splice(0, 2, order[1] ?? 0, order[0] ?? 0);
    const random = createRandom(seedOf(seed, round, 'gaps'));
    const [min, max] = this.gap;
    let from = 0;
    let more = 0;
    return order.map((which, i) => {
      const turn = { which, from, chance: random() };
      // What one of them stays longer than usual, the next one stays shorter, for the round to end in time
      if (i % 2) more = -more;
      else more = i === length - 1 ? 0 : (random() - 0.5) * (max - min);
      from += (this.lengths[which] ?? 0) + (min + max) / 2 + more;
      return turn;
    });
  }

  private orderOf(seed: number, round: number) {
    const order = [...this.lengths.keys()];
    if (order.length < 3) return order;
    const random = createRandom(seedOf(seed, round));
    for (let i = order.length - 1; i > 0; i--) {
      const other = Math.floor(random() * (i + 1));
      [order[i], order[other]] = [order[other] ?? 0, order[i] ?? 0];
    }
    return order;
  }
}
