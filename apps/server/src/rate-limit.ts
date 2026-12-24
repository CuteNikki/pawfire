/** Allows `most` things at once, earning them back evenly over `window` ms. */
export class RateLimit {
  private left: number;

  constructor(
    private most: number,
    private window: number,
    private last: number,
  ) {
    this.left = most;
  }

  take(now: number) {
    this.left = Math.min(this.most, this.left + ((now - this.last) / this.window) * this.most);
    this.last = now;
    if (this.left < 1) return false;
    this.left--;
    return true;
  }
}
