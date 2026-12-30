import type { EyesShape } from './cat-paint';
import { during, smooth, type Joints } from './cat-poses';
import type { MouthShape } from './mouths';

const { max, sin } = Math;

/** How much of a cat got wet. */
export type Soaked = 'feet' | 'belly' | 'all';

/** How deep it has to stand in the water for that, in metres, and where it's out again. */
export const DEPTHS = { feet: 0.05, belly: 0.27, all: 0.45 };
const OUT = 0.03;

interface Moments {
  ready: number;
  shake: number;
  calm: number;
  fluffy: number;
}

/** What it does after it got out, in seconds: drips, gets ready, shakes itself, calms down, and is dry. */
const MOMENTS: Record<Soaked, Moments> = {
  feet: { ready: 0.15, shake: 0.35, calm: 2.15, fluffy: 2.5 },
  belly: { ready: 0.45, shake: 0.7, calm: 1.65, fluffy: 1.95 },
  all: { ready: 0.75, shake: 1.05, calm: 2.15, fluffy: 2.5 },
};
/** How long one foot takes. The other one comes after it. */
const FOOT = 0.9;
/** Feet that are still busy walking after this many seconds are dry. */
const DRY_FEET = 2;
/** A quick step or two in a puddle are fine, but not this many seconds of them. Out of it, they count for less again. */
const PUDDLE = { soaks: 0.9, forgets: 0.5 } as const;

/**
 * Rain takes this long to get through its fur, in seconds. Once it's over, each cat takes a moment of its own until it
 * shakes itself, but under a roof it does so at once, without sulking for the first `skips` seconds. One that's too busy
 * for as long as it takes to dry doesn't.
 */
const RAIN = { soaks: 3, waits: [0.4, 3.5], dries: 40, skips: 0.7 } as const;

/** How wet a cat is, and how it gets rid of that. */
export class Wet {
  /** The most that got wet since it was dry. */
  soaked: Soaked = 'feet';
  /** Seconds since it got out of the water, without the ones its feet had no time to be shaken. */
  private time = Infinity;
  private busy = 0;
  /** Seconds in the rain, up to when it's soaked, since then, and until it shakes itself. */
  private rained = 0;
  private since = 0;
  private waits = 0;
  /** Seconds its feet were in puddles lately. */
  private stepped = 0;
  /** Behind it, or else ahead. */
  private kicks = false;

  /** `chance` gives a number between 0 and 1, the same one on every screen. */
  constructor(private chance: () => number = Math.random) {}

  /** `depth` is how deep it is in the water, in metres. */
  update(depth: number, grounded: boolean, walking: boolean, seconds: number) {
    const dry = !this.isWet;
    if (depth > DEPTHS.feet || (this.time === 0 && depth > OUT)) {
      const now = depth > DEPTHS.all ? 'all' : depth > DEPTHS.belly ? 'belly' : 'feet';
      if (dry || DEPTHS[now] > DEPTHS[this.soaked]) this.soaked = now;
      this.time = this.busy = 0;
      // Rain runs off into the sea, but not for those with only their feet in it
      if (now !== 'feet') this.rained = 0;
      this.kicks = this.chance() < 0.5;
    } else if (this.soaked === 'feet' && walking && this.isWet) {
      this.busy += seconds;
      // Whoever walks off in the middle of shaking them has had enough of it
      const isDone = this.busy > DRY_FEET || this.time > MOMENTS.feet.shake;
      this.time = isDone ? Infinity : 0.001;
    } else if (grounded || this.time > 0) this.time += seconds;
  }

  /** Its feet get wet in puddles if it keeps walking in them, or `lands` in one from a jump. */
  puddle(isIn: boolean, lands: boolean, seconds: number) {
    const { soaks, forgets } = PUDDLE;
    if (!isIn) this.stepped = Math.max(0, this.stepped - seconds * forgets);
    else this.stepped = lands ? soaks : Math.min(soaks, this.stepped + seconds);
    // Whoever is about to shake all of it off doesn't mind
    if (!isIn || this.stepped < soaks || (this.isWet && this.soaked !== 'feet')) return;
    if (this.time > 0) this.kicks = this.chance() < 0.5;
    this.soaked = 'feet';
    this.time = this.busy = 0;
  }

  /** Whoever was in the rain shakes it off once it's over, or under a roof, if it's `free` to. */
  weather(rain: 'none' | 'falls' | 'roof', free: boolean, seconds: number) {
    const { soaks, waits, dries, skips } = RAIN;
    if (rain === 'falls') {
      this.rained = Math.min(soaks, this.rained + seconds);
      this.since = 0;
      this.waits = waits[0] + this.chance() * (waits[1] - waits[0]);
      return;
    }
    if (!this.rained) return;
    this.since += seconds;
    if (this.rained < soaks || this.since > dries) this.rained = Math.max(0, this.rained - seconds);
    else if (free && (!this.isWet || this.soaked === 'feet') && (rain === 'roof' || this.since > this.waits)) {
      this.soaked = 'all';
      this.rained = this.busy = 0;
      this.time = rain === 'roof' ? skips : 0.001;
    }
  }

  /** At once, as in a fire. */
  dry() {
    this.time = Infinity;
    this.rained = 0;
  }

  private get isWet() {
    return this.time < MOMENTS[this.soaked].fluffy;
  }

  /** Whether it's out of the water, and not dry yet. */
  get isDripping() {
    return this.time > 0 && this.isWet;
  }

  /** How hard it shakes itself, up to 1. */
  get shaking() {
    if (this.soaked === 'feet') return max(this.foot(0), this.foot(1));
    const { shake, calm } = MOMENTS[this.soaked];
    return smooth(shake, shake + 0.2, this.time) * (1 - smooth(calm - 0.45, calm, this.time));
  }

