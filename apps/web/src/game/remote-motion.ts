import { SEND_RATE, type Pose } from '@campfire/shared';

/** How far behind the server other players are shown, in ms, so the next position is usually there already. */
export const PLAYBACK_DELAY = 150;
const INTERVAL = 1000 / SEND_RATE;
/** Nobody walks this far between two messages, in metres, so they've been put somewhere else. */
const LEAP = 4;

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

  constructor(pose: Pose) {
    // The server's clock starts at 0, so this is before anything that follows
    this.samples = [{ time: 0, pose }];
  }

  add(time: number, pose: Pose) {
    const last = this.samples.at(-1);
    if (!last || time <= last.time) return;
    // Nothing is sent while a player stands still, so they only set off just before this
    if (time - last.time > INTERVAL * 2) this.samples.push({ time: time - INTERVAL, pose: last.pose });
    this.samples.push({ time, pose });
  }

  at(time: number): Pose {
    while (this.samples.length > 2 && (this.samples[1]?.time ?? Infinity) <= time) this.samples.shift();
    const [from, to] = this.samples;
    if (!from) throw new Error('A player always has a position');
    if (!to || time <= from.time) return from.pose;
    if (time >= to.time) return to.pose;
    if (Math.hypot(to.pose.x - from.pose.x, to.pose.z - from.pose.z) > LEAP) return from.pose;

    const t = (time - from.time) / (to.time - from.time);
    const mix = (a: number, b: number) => a + (b - a) * t;
    return {
      x: mix(from.pose.x, to.pose.x),
      y: mix(from.pose.y, to.pose.y),
      z: mix(from.pose.z, to.pose.z),
      yaw: from.pose.yaw + turn(from.pose.yaw, to.pose.yaw) * t,
      speed: mix(from.pose.speed, to.pose.speed),
      grounded: to.pose.grounded,
    };
  }
}

/** The shortest way to turn from one direction to another, in radians. */
export function turn(from: number, to: number) {
  const full = Math.PI * 2;
  return ((((to - from + Math.PI) % full) + full) % full) - Math.PI;
}
