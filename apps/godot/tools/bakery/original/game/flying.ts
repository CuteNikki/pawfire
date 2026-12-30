import { FLIGHT } from '@campfire/shared';

import type { Joints, Take } from './cat-poses';

const { sin, cos, max, min, PI } = Math;
const clamp = (value: number, from: number, to: number) => min(to, max(from, value));

/** From how fast on it gets going, and stretches out like a hero, and how much slower it is until it stops that, in m/s. */
const PACE = { flies: 1.6, soars: (FLIGHT.speed + FLIGHT.fast) / 3, less: 0.75 };
/** How quickly its body follows what it does. */
const EASE = 6;
/** How far it leans into a turn, for every radian a second, and the most it does, in radians. */
const BANK = { share: 0.22, most: 0.75 };
/** How much of the way up or down its body goes along with. */
const STEEP = 0.75;

/** Legs and tail that trail behind a body that lies in the air. */
function trail(pose: Joints, time: number) {
  pose.loose = 1;
  pose.bellTuck = 0.6;
  pose.hop = sin(time * 2.1) * 0.03;
  pose.tailWag = pose.tailCurl = 0;
  pose.tailFlat = 0.4;
  pose.tailLift = -0.3 + sin(time * 5) * 0.04;
  pose.tailSwing = sin(time * 2.6) * 0.12;
  pose.tailTip = sin(time * 2.6 - 1.2) * 0.45;
}

/** Up and down a little, with its legs dangling. */
function float(pose: Joints, time: number) {
  pose.loose = 1;
  pose.hop = 0.04 + sin(time * 1.9) * 0.055;
  pose.sway = sin(time * 1.2) * 0.05;
  pose.tailWag = pose.tailCurl = 0;
  pose.tailLift = 0.04 + sin(time * 1.9 - 1) * 0.1;
  pose.tailSwing = sin(time * 1.3) * 0.16;
  pose.tailTip = sin(time * 1.3 - 1) * 0.4;
}

/** Staying where it is, up there. */
export const HOVERING: readonly Take[] = [
  // Treading the air, with its paws out to the sides
  (pose, time) => {
    float(pose, time);
    const paddle = sin(time * 3.4);
    pose.lean = 0.1;
    pose.nod = -0.08;
    pose.leftLeg = 0.12 + paddle * 0.38;
    pose.rightLeg = 0.12 - paddle * 0.38;
    pose.leftArm = pose.rightArm = 1.15 + sin(time * 1.9 + 0.8) * 0.25;
    pose.leftArmSwing = 0.1 - paddle * 0.2;
    pose.rightArmSwing = 0.1 + paddle * 0.2;
  },
  // Lying back as if in a hammock, with one foot swinging
  (pose, time) => {
    float(pose, time);
    pose.lean = -0.95;
    pose.nod = 0.62;
    pose.leftArm = pose.rightArm = 0.3;
    pose.leftArmSwing = pose.rightArmSwing = -0.75;
    pose.leftLeg = -0.5;
    pose.rightLeg = -0.15 + sin(time * 2.4) * 0.28;
    pose.tailLift = -0.5;
  },
  // Sitting on nothing, legs crossed, paws on its knees
  (pose, time) => {
    float(pose, time);
    pose.lean = -0.05;
    pose.leftLeg = pose.rightLeg = -1.3;
    pose.legSpread = 0.42;
    pose.leftArm = pose.rightArm = 0.75;
    pose.leftArmSwing = pose.rightArmSwing = -0.45;
    pose.tilt = sin(time * 0.95) * 0.08;
  },
];

