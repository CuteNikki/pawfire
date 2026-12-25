import * as THREE from 'three';

import type { Joints } from './cat-poses';
import { TAIL } from './cat-shapes';

/** What moves a tail apart from the cat itself: turning, in radians a second, and going up, in m/s. */
export interface TailPush {
  turning: number;
  rising: number;
}

/** From each joint to the next: how long it is, and how steeply it goes up while the cat just stands there. */
const PARTS = TAIL.slice(1).map((end, i) => {
  const [, y, z] = TAIL[i] ?? end;
  return { start: TAIL[i] ?? end, steepness: Math.atan2(end[1] - y, z - end[2]) };
});
/** How much of a curl, a wag and a flick each part does. */
const CURL = [0, 0.3, 0.8, 1.2];
const WAG = [0.3, 0.5, 0.7, 0.9];
const FLICK = [0, 0.1, 0.6, 1];
/** How firmly each part follows the one before. The tip is the loosest. */
const FIRMNESS = [260, 190, 140, 105];
/** How fast it shakes, in radians a second, and how much later each part does. */
const SHAKE = { speed: 29, delay: 0.7 };
/** Below 1 it swings past where it should be, and back. */
const DAMPING = 0.42;
/** How far turning and jumping bend each part, and the most they do. */
const TURN_BEND = 0.035;
const RISE_BEND = 0.06;
const MOST = { turning: 8, rising: 6 };
/** How much of all that a short tail does. */
const SHORT_SHARE = 0.4;
/** Longer steps would make the springs overshoot more and more. */
const LONGEST_STEP = 1 / 60;

/** A tail in four parts that hang together like springs, each trailing behind the one before. */
export class Tail {
  readonly bones = PARTS.map(() => new THREE.Bone());
  /** A short one is a single piece, and moves less. */
  short = false;
  private time = 0;
  private parts = PARTS.map(() => ({ bend: 0, side: 0, bending: 0, siding: 0 }));

  constructor() {
    this.bones.forEach((bone, i) => {
      bone.position.set(...(PARTS[i]?.start ?? TAIL[0] ?? [0, 0, 0]));
      const before = PARTS[i - 1];
      if (!before) return;
      bone.position.sub(new THREE.Vector3(...before.start));
      this.bones[i - 1]?.add(bone);
    });
  }

  update(joints: Joints, push: TailPush, seconds: number) {
    // Whoever lies down has the ground right there, so nothing swings about
    const free = 1 - joints.rest;
    const turning = THREE.MathUtils.clamp(push.turning, -MOST.turning, MOST.turning) * TURN_BEND * free;
    const rising = THREE.MathUtils.clamp(push.rising, -MOST.rising, MOST.rising) * RISE_BEND * free;
    const damping = DAMPING + (1 - DAMPING) * joints.rest;
    const share = this.short ? SHORT_SHARE : 1;
    this.time += seconds;
    const steps = Math.max(1, Math.ceil(seconds / LONGEST_STEP));

    this.bones.forEach((bone, i) => {
      const part = this.parts[i];
      const [curl = 0, wag = 0, flick = 0, firmness = 0] = [CURL[i], WAG[i], FLICK[i], FIRMNESS[i]];
      const steepness = PARTS[i]?.steepness ?? 0;
      if (!part) return;
      const flat = (PARTS[i - 1]?.steepness ?? 0) - steepness;
      const bend = (joints.tailLift + joints.tailCurl * curl + joints.tailFlat * flat - rising) * share;
      const side = (joints.tailWag * wag + joints.tailSwing + joints.tailTip * flick - turning) * share;
      const slowing = 2 * damping * Math.sqrt(firmness);
      const step = seconds / steps;
      for (let n = 0; n < steps; n++) {
        part.bending += ((bend - part.bend) * firmness - part.bending * slowing) * step;
        part.siding += ((side - part.side) * firmness - part.siding * slowing) * step;
        part.bend += part.bending * step;
        part.side += part.siding * step;
      }

      // To the side of wherever the part points, or the upright ones would only turn around themselves
      const slope = steepness + part.bend;
      const shake = Math.sin(this.time * SHAKE.speed - i * SHAKE.delay) * joints.tailShake;
      bone.quaternion.setFromAxisAngle(AXIS.set(0, Math.cos(slope), Math.sin(slope)), part.side + shake);
      bone.quaternion.multiply(TURN.setFromAxisAngle(RIGHT, part.bend));
      bone.quaternion.multiply(TURN.setFromAxisAngle(AHEAD, joints.tailRoll * wag));
    });
    // Fluffed up to the sides rather than longer
    this.bones[0]?.scale.set(1 + joints.tailPuff * 0.7, 1 + joints.tailPuff * 0.25, 1 + joints.tailPuff * 0.25);
  }
}

const AXIS = new THREE.Vector3();
const RIGHT = new THREE.Vector3(1, 0, 0);
const AHEAD = new THREE.Vector3(0, 0, 1);
const TURN = new THREE.Quaternion();
