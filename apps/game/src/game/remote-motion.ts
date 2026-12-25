import { FLIGHT, SEND_RATE, turnsAt, type Pose } from '@campfire/shared';

/** How far behind the server other players are shown, in ms, so the next position is usually there already. */
export const PLAYBACK_DELAY = 150;
const INTERVAL = 1000 / SEND_RATE;
/** Nobody walks this far between two messages, in metres, or runs this fast, so they've been put somewhere else. */
const LEAP = { far: 4, fast: 8, flies: FLIGHT.fast * 1.5 };
/** Someone heard of less often has stood still in between if it took longer than this, in ms. */
const LONGEST_GAP = turnsAt(Infinity) * INTERVAL * 1.5;
/** Slower than this is standing, in m/s. */
const STILL = 0.1;
/** How much faster or slower than real someone moves until they are shown as late as they have to be. */
const CATCH_UP = 0.25;

/** Translates between the server's clock and this browser's. */
export class ServerClock {
  private offset: number | null = null;

  /** Called when a message sent at `serverTime` arrives. */
  sync(serverTime: number, now: number) {
    const offset = serverTime - now;
    // The fastest message is the most accurate. Giving a little every time follows clocks that drift apart.
    this.offset = this.offset === null ? offset : Math.max(offset, this.offset - 0.05);
  }

  /** What the server's clock says. */
  time(now: number) {
    return now + (this.offset ?? 0);
  }

  /** The moment to show, on the server's clock. */
  playbackTime(now: number) {
    return this.time(now) - PLAYBACK_DELAY;
  }
}

/** Another player's recent positions, played back smoothly. */
export class RemoteMotion {
  private samples: { time: number; pose: Pose }[];
  /** How much later than others they are shown, in ms, as they're far away and heard of less often. */
  private late = 0;
  /** How much later that has to be. */
  private wanted = 0;
  private lastTime = 0;
  /** The moment they were last shown in, on the server's clock. */
  moment = 0;

  constructor(pose: Pose) {
    // The server's clock starts at 0, so this is before anything that follows
    this.samples = [{ time: 0, pose }];
  }

  add(time: number, pose: Pose) {
    const last = this.samples.at(-1);
    if (!last || time <= last.time) return;
    const gap = time - last.time;
    // Nothing is sent while a player stands still, so they only set off just before this
    if (gap > INTERVAL * 2 && (last.pose.speed < STILL || gap > LONGEST_GAP))
      this.samples.push({ time: time - INTERVAL, pose: last.pose });
    else this.wanted = gap > INTERVAL * 1.5 ? gap - INTERVAL : 0;
    this.samples.push({ time, pose });
  }

  /** Where they are, at a time that only ever goes on. */
  at(playback: number): Pose {
    const time = playback - this.lateness(playback);
    this.moment = time;
    while (this.samples.length > 2 && (this.samples[1]?.time ?? Infinity) <= time) this.samples.shift();
    const [from, to] = this.samples;
    if (!from) throw new Error('A player always has a position');
    if (!to || time <= from.time) return from.pose;
    if (time >= to.time) return to.pose;
    const far = Math.hypot(to.pose.x - from.pose.x, to.pose.z - from.pose.z);
    if (far > Math.max(LEAP.far, ((to.pose.flies ? LEAP.flies : LEAP.fast) * (to.time - from.time)) / 1000))
      return from.pose;

    const t = (time - from.time) / (to.time - from.time);
    const mix = (a: number, b: number) => a + (b - a) * t;
    return {
      x: mix(from.pose.x, to.pose.x),
      y: mix(from.pose.y, to.pose.y),
      z: mix(from.pose.z, to.pose.z),
      yaw: from.pose.yaw + turn(from.pose.yaw, to.pose.yaw) * t,
      speed: mix(from.pose.speed, to.pose.speed),
      grounded: to.pose.grounded,
      ...(to.pose.flies && { flies: true }),
    };
  }

  /** How much later to show them now, in ms. */
  private lateness(playback: number) {
    const most = Math.max(0, playback - this.lastTime) * CATCH_UP;
    this.lastTime = playback;
    this.late += Math.min(most, Math.max(-most, this.wanted - this.late));
    return this.late;
  }

  /** How long it takes until what happened just now is shown, in ms. */
  get delay() {
    return PLAYBACK_DELAY + Math.max(this.late, this.wanted);
  }
}

/** The shortest way to turn from one direction to another, in radians. */
export function turn(from: number, to: number) {
  const full = Math.PI * 2;
  return ((((to - from + Math.PI) % full) + full) % full) - Math.PI;
}