/** Getting along at an easy pace. */
export const FLYING: readonly Take[] = [
  // Arms out like a plane, wobbling a bit
  (pose, time) => {
    trail(pose, time);
    const wobble = sin(time * 1.7);
    pose.lean = 1.12;
    pose.nod = -1.02;
    pose.leftArm = 1.5 + wobble * 0.16;
    pose.rightArm = 1.5 - wobble * 0.16;
    pose.leftArmSwing = pose.rightArmSwing = 0.12;
    pose.roll = wobble * 0.12;
    const kick = sin(time * 5.2) * 0.14;
    pose.leftLeg = 0.12 + kick;
    pose.rightLeg = 0.12 - kick;
    pose.legSpread = 0.1;
  },
  // Swimming through the air like a frog
  (pose, time) => {
    trail(pose, time);
    const stroke = (time * 0.85) % 1;
    // Out and back with a push, then slowly to the front again
    const push = stroke < 0.4 ? (1 - cos((stroke / 0.4) * PI)) / 2 : (1 + cos(((stroke - 0.4) / 0.6) * PI)) / 2;
    pose.lean = 1.08 + push * 0.08;
    pose.nod = -1 + push * 0.06;
    pose.leftArm = pose.rightArm = 0.55 + sin(push * PI) * 0.85;
    pose.leftArmSwing = pose.rightArmSwing = -1.75 + push * 1.85;
    pose.leftLeg = pose.rightLeg = 0.15 - (1 - push) * 0.75;
    pose.legSpread = 0.12 + (1 - push) * 0.35;
    pose.surge = sin(time * 0.85 * PI * 2 - 0.9) * 0.09;
    pose.squash = (push - 0.5) * 0.06;
  },
  // Doggy-paddling
  (pose, time) => {
    trail(pose, time);
    const paddle = time * 7;
    pose.lean = 0.92;
    pose.nod = -0.86;
    pose.leftArm = pose.rightArm = 0.5;
    pose.leftArmSwing = -1 + sin(paddle) * 0.6;
    pose.rightArmSwing = -1 - sin(paddle) * 0.6;
    pose.leftLeg = 0.05 - sin(paddle) * 0.4;
    pose.rightLeg = 0.05 + sin(paddle) * 0.4;
    pose.chestTwist = sin(paddle) * 0.1;
  },
];

/** In a hurry. */
export const SOARING: readonly Take[] = [
  // One paw ahead, off to save the day
  (pose, time) => {
    trail(pose, time);
    pose.lean = 1.36;
    pose.nod = -1.22;
    // Beside its head, which would hide it otherwise
    pose.leftArm = 2.3 + sin(time * 9) * 0.03;
    pose.leftArmSwing = -0.35;
    pose.stretch = 0.55;
    pose.rightArm = 0.42;
    pose.rightArmSwing = 0.3;
    pose.leftLeg = 0.05 + sin(time * 11) * 0.05;
    pose.rightLeg = -0.12 - sin(time * 11) * 0.05;
    pose.chestTwist = -0.16;
    pose.tailLift -= 0.12;
    pose.tailShake = 0.03;
  },
  // Both paws ahead
  (pose, time) => {
    trail(pose, time);
    pose.lean = 1.38;
    pose.nod = -1.24;
    pose.leftArm = 2.25 + sin(time * 9) * 0.03;
    pose.rightArm = 2.25 + sin(time * 9 + 1) * 0.03;
    pose.leftArmSwing = pose.rightArmSwing = -0.35;
    pose.stretch = 0.55;
    pose.leftLeg = 0.08 + sin(time * 11) * 0.05;
    pose.rightLeg = 0.08 - sin(time * 11) * 0.05;
    pose.tailLift -= 0.12;
    pose.tailShake = 0.03;
  },
  // Arms swept back like a jet
  (pose, time) => {
    trail(pose, time);
    pose.lean = 1.38;
    pose.nod = -1.24;
    pose.leftArm = pose.rightArm = 0.85 + sin(time * 8) * 0.03;
    pose.leftArmSwing = pose.rightArmSwing = 0.55;
    pose.leftLeg = pose.rightLeg = 0.08 + sin(time * 11) * 0.04;
    pose.tailLift -= 0.12;
    pose.tailShake = 0.03;
  },
];

