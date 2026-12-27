/** How quickly it comes closer to the server's clock, by the second. */
const FOLLOWS = 1.5;
/** Further off than this, in seconds, it's set to it at once, as when someone arrives. */
const FAR_OFF = 1;
/** Shaders only count exactly up to a point, so it starts over there: after so many seconds, and for what is slow. */
const STARTS_OVER = 2 * 60 * 60;
const SLOW_STARTS_OVER = 24 * 60 * 60;

/** The server's clock for everything that moves by itself, so that it looks the same on every screen. */
class SharedTime {
  /** In seconds, which are more and more until the server starts again. */
  exact = 0;

  /** `now` is what the server's clock says, in ms. */
  follow(now: number, seconds: number) {
    this.exact += seconds;
    const off = now / 1000 - this.exact;
    this.exact += Math.abs(off) > FAR_OFF ? off : off * (1 - Math.exp(-FOLLOWS * seconds));
  }

  /** For shaders and waves. */
  get short() {
    return this.exact % STARTS_OVER;
  }

  /** The same for what is so slow that nobody can tell a few hundredths of a second apart, and which shouldn't jump. */
  get slow() {
    return this.exact % SLOW_STARTS_OVER;
  }
}

export const sharedTime = new SharedTime();
