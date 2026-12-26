import * as THREE from 'three';

import { PLAYER_HEIGHT } from '@campfire/shared';

/** How fast things on strings fall, in m/s^2, and how soon they stop swinging. */
const GRAVITY = 9;
const CALM = 1;
/** It moves in steps of this many seconds, or it would jump through players, and never by more of them at once. */
const STEP = 1 / 360;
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
/** How many pieces a string is made of, how soon the air stops them, and how often they pull on each other in every step. */
const PIECES = 10;
const AIRY = 5;
const ROUNDS = 4;
/** How hard they pull, in 1/s^2, and how short they'd like to be. That keeps a tight string straight, and lets it tremble first. */
const PULL = 60_000;
const SHORT = 0.97;
/** How far apart those next to a piece stay at least, for how long both are. Otherwise there would be kinks in it. */
const SMOOTH = 0.97;
/** How far it can tip over on a loose string, as the height of its top above its middle, from 1 upright to -1 upside down. */
const TIPS = 0.35;
/** Whoever gets further than this in one frame, in metres, was put there and didn't walk. */
const PUT = 1.5;

type Place = Readonly<Record<'x' | 'y' | 'z', number>>;

/** Someone who may bump into things, from where they were to where they are now. */
interface Body {
  from: THREE.Vector3;
  to: THREE.Vector3;
}

const way = new THREE.Vector3();

interface Hanging {
  /** What it hangs from. */
  from: THREE.Vector3;
  /** From there down to its middle, in metres. */
  length: number;
  radius: number;
  /** How far above its middle the string is tied to it. */
  top: number;
  /** It never gets higher than this far below what it hangs from. */
  lowest: number;
}

/** Something round on a string. */
export class Dangling {
  readonly from: THREE.Vector3;
  readonly length: number;
  readonly radius: number;
  /** Where its middle is. */
  readonly at: THREE.Vector3;
  readonly speed = new THREE.Vector3();
  /** Where its string is, from what it hangs from to where it's tied to it. */
  readonly string: readonly THREE.Vector3[] = Array.from({ length: PIECES + 1 }, () => new THREE.Vector3());
  private speeds = this.string.map(() => new THREE.Vector3());
  private before = this.string.map(() => new THREE.Vector3());
  private top: number;
  private lowest: number;

  constructor({ from, length, radius, top, lowest }: Hanging) {
    this.from = from;
    this.length = length;
    this.radius = radius;
    this.top = top;
    this.lowest = lowest;
    this.at = new THREE.Vector3();
    this.rest();
  }

  /** How long its string is. */
  private get reach() {
    return this.length - this.top;
  }

  /** Where its string is tied to it. */
  get tied() {
    return this.string[PIECES] ?? this.from;
  }

  get isAtRest() {
    const { at, from, length, speed, string, speeds } = this;
    return (
      speed.length() < RESTING &&
      Math.hypot(at.x - from.x, at.y - from.y + length, at.z - from.z) < RESTING &&
      speeds.every((each) => each.length() < RESTING) &&
      string.every(({ x, z }) => Math.hypot(x - from.x, z - from.z) < RESTING)
    );
  }

  rest() {
    const { at, from, length, speed, string, speeds, reach } = this;
    at.copy(from).setY(from.y - length);
    string.forEach((point, i) => point.copy(from).setY(from.y - (i / PIECES) * reach));
    for (const each of [speed, ...speeds]) each.setScalar(0);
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
    way.copy(at).sub(from);
    if (way.length() <= length) return;
    way.normalize();
    at.copy(from).addScaledVector(way, length);
    speed.addScaledVector(way, -Math.max(0, speed.dot(way)));
  }

  /** Its string follows, and it turns the way that pulls it. */
  trail(seconds: number) {
    const { string, speeds, before } = this;
    string.forEach((point, i) => {
      before[i]?.copy(point);
      const speed = speeds[i];
      if (!i || !speed) return;
      speed.y -= GRAVITY * seconds;
      point.addScaledVector(speed.multiplyScalar(Math.exp(-AIRY * seconds)), seconds);
    });
    const give = Math.min(1, PULL * seconds ** 2);
    for (let round = 0; round < ROUNDS; round++) this.pull(give);
    string.forEach((point, i) =>
      speeds[i]
        ?.copy(point)
        .sub(before[i] ?? point)
        .divideScalar(seconds),
    );
  }

  private pull(give: number) {
    const { string, at, from, radius, top, reach, tied } = this;
    const piece = (reach / PIECES) * SHORT;
    for (let i = 1; i <= PIECES; i++) {
      const [last, a, b] = [string[i - 2], string[i - 1], string[i]];
      if (!a || !b) continue;
      apart(a, b, piece, give, i > 1, i < PIECES);
      if (last && last.distanceTo(b) < piece * 2 * SMOOTH) apart(last, b, piece * 2 * SMOOTH, give, i > 2, i < PIECES);
      // It lies on top of what hangs from it, not in there
      if (i < PIECES && b.distanceTo(at) < radius) apart(at, b, radius, 1, false, true);
    }
    // As far from there as the string reaches, and then on top of it
    way.copy(tied).sub(from).clampLength(0, reach);
    way.add(from).sub(at).normalize();
    if (way.y < TIPS) {
      const flat = Math.hypot(way.x, way.z) || 1;
      const wide = Math.sqrt(1 - TIPS ** 2) / flat;
      way.set(way.x * wide, TIPS, way.z * wide);
    }
    tied.copy(at).addScaledVector(way, top);
  }
}

/** Moves two spots to be `far` metres apart, or `share` of the way there. */
function apart(a: THREE.Vector3, b: THREE.Vector3, far: number, share: number, movesA: boolean, movesB: boolean) {
  way.copy(b).sub(a);
  const off = (1 - far / Math.max(way.length(), 1e-6)) * share * (movesA && movesB ? 0.5 : 1);
  if (movesA) a.addScaledVector(way, off);
  if (movesB) b.addScaledVector(way, -off);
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
    for (const one of this.all) {
      one.hold();
      one.trail(seconds);
    }
  }
}
