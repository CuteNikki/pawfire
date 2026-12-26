/** How many frames are remembered: enough for as long as below on the fastest screens. */
const KEPT = 4096;
/** How far back it looks for the slowest ones, in ms. */
const RECENT = 10_000;
/** How long browsers may take until they're back to their usual speed, once someone returns to the game, in ms. */
const SETTLES = 1000;
const SECOND = 1000;

/** How the last frames went. Times are in ms. */
export interface Frames {
  /** How many there were in the last second. */
  fps: number;
  /** What that would be if all of them took as long as the slowest hundredth, and the slowest. 0 until that's known. */
  low: number;
  slowest: number;
  /** What it takes for one of them, on average over the last second: everything there is to work out, and then to draw. */
  work: number;
  drawing: number;
}

/** Remembers how long every frame took. */
export class FrameLog {
  private times = new Float64Array(KEPT);
  private gaps = new Float32Array(KEPT);
  private works = new Float32Array(KEPT);
  private drawings = new Float32Array(KEPT);
  private next = 0;
  private count = 0;
  private skips = true;
  /** From when on slow ones count. */
  private settledAt = 0;

  /** One that began at `time`, which is `gap` after the one before. */
  add(time: number, gap: number, work: number, drawing: number) {
    // Nothing was slow about it if there was none before
    if (this.skips) {
      this.skips = false;
      return;
    }
    this.times[this.next] = time;
    this.gaps[this.next] = gap;
    this.works[this.next] = work;
    this.drawings[this.next] = drawing;
    this.next = (this.next + 1) % KEPT;
    this.count = Math.min(this.count + 1, KEPT);
  }

  /** Forgets them all, as nothing was drawn for a while. */
  clear() {
    this.count = 0;
    this.skips = true;
  }

  /**
   * Someone returned to the game at `time`, from another tab or window. How slow it was until then says nothing about
   * the game, and a few of those frames would be the slowest for as long as it looks back.
   */
  settle(time: number) {
    this.settledAt = time + SETTLES;
  }

  /** Where the frames since a time are, the newest first. */
  private *since(time: number) {
    for (let back = 1; back <= this.count; back++) {
      const at = (this.next - back + KEPT) % KEPT;
      if ((this.times[at] ?? 0) <= time) return;
      yield at;
    }
  }

  fps(now: number) {
    let count = 0;
    for (const _ of this.since(now - SECOND)) count++;
    return count;
  }

  read(now: number): Frames {
    let [fps, work, drawing] = [0, 0, 0];
    for (const at of this.since(now - SECOND)) {
      fps++;
      work += this.works[at] ?? 0;
      drawing += this.drawings[at] ?? 0;
    }
    const from = Math.max(now - RECENT, this.settledAt);
    const gaps = Array.from(this.since(from), (at) => this.gaps[at] ?? 0).sort((a, b) => b - a);
    const slow = gaps.slice(0, Math.ceil(gaps.length / 100));
    const typical = slow.reduce((sum, gap) => sum + gap, 0) / slow.length;
    return {
      fps,
      low: slow.length ? Math.round(SECOND / typical) : 0,
      slowest: gaps[0] ?? 0,
      work: fps && work / fps,
      drawing: fps && drawing / fps,
    };
  }

  /** The longest one in each of `parts` stretches of the last `span` ms, the newest at the end. Long ones are in several. */
  worst(now: number, span: number, parts: number) {
    const worst = new Float32Array(parts);
    const partsUntil = (time: number) => ((time - now + span) / span) * parts;
    for (const at of this.since(now - span)) {
      const [time, gap] = [this.times[at] ?? 0, this.gaps[at] ?? 0];
      for (let part = Math.max(0, Math.floor(partsUntil(time - gap))); part < partsUntil(time); part++)
        worst[part] = Math.max(worst[part] ?? 0, gap);
    }
    return worst;
  }
}