  /** How far up the first or the second foot is, up to 1. */
  private foot(which: 0 | 1) {
    const time = this.time - MOMENTS.feet.shake - which * FOOT;
    return smooth(0, 0.22, time) * (1 - smooth(FOOT - 0.24, FOOT - 0.02, time));
  }

  /** Not amused, then busy, and then as good as new. Nothing special while its feet are busy walking. */
  get face(): [EyesShape, MouthShape] | null {
    const { shake, calm } = MOMENTS[this.soaked];
    if (!this.isDripping || this.time < 0.01) return null;
    if (this.time > calm - 0.1) return ['happy', 'grin'];
    if (this.soaked === 'feet') return ['open', this.time < shake ? 'oh' : 'pout'];
    return this.shaking > 0.1 ? ['squeezed', 'smile'] : ['closed', 'oh'];
  }

  /** Gets the water out of its fur. Changes the pose, and leaves the legs alone when it's `walking`. */
  shakeOff(pose: Joints, walking: boolean) {
    if (this.soaked === 'all') this.shakeAll(pose, walking);
    else if (this.soaked === 'belly') this.shakeHips(pose, walking);
    else if (!walking) this.shakeFeet(pose);
  }

  /** One foot after the other, up in the air, with its weight on the other one. */
  private shakeFeet(pose: Joints) {
    const [left, right] = [this.foot(0), this.foot(1)];
    const up = left + right;
    const rattle = sin(this.time * 40) * 0.38;
    const way = this.kicks ? 1.05 : -1.15;
    pose.leftLeg += (way + rattle - pose.leftLeg) * left;
    pose.rightLeg += (way + rattle - pose.rightLeg) * right;
    pose.shift += (right - left) * 0.05;
    pose.sway += (left - right) * 0.16;
    pose.chestSway -= (left - right) * 0.06;
    pose.lean += (this.kicks ? 0.3 : -0.1) * up;
    pose.chestTwist += sin(this.time * 40 - 1) * 0.05 * up;
    // Watching what it does, over its shoulder if need be
    pose.lookTurn += ((left - right) * (this.kicks ? 0.75 : 0.3) - pose.lookTurn) * up;
    pose.lookNod += (0.2 - pose.lookNod) * up;
    pose.leftArm += (1.05 + left * 0.25 - pose.leftArm) * up;
    pose.rightArm += (1.05 + right * 0.25 - pose.rightArm) * up;
    pose.tailLift += 0.1 * up;
  }

  /** From the belly down: its hips swing from side to side, and everything above them stays where it is. */
  private shakeHips(pose: Joints, walking: boolean) {
    const { ready, shake, calm, fluffy } = MOMENTS.belly;
    const drips = 1 - smooth(ready, shake, this.time);
    const { shaking: strength } = this;
    const swing = sin((this.time - shake) * 27);
    const busy = max(drips, strength);
    pose.twist += swing * 0.38 * strength;
    pose.chestTwist -= swing * 0.34 * strength;
    pose.sway += sin((this.time - shake) * 27 - 1.2) * 0.09 * strength;
    pose.chestSway -= sin((this.time - shake) * 27 - 1.2) * 0.08 * strength;
    pose.leftArm += (1 + strength * 0.2 - pose.leftArm) * busy;
    pose.rightArm += (1 + strength * 0.2 - pose.rightArm) * busy;
    pose.lookTurn *= 1 - busy;
    // Down at itself
    pose.lookNod += (0.22 * drips - pose.lookNod) * busy;
    pose.tailLift += strength * 0.14 - drips * 0.12;
    if (strength > 0.1) pose.tailShake = 0.24 * strength;
    if (walking) return;
    pose.lean += 0.16 * strength;
    pose.chestLean -= 0.1 * strength;
    pose.squash += during(calm - 0.1, fluffy, this.time) * 0.08 - strength * 0.04;
  }

  /** The head starts, and the turns run down through its chest and hips into the tail. */
  private shakeAll(pose: Joints, walking: boolean) {
    const { time, shaking: strength } = this;
    const { ready, shake, calm, fluffy } = MOMENTS.all;
    const drips = 1 - smooth(ready, shake, time);
    const crouch = during(ready, shake + 0.35, time);
    const at = (delay: number) => sin((time - shake) * 33 - delay);
    // Sulking, with its arms held off its wet belly
    const arms = max(drips * 0.95, crouch * 0.6, strength * 1.15);
    pose.leftArm += (arms - pose.leftArm) * max(drips, crouch, strength);
    pose.rightArm += (arms - pose.rightArm) * max(drips, crouch, strength);
    pose.nod += drips * 0.2 - crouch * 0.12;
    pose.lookTurn *= 1 - max(drips, strength);
    pose.tilt += at(0) * 0.2 * strength;
    // Everything further down turns a little later, and against what's above it
    pose.chestTwist += at(0.6) * 0.42 * strength;
    pose.twist += at(1.5) * 0.3 * strength;
    pose.chestSway += at(1) * 0.07 * strength;
    pose.leftArmSwing += at(1.2) * 0.45 * strength;
    pose.rightArmSwing -= at(1.2) * 0.45 * strength;
    pose.tailLift += strength * 0.12 - drips * 0.14;
    if (strength > 0.1) pose.tailShake = 0.26 * strength;
    pose.tailPuff = max(pose.tailPuff, smooth(calm - 0.3, calm, time) * 0.5);
    if (walking) return;
    pose.lean += crouch * 0.2 + strength * 0.14;
    pose.squash -= crouch * 0.09 + strength * 0.03;
    // And up on its toes, all fluffy
    pose.squash += during(calm - 0.1, fluffy, time) * 0.1;
  }
}
