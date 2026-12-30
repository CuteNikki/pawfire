import type { Spot } from './scatter';

/** Somewhere an animal goes, and how long it stays there, in seconds. */
export interface Stop extends Spot {
  stays: number;
  /** Whether it sits down there. */
  rests?: boolean;
}

/**
 * Where an animal goes, and then back the same way, over and over. All of it is made up beforehand, so where it is only
 * depends on the time, and everyone who has the same time sees the same, whenever they start to watch.
 */
export class Route {
  private readonly stops: readonly Stop[];
  /** When it leaves for each stop, how long the way there is, in seconds, and which way that is. */
  private readonly legs: { starts: number; way: number; heading: number }[] = [];
  /** How long all of it takes, in seconds. */
  private readonly long: number;
  private index = 0;
  /** Which stop it's at, or on its way to, and which one it comes from. */
  stop: Stop;
  from: Stop;
  /** How long ago it left for that, in seconds, and how many seconds that takes. */
  since = 0;
  way = 0;
  heading = 0;
  /** How many stops there were before this one, which no other time has. */
  count = 0;

  /** `there` is where it goes at first, `pace` how fast, in metres a second, and `begins` how far into it time began, up to 1. */
  constructor(
    there: readonly Stop[],
    pace: number,
    private begins = 0,
  ) {
    this.stops = [...there, ...there.slice(1, -1).toReversed()];
    const last = this.stops.at(-1);
    if (!last) throw new Error('A route needs a stop');
    this.stop = last;
    this.from = last;
    let [starts, heading] = [0, 0];
    // Whoever stays where they are looks the same way as before, also at the start
    for (const round of [1, 2]) {
      let from = last;
      for (const stop of this.stops) {
        const [dx, dy, dz] = [stop.x - from.x, stop.y - from.y, stop.z - from.z];
        if (dx || dz) heading = Math.atan2(dx, dz);
        const way = Math.hypot(dx, dy, dz) / pace;
        from = stop;
        if (round === 1) continue;
        this.legs.push({ starts, way, heading });
        starts += way + stop.stays;
      }
    }
    this.long = starts;
  }

  /** Goes on, or back, to a time in seconds. */
  follow(time: number) {
    const { legs, stops } = this;
    const all = time + this.begins * this.long;
    const round = Math.floor(all / this.long);
    const passed = all - round * this.long;
    const starts = (index: number) => legs[index]?.starts ?? Infinity;
    while (this.index > 0 && starts(this.index) > passed) this.index--;
    while (starts(this.index + 1) <= passed) this.index++;
    const { index } = this;
    this.stop = stops[index] ?? this.stop;
    this.from = stops[(index || stops.length) - 1] ?? this.stop;
    this.since = passed - starts(index);
    this.way = legs[index]?.way ?? 0;
    this.heading = legs[index]?.heading ?? 0;
    this.count = round * stops.length + index;
  }

  /** How much of the way it went, from 0 to 1. */
  get done() {
    return this.since < this.way ? this.since / this.way : 1;
  }

  /** The stop after this one, or the one after so many. */
  next(after = 1) {
    return this.stops[(this.index + after) % this.stops.length] ?? this.stop;
  }

  get length() {
    return this.stops.length;
  }
}