/** Dropping out of the sky, belly first and with everything stretched out. */
export const FALLING: readonly Take[] = [
  (pose, time) => {
    trail(pose, time);
    pose.lean = 1.2;
    pose.nod = -1;
    pose.leftArm = 1.75 + sin(time * 13) * 0.12;
    pose.rightArm = 1.75 + sin(time * 13 + 2) * 0.12;
    pose.leftArmSwing = 0.5 + sin(time * 10) * 0.1;
    pose.rightArmSwing = 0.5 - sin(time * 10) * 0.1;
    pose.leftLeg = 0.45 + sin(time * 12) * 0.12;
    pose.rightLeg = 0.45 + sin(time * 12 + 2) * 0.12;
    pose.legSpread = 0.5;
    pose.tailShake = 0.08;
  },
  // On its back, with everything up in the air
  (pose, time) => {
    trail(pose, time);
    pose.lean = -1.15;
    pose.nod = 0.7;
    pose.leftArm = 1.2 + sin(time * 13) * 0.15;
    pose.rightArm = 1.2 + sin(time * 13 + 2) * 0.15;
    pose.leftArmSwing = -1.2 + sin(time * 10) * 0.15;
    pose.rightArmSwing = -1.2 - sin(time * 10) * 0.15;
    pose.leftLeg = -0.9 + sin(time * 12) * 0.2;
    pose.rightLeg = -0.9 + sin(time * 12 + 2) * 0.2;
    pose.legSpread = 0.35;
    pose.tailShake = 0.08;
  },
];

/** How someone moves through the air, which their body follows. */
export class Wings {
  private pace = 0;
  private climb = 0;
  private bank = 0;
  private doing: 'hover' | 'fly' | 'soar' = 'hover';

  /** `speed` is over the ground and `rising` up, in m/s, and `turning` in radians a second. */
  update(speed: number, rising: number, turning: number, seconds: number) {
    const ease = 1 - Math.exp(-EASE * seconds);
    this.pace += (speed - this.pace) * ease;
    this.climb += (rising - this.climb) * ease;
    const bank = clamp(-turning * BANK.share, -BANK.most, BANK.most) * min(1, this.pace / PACE.flies / 2);
    this.bank += (bank - this.bank) * ease;
    const { flies, soars, less } = PACE;
    const stillAt = (pace: number, ...ways: string[]) => pace * (ways.includes(this.doing) ? less : 1);
    if (this.pace > stillAt(soars, 'soar')) this.doing = 'soar';
    else this.doing = this.pace > stillAt(flies, 'fly', 'soar') ? 'fly' : 'hover';
  }

  get action() {
    return this.doing;
  }

  /** Nothing of the last flight is left for the next one. */
  rest() {
    this.pace = this.climb = this.bank = 0;
    this.doing = 'hover';
  }

  /** Goes along with where it's going. Changes the pose. */
  steer(pose: Joints) {
    const { pace, climb, bank } = this;
    const flat = Math.abs(sin(pose.lean));
    // Around its own length when it lies in the air, and to the side when it's upright
    pose.roll += bank * flat;
    pose.sway += bank * (1 - flat);
    if (this.doing !== 'hover') {
      const way = Math.atan2(climb, max(pace, 1)) * STEEP;
      pose.lean -= way;
      pose.nod += way * 0.6;
      return;
    }
    const much = clamp(Math.abs(climb) / FLIGHT.speed, 0, 1);
    const to = climb > 0 ? RISING : SINKING_DOWN;
    for (const key of Object.keys(to) as (keyof Joints)[]) pose[key] += ((to[key] ?? 0) - pose[key]) * much;
  }
}

/** Straight up, chin first, and gently down like under an umbrella. */
const RISING: Partial<Joints> = {
  lean: 0.04,
  nod: -0.32,
  leftArm: 0.3,
  rightArm: 0.3,
  leftArmSwing: 0.2,
  rightArmSwing: 0.2,
  leftLeg: 0.22,
  rightLeg: 0.05,
  legSpread: 0,
  squash: 0.07,
  tailLift: -0.45,
};
const SINKING_DOWN: Partial<Joints> = {
  lean: 0.06,
  nod: 0.24,
  leftArm: 1.95,
  rightArm: 1.95,
  leftArmSwing: 0.15,
  rightArmSwing: 0.15,
  leftLeg: -0.35,
  rightLeg: -0.1,
  legSpread: 0.15,
  tailLift: 0.4,
};
