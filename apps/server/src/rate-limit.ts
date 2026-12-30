/** For everyone together whose address can't be told. */
export const FOR_UNKNOWN = 50;

/** Counts up to `most` a minute for each address. */
export function perMinute(most: number) {
  const counts = new Map<string | null, number>();
  setInterval(() => counts.clear(), 60_000).unref();
  return {
    isOver: (address: string | null) => (counts.get(address) ?? 0) >= (address === null ? most * FOR_UNKNOWN : most),
    add: (address: string | null) => void counts.set(address, (counts.get(address) ?? 0) + 1),
  };
}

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
