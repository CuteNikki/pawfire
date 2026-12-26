/**
 * How long it takes to someone and back. Browsers answer by themselves, so nobody can say that it's anything else, and a
 * slow computer doesn't count.
 */
export class Ping {
  private askedAt: number | null = null;
  private last: number | null = null;

  constructor(
    private ask: () => void,
    private now: () => number = () => performance.now(),
  ) {}

  /** Asks again, unless an answer is still on its way. */
  measure() {
    if (this.askedAt !== null) return;
    this.askedAt = this.now();
    this.ask();
  }

  answered() {
    if (this.askedAt === null) return;
    const took = this.now() - this.askedAt;
    // One slow answer says little
    this.last = this.last === null ? took : (this.last + took) / 2;
    this.askedAt = null;
  }

  /** In ms, or how long the next answer has been taking if that's more. Null until there was one. */
  get delay() {
    if (this.last === null) return null;
    const waiting = this.askedAt === null ? 0 : this.now() - this.askedAt;
    return Math.round(Math.max(this.last, waiting));
  }
}
