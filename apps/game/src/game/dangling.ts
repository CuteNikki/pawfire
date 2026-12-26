import * as THREE from 'three';

import { PLAYER_HEIGHT } from '@campfire/shared';

/** How fast things on strings fall, in m/s^2, and how soon they stop swinging. */
const GRAVITY = 9;
const CALM = 1;
/** It moves in steps of this many seconds, or it would jump through players, and never by more of them at once. */
const STEP = 1 / 120;
const LONGEST = 0.1;
/** How much of its speed it bounces off with, and how fast it can get, in m/s. */
const BOUNCE = 0.35;
const FASTEST = 6;
/** How wide players are for what hangs in their way, in metres from their middle. */
const WIDE = 0.35;
/** The middle of their head, below the top of it. It's round, and has ears. */
const HEAD = 0.2;
/** Anything slower than this, in m/s, and closer than this to where it hangs, in metres, has come to rest. */
const RESTING = 0.004;
/** Whoever gets further than this in one frame, in metres, was put there and didn't walk. */
const PUT = 1.5;

type Place = Readonly<Record<'x' | 'y' | 'z', number>>;

/** Someone who may bump into things, from where they were to where they are now. */
interface Body {
  from: THREE.Vector3;
  to: THREE.Vector3;
}

/** Something round on a string. */
export class Dangling {
  /** Where its middle is. */
  readonly at: THREE.Vector3;
  readonly speed = new THREE.Vector3();

  /** Hangs from a spot on a string that reaches `length` metres down to its middle. It never gets higher than `lowest` metres below that spot. */
  constructor(
    readonly from: THREE.Vector3,
    readonly length: number,
    readonly radius: number,
    private lowest: number,
  ) {
    this.at = from.clone().setY(from.y - length);
  }

  get isAtRest() {
    const { at, from, length, speed } = this;
    return speed.length() < RESTING && Math.hypot(at.x - from.x, at.y - from.y + length, at.z - from.z) < RESTING;
  }

  rest() {
    this.at.copy(this.from).setY(this.from.y - this.length);
    this.speed.setScalar(0);
  }

  fall(seconds: number) {
    this.speed.y -= GRAVITY * seconds;
    this.speed.multiplyScalar(Math.exp(-CALM * seconds)).clampLength(0, FASTEST);
    this.at.addScaledVector(this.speed, seconds);
  }

  /** Its string can get loose, but not longer. */
  hold() {
    const { at, from, length, speed } = this;
    const highest = from.y - this.lowest;
    if (at.y > highest) {
      at.y = highest;
      speed.y = Math.min(0, speed.y);
    }
    const way = at.clone().sub(from);
    if (way.length() <= length) return;
    way.normalize();
    at.copy(from).addScaledVector(way, length);
    speed.addScaledVector(way, -Math.max(0, speed.dot(way)));
  }
}

/** Pushes something out of what is at `middle` and moves with `speed`. Gives how fast they hit each other, and which way that is. */
function touch(one: Dangling, middle: THREE.Vector3, reach: number, speed: THREE.Vector3) {
  const way = one.at.clone().sub(middle);
  const gap = way.length() - reach;
  if (gap >= 0) return null;
  if (way.lengthSq() < 1e-8) way.set(1, 0, 0);
  way.normalize();
  return { way, gap, hit: Math.max(0, speed.clone().sub(one.speed).dot(way)) };
}

/** Everything that hangs in one place, swinging when it gets knocked about. Everyone sees that for themselves. */
export class Danglings {
  /** Where everyone was in the last frame. */
  private known = new WeakMap<Place, THREE.Vector3>();

  constructor(readonly all: readonly Dangling[]) {}

  /** Returns whether anything has moved. */
  update(seconds: number, players: readonly Place[]) {
    const bodies = players.map((player) => this.follow(player)).filter((body) => this.isClose(body));
    if (seconds <= 0 || (!bodies.length && this.all.every((one) => one.isAtRest))) return false;
    const time = Math.min(seconds, LONGEST);
    const steps = Math.ceil(time / STEP);
    for (let i = 1; i <= steps; i++) this.step(time / steps, bodies, i / steps, time);
    for (const one of this.all) if (one.isAtRest) one.rest();
    return true;
  }

  private follow(player: Place): Body {
    const to = new THREE.Vector3(player.x, player.y, player.z);
    const before = this.known.get(player);
    this.known.set(player, to);
    return { from: before && before.distanceTo(to) < PUT ? before : to, to };
  }

  /** Whether they could touch anything, wherever it swings. */
  private isClose({ to }: Body) {
    return this.all.some(
      ({ from, length, radius }) =>
        Math.hypot(to.x - from.x, to.z - from.z) < length + radius + WIDE &&
        to.y < from.y &&
        to.y + PLAYER_HEIGHT + WIDE > from.y - length - radius,
    );
  }

  private step(seconds: number, bodies: readonly Body[], part: number, all: number) {
    for (const one of this.all) one.fall(seconds);
    for (const { from, to } of bodies) {
      const feet = from.clone().lerp(to, part);
      const speed = to.clone().sub(from).divideScalar(all);
      for (const one of this.all) {
        // Players are round at the top and at the bottom
        const middle = feet.clone();
        middle.y = THREE.MathUtils.clamp(one.at.y, feet.y + WIDE, feet.y + PLAYER_HEIGHT - HEAD);
        const met = touch(one, middle, WIDE + one.radius, speed);
        if (!met) continue;
        one.at.addScaledVector(met.way, -met.gap);
        one.speed.addScaledVector(met.way, met.hit * (1 + BOUNCE));
      }
    }
    this.all.forEach((one, i) => {
      for (const other of this.all.slice(i + 1)) {
        const met = touch(one, other.at, one.radius + other.radius, other.speed);
        if (!met) continue;
        // Both weigh the same
        for (const [each, side] of [
          [one, 0.5],
          [other, -0.5],
        ] as const) {
          each.at.addScaledVector(met.way, -met.gap * side);
          each.speed.addScaledVector(met.way, met.hit * (1 + BOUNCE) * side);
        }
      }
    });
    for (const one of this.all) one.hold();
  }
}
