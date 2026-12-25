import { DANCE_MOVES, isLying, LYING, type Dance, type Emote, type Lying } from '@campfire/shared';

import { FALLING, FLYING, HOVERING, SOARING } from './flying';
import { turn } from './remote-motion';
import { Rounds } from './rounds';

/** Everything that moves, as one set of numbers, so any pose can blend into any other. */
export const REST = {
  hop: 0,
  /** Of the hips, from here on, and how far they are to the left of the feet, in metres. */
  lean: 0,
  sway: 0,
  twist: 0,
  shift: 0,
  /** How far the whole cat is ahead of where it would be at an even speed, in metres. */
  surge: 0,
  /** Of the chest against the hips. The head and the arms go along. */
  chestLean: 0,
  chestSway: 0,
  chestTwist: 0,
  squash: 0,
  nod: 0,
  tilt: 0,
  leftArm: 0.45,
  rightArm: 0.45,
  leftArmSwing: 0,
  rightArmSwing: 0,
  /** 1 for a paw that goes to the spot the cat reaches for, whatever its arm does otherwise. */
  leftReach: 0,
  rightReach: 0,
  /** How much longer both arms get, to fit around someone. 1 for twice as long. */
  stretch: 0,
  /** How far beside and above that spot, in metres. */
  reachSide: 0,
  reachUp: 0,
  leftLeg: 0,
  rightLeg: 0,
  legSpread: 0,
  /** 1 for legs that hang over an edge. */
  dangle: 0,
  /** Every part of the tail further up than the one before, or to the left. */
  tailLift: 0,
  tailWag: 0,
  /** Around its root instead of to the side, for lying down. */
  tailRoll: 0,
  /** The tip ahead, over the back, or below 0 away from it. */
  tailCurl: 0,
  /** All of it around to one side, and only the tip. */
  tailSwing: 0,
  tailTip: 0,
  /** 1 for straight out behind instead of curved up. */
  tailFlat: 0,
  /** How far it shakes from side to side, too fast for anything but a tail. */
  tailShake: 0,
  /** 1 for all its fur on end. */
  tailPuff: 0,
  /** How far the head is off the middle of the shoulders, to the left, in metres. */
  headShift: 0,
  /** The same, to the front. */
  headAhead: 0,
  /** How far the head presses into what it lies on, in metres. */
  headSink: 0,
  /** The head turned to its left, for shaking it. */
  headTurn: 0,
  lookTurn: 0,
  lookTilt: 0,
  lookNod: 0,
  /** Around its own length, for lying on something else than the belly. */
  roll: 0,
  /** 1 to press the bell against the neck, where there's no room for it to hang. */
  bellTuck: 0,
  /** 1 for legs that go along with the hips in the air, instead of standing on the ground. */
  loose: 0,
  /** 1 to rest on whatever part of it is lowest, 0 to stand on its feet. */
  rest: 0,
};
export type Joints = typeof REST;

/** What it does without being told to. */
type OnItsOwn = 'idle' | 'walk' | 'run' | 'jump' | 'hover' | 'fly' | 'soar' | 'fall';
export type Action = Emote | OnItsOwn;

/** One way to do something: changes the pose, for a moment in seconds, or in steps while walking. */
export type Take = (pose: Joints, time: number, effort: number) => void;

const { sin, abs, max, min, PI } = Math;
const beatOf = (time: number) => time * PI * 2;

/** How much of a little jump is spent on the ground, landing and pushing off again. */
const GROUNDED = 0.24;

/**
 * Little jumps, `height` high, one for every half turn of `phase`: squashed on the ground, stretched on the way up
 * and down. Returns how far up it is, up to 1.
 */
function bounce(pose: Joints, phase: number, height: number) {
  // From -0.5 to 0.5, with the landing in the middle
  const part = phase / PI - Math.round(phase / PI);
  if (abs(part) < GROUNDED / 2) {
    pose.hop = 0;
    pose.squash -= Math.cos((part / GROUNDED) * PI) * 0.1;
    return 0;
  }
  // From 1 when it leaves the ground, to 0 at the top, and back
  const fall = (0.5 - abs(part)) / (0.5 - GROUNDED / 2);
  const up = 1 - fall * fall;
  pose.hop = up * height;
  pose.squash += fall * 0.06;
  return up;
}

/**
 * Nobody gets ahead evenly on their feet: every landing slows them down, and every push speeds them up again.
 * `phase` is that of the jumps, or the steps, and `reach` how far they get ahead and behind, in metres.
 */
function surge(pose: Joints, phase: number, reach: number) {
  pose.surge = sin(phase * 2) * -reach;
}

/** What every way of walking has in common. */
const step: Take = (pose, stride, effort) => {
  const swing = sin(stride) * (0.45 + effort * 0.55);
  pose.leftLeg = swing;
  pose.rightLeg = -swing;
  pose.leftArmSwing = -swing * 0.9;
  pose.rightArmSwing = swing * 0.9;
  pose.leftArm = pose.rightArm = 0.45 + effort * 0.25;
  pose.hop = abs(sin(stride)) * (0.025 + effort * 0.04);
  pose.lean = effort * 0.2;
  pose.nod = effort * -0.12;
  // The hips go along with the legs, and the shoulders with the arms
  pose.twist = sin(stride) * (0.08 + effort * 0.06);
  pose.chestTwist = sin(stride) * -(0.2 + effort * 0.12);
  pose.shift = sin(stride) * 0.012;
  pose.sway = sin(stride) * 0.04;
  pose.chestSway = sin(stride) * -0.05;
  surge(pose, stride, 0.03);
};

/** Skipping: a hop on every step, one knee up and the other paw ahead. */
const skip: Take = (pose, stride, effort) => {
  // Every hop takes as long as two steps
  const side = sin(stride / 2);
  const up = bounce(pose, stride / 2, 0.05 + effort * 0.15);
  surge(pose, stride / 2, 0.07 + effort * 0.08);
  pose.leftLeg = max(0, side) * -1.15 + max(0, -side) * 0.5;
  pose.rightLeg = max(0, -side) * -1.15 + max(0, side) * 0.5;
  pose.leftArm = pose.rightArm = 0.6 + up * 0.35;
  pose.leftArmSwing = side * 1.05;
  pose.rightArmSwing = -side * 1.05;
  pose.lean = effort * 0.08;
  pose.twist = side * -0.1;
  pose.chestTwist = side * 0.3;
  pose.chestLean = 0.05 - up * 0.13;
  pose.tilt = side * 0.1;
  pose.tailLift = 0.08 + up * 0.18;
  pose.tailWag = side * 0.4;
};

/** How much of a bound is spent on the ground. */
const PUSH = 0.3;

/** Bounding like a bunny, both feet at once: it slows down where it lands, pushes off and shoots ahead. */
const bound: Take = (pose, stride, effort) => {
  const part = (stride / (PI * 2.6)) % 1;
  const landed = part < PUSH;
  const time = landed ? part / PUSH : (part - PUSH) / (1 - PUSH);
  // From 1 at the landing to -1 when it pushes off, and back in the air
  const ahead = landed ? 1 - 2 * time : 2 * smooth(0, 1, time) - 1;
  const up = landed ? 0 : 4 * time * (1 - time);
  pose.hop = up * effort * 0.34;
  pose.surge = (landed ? ahead : 2 * time - 1) * effort * 0.3;
  pose.squash = landed ? sin(time * PI) * -0.16 : 0.09 * (1 - time);
  // The feet stay behind while they push, and reach ahead for the landing
  pose.leftLeg = pose.rightLeg = 0.1 - ahead * 0.85;
  pose.leftArm = pose.rightArm = 0.75;
  pose.leftArmSwing = pose.rightArmSwing = -0.15 + ahead * 0.75;
  pose.lean = effort * (0.16 - ahead * 0.1);
  pose.chestLean = 0.05 + ahead * 0.12;
  pose.nod = -0.1 - ahead * 0.06;
  pose.tailLift = 0.05 + up * 0.25;
};

/** With its paws beside its hips. Any further in or ahead they would be inside the legs. */
const sit: Take = (pose) => {
  pose.rest = 1;
  pose.leftLeg = pose.rightLeg = -1.55;
  pose.legSpread = 0.3;
  pose.leftArm = pose.rightArm = 0.72;
  pose.leftArmSwing = pose.rightArmSwing = 0.15;
  pose.lean = -0.06;
};

/** On its belly, with its chin on the ground and its paws beside its shoulders: ahead is where the head is. */
const lie: Take = (pose) => {
  pose.rest = 1;
  pose.lean = 1.34;
  pose.nod = -1.3;
  pose.bellTuck = 1;
  pose.leftArm = pose.rightArm = 1.1;
  pose.leftArmSwing = pose.rightArmSwing = -1.25;
  pose.leftLeg = pose.rightLeg = 0.12;
  pose.legSpread = 0.15;
  pose.tailLift = -0.22;
};

/** On its left side, with its head on the ground. */
const lieOnSide: Take = (pose) => {
  pose.rest = 1;
  pose.roll = -PI / 2;
  // The head is wider than the body, which would hang in the air without a bit of give
  pose.lean = 1.45;
  pose.headShift = -0.075;
  pose.headSink = 0.045;
  // One paw under its cheek, where there'd be a gap otherwise
  pose.leftArm = 0.35;
  pose.rightArm = 0.1;
  pose.leftArmSwing = -1.8;
  pose.rightArmSwing = -1.1;
  pose.leftLeg = -0.55;
  pose.rightLeg = -0.3;
  pose.tailLift = -0.1;
};
const SIDE_TAKES: readonly Take[] = [
  lieOnSide,
  // Curled up
  (pose, time) => {
    lieOnSide(pose, time, 0);
    pose.nod = 0.22;
    pose.leftLeg = -1.15;
    pose.rightLeg = -0.95;
    pose.rightArmSwing = -1.35;
    pose.tailLift = -0.3;
  },
  // Stretched out, with a lazy paw
  (pose, time) => {
    lieOnSide(pose, time, 0);
    pose.rightArm = 0.35;
    pose.rightArmSwing = -0.9 + sin(time * 1.3) * 0.25;
    pose.leftLeg = 0.1;
    pose.rightLeg = -0.15 + sin(time * 1.3 + 1) * 0.12;
    pose.tailRoll = sin(time * 1.6) * 0.35;
  },
];

/** On its back, with its paws on its tummy. */
const lieOnBack: Take = (pose) => {
  pose.rest = 1;
  pose.roll = PI;
  pose.lean = 1.57;
  pose.headAhead = 0.085;
  pose.headSink = 0.03;
  pose.nod = 0.12;
  pose.leftArm = pose.rightArm = 0.12;
  pose.leftArmSwing = pose.rightArmSwing = -0.75;
  pose.leftLeg = pose.rightLeg = -0.35;
  pose.legSpread = 0.35;
  // Between its legs, where there's room
  pose.tailLift = -1.3;
};

/** Now and then, for a moment: up to 1 and back, `length` seconds long, every `every` seconds. */
const nowAndThen = (time: number, every: number, length: number) => {
  const part = (time % every) / length;
  return part < 1 ? sin(part * PI) : 0;
};

/** Swishing gently, which goes with anything. */
const sway: Take = (pose, time) => {
  pose.tailWag = sin(time * 1.7) * 0.2;
};

/** Up in the air, all the way from its root, but clear of the back. */
function raise(pose: Joints) {
  pose.tailLift = 0.34;
  pose.tailCurl = -0.5;
}

/** Up, with the tip bent over like a question mark: a happy cat. */
const question: Take = (pose, time) => {
  raise(pose);
  pose.tailWag = sin(time * 1.3) * 0.12 - 0.12;
  pose.tailTip = 0.85 + sin(time * 2.1) * 0.2;
};

/** Held still, but for the tip. */
const flick: Take = (pose, time) => {
  pose.tailWag = sin(time * 0.9) * 0.1;
  pose.tailTip = nowAndThen(time, 1.9, 0.35) * 0.9 - nowAndThen(time + 1.5, 1.9, 0.35) * 0.9;
};

/** All of it from one side to the other, close to the ground. */
const sweep: Take = (pose, time) => {
  pose.tailFlat = 0.6;
  pose.tailLift = 0.03;
  pose.tailSwing = sin(time * 1.5) * 0.24;
  pose.tailTip = sin(time * 1.5 - 1) * 0.35;
};

type TailMood = 'idle' | 'walk' | 'run' | 'sit' | 'guest';

/**
 * What tails do on their own, whatever the rest of the cat is up to. Moves that need the tail change it again.
 * While walking, `time` counts steps as it does for the legs.
 */
export const TAILS: Record<TailMood, readonly Take[]> = {
  idle: [
    sway,
    question,
    flick,
    sweep,
    // Straight up and trembling: so happy to see you
    (pose, time) => {
      raise(pose);
      pose.tailShake = 0.02 + nowAndThen(time, 2.4, 1.4) * 0.05;
    },
  ],
  walk: [
    (pose, stride, effort) => {
      pose.tailWag = sin(stride) * 0.25;
      pose.tailLift = effort * 0.14;
    },
    (pose, stride) => question(pose, stride / 4, 0),
    // Swinging along with the hips
    (pose, stride) => {
      pose.tailFlat = 0.35;
      pose.tailSwing = sin(stride) * -0.2;
      pose.tailTip = sin(stride - 1) * -0.35;
    },
  ],
  run: [
    // Streaming behind
    (pose, stride) => {
      pose.tailFlat = 0.85;
      pose.tailLift = 0.07 + sin(stride) * 0.06;
      pose.tailSwing = sin(stride / 2) * 0.12;
      pose.tailTip = sin(stride / 2 - 1.2) * 0.4;
    },
    // Up like a flag
    (pose, stride) => {
      raise(pose);
      pose.tailCurl += sin(stride) * 0.12;
      pose.tailWag = sin(stride) * 0.25;
    },
  ],
  sit: [
    sway,
    flick,
    // Around its paws, with the tip tapping
    (pose, time) => {
      pose.tailFlat = 1;
      pose.tailLift = 0.02;
      pose.tailSwing = 0.72;
      pose.tailTip = nowAndThen(time, 2.3, 0.3) * -0.5 - nowAndThen(time + 1.9, 2.3, 0.3) * 0.4;
    },
    // Sweeping the ground
    (pose, time) => {
      pose.tailFlat = 1;
      pose.tailLift = 0.045;
      pose.tailSwing = sin(time * 1.4) * 0.24;
      pose.tailTip = sin(time * 1.4 - 1) * 0.3;
    },
    question,
  ],
  // Reaching for the butterfly
  guest: [
    (pose, time) => {
      raise(pose);
      pose.tailCurl += sin(time * 3) * 0.12;
      pose.tailTip = sin(time * 6) * 0.25;
    },
    flick,
  ],
};

/** Reaching for the head of someone to its right, and leaning away, or its own head would be in the way. */
const reachOut: Take = (pose, time) => {
  pose.rightReach = smooth(0.1, 0.5, time) * (1 - smooth(2.6, 2.95, time));
  pose.sway = pose.rightReach * -0.2;
  pose.chestSway = pose.rightReach * -0.23;
  pose.tilt = pose.rightReach * -0.2;
  pose.leftArm = 0.5;
  pose.leftArmSwing = 0.2;
  pose.tailWag = sin(time * 5) * 0.3;
};

/** Come here! */
const openArms: Take = (pose, time) => {
  pose.leftArm = pose.rightArm = 1.42 + sin(time * 3) * 0.08;
  pose.leftArmSwing = pose.rightArmSwing = -0.5;
  pose.chestLean = 0.06;
  pose.nod = -0.08;
  pose.tailWag = sin(time * 6) * 0.35;
};

/**
 * Tummy to tummy with their heads together. Both do exactly the same, so that they fit all the time. Their heads are
 * bigger than their tummies, so they lean back a little.
 */
const hug: Take = (pose, time) => {
  // Every now and then a little tighter
  const squeeze = 0.5 - Math.cos(time * 3) * 0.5;
  pose.lean = -0.14;
  pose.chestLean = -0.18 + squeeze * 0.02;
  pose.nod = 0.06;
  pose.tilt = 0.07;
  // One arm higher than the other's, and one lower
  pose.leftArm = pose.rightArm = 0.24 - squeeze * 0.05;
  pose.leftArmSwing = -1;
  pose.rightArmSwing = -1.24;
  pose.stretch = 0.7 + squeeze * 0.1;
  pose.squash = squeeze * -0.02;
  pose.tailWag = sin(time * 4) * 0.3;
};

/** Moves start in the hips. This is how much later everything else follows, in seconds. */
const LAGS: [seconds: number, joints: (keyof Joints)[]][] = [
  [0.045, ['chestLean', 'chestSway', 'chestTwist']],
  [0.08, ['leftArm', 'rightArm', 'nod', 'tilt', 'headTurn']],
  [0.11, ['leftArmSwing', 'rightArmSwing']],
  [0.12, ['tailWag', 'tailLift', 'tailSwing']],
];

/** Adds what a cat is doing to its pose, one part of the body after the other rather than all as one. */
export function perform(take: Take | undefined, pose: Joints, time: number) {
  const before = { ...pose };
  take?.(pose, time, 0);
  for (const [seconds, joints] of LAGS) {
    const late = { ...before };
    take?.(late, max(0, time - seconds), 0);
    for (const joint of joints) pose[joint] = late[joint];
  }
}

/** Up to 1 at `from`, and back down to 0 at `to`, `ease` seconds each. */
const held = (from: number, to: number, time: number, ease = 0.35) =>
  smooth(from, from + ease, time) * (1 - smooth(to - ease, to, time));

/** Curled up on its side, breathing slowly. */
const sleep: Take = (pose, time) => {
  lieOnSide(pose, time, 0);
  const breath = sin(time * 1.3);
  pose.nod = 0.2 + breath * 0.02;
  pose.leftLeg = -1.1;
  pose.rightLeg = -0.92;
  pose.rightArmSwing = -1.32;
  pose.squash = breath * 0.022;
  pose.tailLift = -0.3;
};

/** How quickly a paw goes over someone's fur, or up and down on it, and how long it takes to follow, in seconds. */
const PATS = { stroke: 8, pat: 6, behind: 0.07 };
/** What a paw does for a pat, by which way of doing it that is, and how often it has done so. */
export function patsUntil(style: number, time: number) {
  const how = style === 0 ? 'stroke' : 'pat';
  // Each stroke begins where the last one turned around
  const turned = how === 'stroke' ? 0.5 : 0;
  return { how, count: Math.floor(((time - PATS.behind) * PATS[how]) / Math.PI - turned) } as const;
}

/** The different ways to do everything, described for one side: half of the time they're mirrored. */
export const POSES: Record<Action, readonly Take[]> = {
  idle: [
    () => {},
    // From one foot to the other
    (pose, time) => {
      pose.shift = sin(time * 1.5) * 0.028;
      pose.sway = sin(time * 1.5) * 0.05;
      pose.chestSway = sin(time * 1.5) * -0.08;
    },
    // Paws together in front
    (pose, time) => {
      pose.leftArm = pose.rightArm = 0.38;
      pose.leftArmSwing = pose.rightArmSwing = -0.75;
      pose.twist = sin(time * 1.9) * 0.05;
      pose.chestTwist = sin(time * 1.9 - 0.4) * 0.1;
    },
    // Tapping a foot
    (pose, time) => {
      pose.leftLeg = -0.3 * max(0, sin(time * 8));
      pose.tilt = 0.06;
    },
    // Paws behind the back, tail up
    (pose, time) => {
      pose.leftArmSwing = pose.rightArmSwing = 0.65;
      pose.leftArm = pose.rightArm = 0.55;
      pose.tailWag = sin(time * 3.4) * 0.3;
      pose.tailLift = 0.08;
    },
  ],
  walk: [
    step,
    // A spring in its step
    (pose, stride, effort) => {
      step(pose, stride, effort);
      pose.hop *= 1.7;
      pose.surge *= 1.7;
      pose.tilt = sin(stride) * 0.09;
      pose.tailLift += 0.06;
    },
    // Arms out, like on a tightrope
    (pose, stride, effort) => {
      step(pose, stride, effort);
      pose.leftArm = 1.15 + sin(stride) * 0.22;
      pose.rightArm = 1.15 - sin(stride) * 0.22;
      pose.leftArmSwing *= 0.3;
      pose.rightArmSwing *= 0.3;
    },
    // Shoulders and hips along
    (pose, stride, effort) => {
      step(pose, stride, effort);
      pose.twist *= 1.9;
      pose.chestTwist *= 1.7;
      pose.sway *= 1.8;
      pose.shift *= 2;
      pose.tailWag *= 1.5;
    },
    skip,
    // Marching, knees and chin up
    (pose, stride, effort) => {
      step(pose, stride, effort);
      const side = sin(stride);
      pose.leftLeg = max(0, side) * 0.3 - max(0, -side) * 1.05;
      pose.rightLeg = max(0, -side) * 0.3 - max(0, side) * 1.05;
      pose.leftArmSwing = side * -0.95;
      pose.rightArmSwing = side * 0.95;
      pose.lean = 0;
      pose.chestLean = -0.08;
      pose.nod = -0.06;
      pose.tailLift = 0.16;
    },
    // Waddling like a penguin
    (pose, stride, effort) => {
      step(pose, stride, effort);
      const side = sin(stride);
      pose.leftLeg *= 0.6;
      pose.rightLeg *= 0.6;
      pose.shift = side * 0.03;
      pose.sway = side * 0.12;
      pose.chestSway = side * 0.08;
      pose.tilt = side * -0.1;
      pose.leftArm = pose.rightArm = 0.85;
      pose.leftArmSwing = pose.rightArmSwing = 0.25;
      pose.tailWag = side * 0.5;
    },
  ],
  run: [
    step,
    skip,
    // Paws trailing behind, head first
    (pose, stride, effort) => {
      step(pose, stride, effort);
      pose.lean = effort * 0.3;
      pose.chestLean = 0.12;
      pose.nod = -0.32;
      pose.leftArm = 0.55 + sin(stride * 2) * 0.06;
      pose.rightArm = 0.55 - sin(stride * 2) * 0.06;
      pose.leftArmSwing = pose.rightArmSwing = 1.15;
      pose.chestTwist *= 0.4;
      pose.tailLift = 0.05;
    },
    bound,
    // Arms out, a plane that flies its curves
    (pose, stride, effort) => {
      step(pose, stride, effort);
      const curve = sin(stride / 5);
      pose.leftArm = 1.5 + curve * 0.35;
      pose.rightArm = 1.5 - curve * 0.35;
      pose.leftArmSwing = pose.rightArmSwing = 0.15;
      pose.sway += curve * 0.08;
      pose.chestSway = curve * 0.16;
      pose.chestTwist = curve * 0.1;
      pose.tilt = curve * -0.08;
    },
  ],
  jump: [
    (pose) =>
      Object.assign(pose, { leftArm: 1.7, rightArm: 1.7, leftLeg: -0.5, rightLeg: 0.5, squash: 0.06, tailLift: 0.18 }),
    // Tucked up
    (pose) => {
      pose.leftLeg = pose.rightLeg = -0.95;
      pose.legSpread = 0.2;
      pose.leftArm = pose.rightArm = 1.2;
      pose.leftArmSwing = pose.rightArmSwing = -0.4;
      pose.tailLift = 0.22;
    },
    // One paw ahead, off to save the day
    (pose) => {
      Object.assign(pose, { leftArm: 2.2, leftArmSwing: -0.5, rightArm: 0.7, rightArmSwing: 0.5 });
      Object.assign(pose, { leftLeg: 0.65, rightLeg: 0.15, lean: 0.16, sway: 0.08, tailLift: 0.1 });
    },
    // Both paws up, wiggling its feet
    (pose, time) => {
      pose.leftArm = pose.rightArm = 2.15;
      pose.leftArmSwing = pose.rightArmSwing = 0.35;
      pose.leftLeg = sin(time * 22) * 0.35;
      pose.rightLeg = -pose.leftLeg;
      pose.squash = 0.08;
    },
    // Heels up behind
    (pose) => {
      pose.leftLeg = 0.85;
      pose.rightLeg = 0.7;
      pose.leftArm = pose.rightArm = 1.45;
      pose.leftArmSwing = pose.rightArmSwing = 0.4;
      pose.lean = -0.08;
      pose.tailLift = 0.2;
    },
  ],
  hover: HOVERING,
  fly: FLYING,
  soar: SOARING,
  fall: FALLING,
  wave: [
    // Out to the side and forward, as straight up the head would hide it
    (pose, time) => {
      const wave = sin(beatOf(time) * 2.2);
      pose.rightArm = 2.05 + wave * 0.34;
      pose.rightArmSwing = 0.6;
      pose.shift = 0.03;
      pose.sway = 0.05;
      pose.chestSway = -0.02 + wave * 0.035;
      pose.chestTwist = 0.12;
      pose.tilt = 0.12;
      // The tail joins in
      raise(pose);
      pose.tailWag = wave * -0.45;
    },
    // With both, from one side to the other
    (pose, time) => {
      const side = sin(beatOf(time) * 1.2);
      pose.leftArm = 1.9 + side * 0.4;
      pose.rightArm = 1.9 - side * 0.4;
      pose.leftArmSwing = pose.rightArmSwing = 0.5;
      pose.shift = side * -0.035;
      pose.sway = side * -0.06;
      pose.chestSway = side * 0.17;
      pose.tilt = side * 0.08;
    },
    // On its toes, to be seen from far away
    (pose, time) => {
      const wave = sin(beatOf(time) * 2.6);
      bounce(pose, beatOf(time) * 1.3, 0.09);
      pose.rightArm = 2.1 + wave * 0.45;
      pose.rightArmSwing = 0.6;
      pose.leftArm = 0.6;
      pose.chestSway = 0.1 + wave * 0.04;
      pose.chestLean = -0.06;
      pose.tailWag = sin(beatOf(time) * 1.3) * 0.35;
    },
  ],
  bow: [
    // One paw on its belly, and the other one out of the way
    (pose, time) => {
      const down = held(0.1, 2, time, 0.5);
      pose.lean = down * 0.24;
      pose.chestLean = down * 0.5;
      pose.nod = down * 0.22;
      pose.rightArm = 0.3;
      pose.rightArmSwing = -0.95;
      pose.leftArm = 0.4 + down * 0.8;
      pose.leftArmSwing = down * 0.6;
      pose.tailLift = down * 0.22;
    },
    // Paws out and one foot back, as with a dress
    (pose, time) => {
      const down = held(0.1, 2, time, 0.45);
      pose.leftArm = pose.rightArm = 0.5 + down * 0.55;
      pose.leftArmSwing = pose.rightArmSwing = 0.15;
      pose.leftLeg = down * 0.5;
      pose.squash = down * -0.08;
      pose.chestLean = down * 0.22;
      pose.nod = down * 0.2;
      pose.tilt = down * 0.14;
      pose.tailWag = sin(time * 5) * 0.25;
    },
  ],
  yes: [
    (pose, time) => {
      const nod = max(0, sin(beatOf(time) * 1.9)) * held(0, 1.6, time, 0.15);
      pose.nod = nod * 0.34 - 0.06;
      pose.chestLean = nod * 0.09;
      pose.leftArm = pose.rightArm = 0.35;
    },
    // With all of it
    (pose, time) => {
      const nod = bounce(pose, beatOf(time) * 1.15, 0.05);
      pose.nod = 0.26 - nod * 0.36;
      pose.chestLean = 0.12 - nod * 0.14;
      pose.leftArm = pose.rightArm = 0.45;
      pose.leftArmSwing = pose.rightArmSwing = -0.95 + nod * 0.3;
      pose.tailLift = 0.1 + nod * 0.15;
    },
  ],
  no: [
    (pose, time) => {
      const side = sin(beatOf(time) * 1.5) * held(0, 1.8, time, 0.15);
      pose.headTurn = side * 0.42;
      pose.chestTwist = side * -0.08;
      pose.nod = 0.05;
      pose.leftArm = pose.rightArm = 0.3;
    },
    // Paws going along: no no no
    (pose, time) => {
      const side = sin(beatOf(time) * 1.8) * held(0, 1.8, time, 0.15);
      pose.headTurn = side * -0.36;
      pose.leftArm = pose.rightArm = 0.55 + side * 0.3;
      pose.rightArm = 0.55 - side * 0.3;
      pose.leftArmSwing = pose.rightArmSwing = -1.25;
      pose.chestLean = -0.06;
      pose.tailWag = side * 0.3;
    },
  ],
  shrug: [
    (pose, time) => {
      const up = held(0.05, 1.7, time);
      pose.leftArm = pose.rightArm = 0.3 + up * 0.95;
      pose.leftArmSwing = pose.rightArmSwing = up * -0.55;
      pose.squash = up * -0.03;
      pose.nod = up * 0.06;
      pose.tilt = up * 0.24;
      pose.chestSway = up * -0.05;
    },
    // Who knows? Looking to either side
    (pose, time) => {
      const up = held(0.05, 1.7, time);
      pose.leftArm = 0.3 + up * (0.95 + sin(time * 7) * 0.12);
      pose.rightArm = 0.3 + up * (0.95 - sin(time * 7) * 0.12);
      pose.leftArmSwing = pose.rightArmSwing = up * -0.45;
      pose.headTurn = sin(time * 3.6) * 0.3 * up;
      pose.chestLean = up * -0.08;
      pose.tilt = up * -0.1;
    },
  ],
  kiss: [
    // From the mouth, and off it goes
    (pose, time) => {
      const away = smooth(0.75, 1.15, time);
      const up = held(0, 2.1, time, 0.3);
      pose.rightArm = up * (0.1 + away * 1);
      pose.rightArmSwing = up * (-2.05 + away * 0.75);
      pose.stretch = up * (1 - away) * 0.35;
      pose.chestLean = up * (-0.04 + away * 0.18);
      pose.nod = up * (0.02 - away * 0.12);
      pose.tilt = away * up * 0.14;
      pose.leftArm = 0.35;
      pose.leftArmSwing = away * up * 0.5;
      pose.leftLeg = away * up * 0.5;
      raise(pose);
    },
    // One with either paw
    (pose, time) => {
      const away = smooth(0.7, 1.15, time);
      const up = held(0, 2.1, time, 0.3);
      pose.leftArm = pose.rightArm = up * (0.05 + away * 1.25);
      pose.leftArmSwing = pose.rightArmSwing = up * (-2 + away * 0.9);
      pose.stretch = up * (1 - away) * 0.35;
      pose.chestLean = up * (0.02 + away * 0.1);
      pose.hop = during(0.7, 1.2, time) * 0.07;
      raise(pose);
    },
  ],
  love: [
    // Paws at its cheeks, swaying
    (pose, time) => {
      const up = held(0, 2.7, time);
      const side = sin(time * 3.4);
      pose.leftArm = pose.rightArm = up * 2.5;
      pose.leftArmSwing = pose.rightArmSwing = up * 1.1;
      pose.shift = side * 0.03;
      pose.sway = side * 0.05;
      pose.chestSway = side * 0.1;
      pose.tilt = side * 0.12;
      raise(pose);
      pose.tailWag = side * 0.4;
    },
    // Paws at its heart, and up on its toes
    (pose, time) => {
      const up = held(0, 2.7, time);
      bounce(pose, beatOf(time) * 1.2, 0.035);
      pose.leftArm = pose.rightArm = 0.2 * up;
      pose.leftArmSwing = pose.rightArmSwing = -1.15 * up;
      pose.tilt = sin(time * 2.6) * 0.16;
      pose.chestTwist = sin(time * 2.6) * 0.16;
      pose.nod = -0.04;
      raise(pose);
      pose.tailTip = 0.7;
    },
  ],
  shy: [
    // Turning from side to side, with a foot that doesn't know where to go
    (pose, time) => {
      const side = sin(time * 3);
      pose.leftArm = pose.rightArm = 0.26;
      pose.leftArmSwing = pose.rightArmSwing = -0.8;
      pose.twist = side * 0.2;
      pose.chestTwist = side * 0.16;
      pose.nod = 0.15;
      pose.tilt = 0.14;
      pose.leftLeg = 0.3 + sin(time * 6) * 0.12;
      pose.tailLift = -0.15;
      pose.tailSwing = 0.4;
    },
    // Hiding its face, and having a look after all
    (pose, time) => {
      const hidden = held(0, 2.6, time) * (1 - during(1.1, 1.9, time) * 0.7);
      pose.leftArm = pose.rightArm = hidden * 0.25;
      pose.leftArmSwing = pose.rightArmSwing = hidden * -2.42;
      pose.stretch = hidden * 0.85;
      pose.nod = hidden * 0.16;
      pose.chestLean = 0.05;
      pose.twist = sin(time * 3.4) * 0.08;
      pose.squash = hidden * -0.04;
      pose.tailLift = -0.2;
    },
  ],
  gasp: [
    // A jump back
    (pose, time) => {
      const start = 1 - smooth(0.25, 1.7, time);
      pose.hop = during(0, 0.35, time) * 0.16;
      pose.surge = smooth(0, 0.3, time) * -0.08 * start;
      pose.lean = start * -0.12;
      pose.chestLean = start * -0.14;
      pose.leftArm = pose.rightArm = 0.4 + start * 1.15;
      pose.leftArmSwing = pose.rightArmSwing = start * -0.35;
      pose.tailLift = start * 0.35;
      pose.tailPuff = start * 0.7;
    },
    // Paws at its cheeks
    (pose, time) => {
      const start = held(0, 1.8, time, 0.18);
      pose.hop = during(0, 0.3, time) * 0.08;
      pose.leftArm = pose.rightArm = start * 2.45;
      pose.leftArmSwing = pose.rightArmSwing = start * 1.1;
      pose.nod = start * -0.12;
      pose.chestLean = start * -0.1;
      pose.tailLift = start * 0.3;
      pose.tailPuff = start * 0.7;
    },
  ],
  cry: [
    // Rubbing its eyes
    (pose, time) => {
      const up = held(0, 3.1, time);
      const rub = sin(time * 11);
      pose.leftArm = up * (0.3 + rub * 0.09);
      pose.rightArm = up * (0.3 - rub * 0.09);
      pose.leftArmSwing = up * (-2.42 + rub * 0.08);
      pose.rightArmSwing = up * (-2.42 - rub * 0.08);
      pose.stretch = up * 0.85;
      pose.chestLean = up * 0.12;
      pose.nod = up * 0.14;
      pose.squash = sin(time * 14) * 0.012 - up * 0.04;
      pose.tailLift = -0.28;
    },
    // Head back, for everyone to hear
    (pose, time) => {
      const up = held(0, 3.1, time);
      const sob = sin(time * 9);
      pose.nod = up * (-0.3 + sob * 0.03);
      pose.chestLean = up * (-0.08 + sob * 0.025);
      pose.leftArm = pose.rightArm = 0.3 + up * (0.2 + sob * 0.05);
      pose.leftArmSwing = pose.rightArmSwing = up * 0.2;
      pose.squash = up * sob * 0.02;
      pose.tailLift = -0.28;
    },
  ],
  grumpy: [
    // Stomping
    (pose, time) => {
      const side = sin(beatOf(time) * 1.1);
      const foot = abs(side) ** 0.6;
      pose.leftLeg = side > 0 ? foot * -0.75 : 0;
      pose.rightLeg = side < 0 ? foot * -0.75 : 0;
      pose.sway = side * -0.05;
      pose.squash = (1 - foot) * -0.05;
      pose.leftArm = pose.rightArm = 0.45;
      pose.leftArmSwing = 0.25 - side * 0.3;
      pose.rightArmSwing = 0.25 + side * 0.3;
      pose.chestLean = 0.13;
      pose.nod = 0.06;
      pose.tailSwing = side * 0.6;
      pose.tailLift = -0.05;
    },
    // Arms crossed, not looking, one foot tapping
    (pose, time) => {
      const away = held(0, 2.5, time);
      pose.leftArm = pose.rightArm = away * -0.1;
      pose.leftArmSwing = away * -1.05;
      pose.rightArmSwing = away * -0.85;
      pose.twist = away * 0.22;
      pose.headTurn = away * 0.4;
      pose.nod = away * -0.1;
      pose.leftLeg = away * -0.28 * max(0, sin(time * 15));
      pose.tailSwing = sin(time * 6) * 0.6;
    },
  ],
  stretch: [
    // Paws up as high as they go
    (pose, time) => {
      const up = held(0.1, 2.6, time, 0.7);
      const shake = sin(time * 26) * 0.02 * held(0.9, 2, time, 0.3);
      pose.leftArm = 0.3 + up * (2 + shake);
      pose.rightArm = 0.3 + up * (2 - shake);
      pose.leftArmSwing = pose.rightArmSwing = up * 0.45;
      pose.stretch = up * 0.25;
      pose.squash = up * 0.08;
      pose.chestLean = up * -0.16;
      pose.nod = up * -0.14;
      raise(pose);
      pose.tailLift = 0.05 + up * 0.3;
    },
    // To one side, and to the other
    (pose, time) => {
      const side = held(0, 1.4, time, 0.45) - held(1.25, 2.7, time, 0.45);
      pose.leftArm = 0.5 + max(0, side) * 1.75;
      pose.rightArm = 0.5 + max(0, -side) * 1.75;
      pose.leftArmSwing = max(0, side) * 0.35;
      pose.rightArmSwing = max(0, -side) * 0.35;
      pose.stretch = abs(side) * 0.2;
      pose.shift = side * 0.04;
      pose.sway = side * -0.05;
      pose.chestSway = side * -0.3;
      pose.tilt = side * -0.16;
      pose.tailWag = side * 0.4;
    },
  ],
  sleep: [
    sleep,
    // Dreaming of running
    (pose, time) => {
      sleep(pose, time, 0);
      const dream = nowAndThen(time, 7, 1.6);
      pose.leftLeg += sin(time * 17) * 0.14 * dream;
      pose.rightLeg -= sin(time * 17) * 0.14 * dream;
      pose.rightArmSwing += sin(time * 15) * 0.12 * dream;
      pose.tailSwing = sin(time * 9) * 0.25 * dream;
    },
  ],
  cheer: [
    // Paws up, and higher with every jump
    (pose, time) => {
      const up = bounce(pose, beatOf(time) * 1.1, 0.22);
      pose.leftArm = pose.rightArm = 1.8 + up * 0.5;
      pose.leftArmSwing = pose.rightArmSwing = 0.25 + up * 0.3;
      pose.leftLeg = up * 0.35;
      pose.rightLeg = up * -0.15;
      pose.chestLean = 0.08 - up * 0.18;
      pose.nod = -0.02 - up * 0.16;
      pose.tailLift = up * 0.15;
    },
    // One paw after the other
    (pose, time) => {
      const side = sin(beatOf(time) * 1.4);
      bounce(pose, beatOf(time) * 1.4, 0.12);
      pose.leftArm = 1.4 + side * 0.85;
      pose.rightArm = 1.4 - side * 0.85;
      pose.leftArmSwing = pose.rightArmSwing = 0.4;
      pose.shift = side * 0.025;
      pose.chestSway = side * 0.15;
      pose.chestTwist = side * -0.14;
      pose.nod = -0.1;
      // Round and round
      pose.tailFlat = 0.5;
      pose.tailLift = 0.16 + Math.cos(beatOf(time) * 1.4) * 0.16;
      pose.tailSwing = side * 0.3;
    },
    // Kicking its feet up
    (pose, time) => {
      const up = bounce(pose, beatOf(time), 0.26);
      pose.leftArm = pose.rightArm = 1.5 + up * 0.7;
      pose.leftArmSwing = pose.rightArmSwing = 0.4;
      pose.leftLeg = up * -0.7;
      pose.rightLeg = up * 0.6;
      pose.chestTwist = up * 0.18;
      pose.chestLean = 0.08 - up * 0.16;
      pose.nod = up * -0.1;
      pose.tailLift = up * 0.2;
    },
  ],
  laugh: [
    // Holding its belly, shoulders shaking
    (pose, time) => {
      const shake = sin(beatOf(time) * 4);
      pose.chestLean = -0.1 + shake * 0.05;
      pose.nod = -0.22 - shake * 0.05;
      pose.squash = shake * 0.02;
      pose.leftArm = pose.rightArm = 0.2;
      pose.leftArmSwing = pose.rightArmSwing = -0.85 - shake * 0.08;
      pose.chestSway = sin(beatOf(time) * 0.7) * 0.07;
      pose.shift = sin(beatOf(time) * 0.7) * -0.015;
    },
    // Doubled over
    (pose, time) => {
      const shake = sin(beatOf(time) * 3.4);
      const down = 0.5 - Math.cos(beatOf(time) * 0.8) * 0.5;
      pose.lean = 0.08 + down * 0.1;
      pose.chestLean = 0.12 + down * 0.24 + shake * 0.045;
      pose.nod = down * 0.1 + shake * 0.05;
      pose.squash = down * -0.05;
      pose.leftArm = pose.rightArm = 0.15;
      pose.leftArmSwing = pose.rightArmSwing = -0.8 - down * 0.15;
    },
    // Slapping its leg
    (pose, time) => {
      const slap = abs(sin(beatOf(time) * 1.5));
      const shake = sin(beatOf(time) * 3.4);
      pose.tilt = 0.14;
      pose.nod = -0.14 + shake * 0.05;
      pose.shift = -0.025;
      pose.chestSway = 0.1 + slap * 0.05;
      pose.chestLean = 0.2 - slap * 0.12 + shake * 0.03;
      pose.chestTwist = slap * 0.12;
      pose.rightArm = 0.35 + slap * 0.15;
      pose.rightArmSwing = -0.3 - slap * 0.75;
      pose.leftArm = 0.2;
      pose.leftArmSwing = -0.8;
    },
  ],
  dance: [
    // From one foot to the other
    (pose, time) => {
      const side = sin(beatOf(time) * 1.05);
      bounce(pose, beatOf(time) * 1.05, 0.07);
      pose.shift = side * 0.03;
      pose.sway = side * 0.02;
      pose.twist = side * 0.12;
      pose.chestSway = side * 0.16;
      pose.chestTwist = side * 0.25;
      pose.tilt = side * -0.2;
      pose.leftArm = 1.35 + side * 0.7;
      pose.rightArm = 1.35 - side * 0.7;
      pose.leftLeg = side * 0.35;
      pose.rightLeg = side * -0.35;
      pose.tailWag = side * 0.45;
    },
    // Twisting, with its paws in front
    (pose, time) => {
      const side = sin(beatOf(time) * 1.5);
      bounce(pose, beatOf(time) * 1.5, 0.02);
      pose.twist = side * 0.28;
      pose.chestTwist = side * 0.36;
      pose.leftArm = pose.rightArm = 0.5;
      pose.leftArmSwing = -0.9 - side * 0.5;
      pose.rightArmSwing = -0.9 + side * 0.5;
      pose.tilt = side * 0.1;
      pose.tailWag = side * -0.5;
    },
    // Kicks
    (pose, time) => {
      const side = sin(beatOf(time) * 0.9);
      const kick = bounce(pose, beatOf(time) * 0.9, 0.09);
      pose.leftLeg = max(0, side) * -0.95;
      pose.rightLeg = max(0, -side) * -0.95;
      pose.shift = side * -0.03;
      pose.chestTwist = side * 0.22;
      pose.lean = kick * -0.03;
      pose.chestLean = kick * -0.1;
      pose.leftArm = pose.rightArm = 1.2;
      pose.leftArmSwing = side * 0.5;
      pose.rightArmSwing = side * -0.5;
      pose.tailWag = side * 0.35;
    },
    // Paws in the air
    (pose, time) => {
      const side = sin(beatOf(time) * 1.05);
      bounce(pose, beatOf(time) * 1.05, 0.05);
      pose.leftArm = 2.05 + side * 0.25;
      pose.rightArm = 2.05 - side * 0.25;
      pose.leftArmSwing = pose.rightArmSwing = 0.45;
      pose.shift = side * 0.035;
      pose.sway = side * 0.03;
      pose.chestSway = side * 0.19;
      pose.tilt = side * -0.12;
      pose.tailWag = side * 0.5;
    },
    // Pointing to one side and the other
    (pose, time) => {
      const side = sin(beatOf(time) * 0.8);
      bounce(pose, beatOf(time) * 1.6, 0.05);
      pose.leftArm = side > 0 ? 1.75 : 0.35;
      pose.rightArm = side > 0 ? 0.35 : 1.75;
      pose.shift = side * -0.03;
      pose.twist = side * -0.08;
      pose.chestTwist = side * -0.26;
      pose.chestSway = side * 0.08;
      pose.tilt = side * -0.16;
      pose.tailWag = side * 0.4;
    },
    // Hips first
    (pose, time) => {
      const side = sin(beatOf(time) * 1.05);
      bounce(pose, beatOf(time) * 1.05, 0.025);
      pose.shift = side * -0.05;
      pose.sway = side * -0.12;
      pose.twist = side * 0.2;
      pose.chestSway = side * 0.26;
      pose.chestTwist = side * -0.42;
      pose.tilt = side * -0.14;
      pose.leftArm = 1.2 + side * 0.65;
      pose.rightArm = 1.2 - side * 0.65;
      pose.leftArmSwing = side * 0.45;
      pose.rightArmSwing = side * -0.45;
      pose.leftLeg = max(0, side) * -0.35;
      pose.rightLeg = max(0, -side) * -0.35;
      pose.tailWag = side * 0.5;
    },
    // Twisting: the shoulders one way, the hips the other
    (pose, time) => {
      const side = sin(beatOf(time) * 1.5);
      const down = 0.5 - Math.cos(beatOf(time) * 0.375) * 0.5;
      pose.twist = side * 0.55;
      pose.chestTwist = side * -1;
      pose.shift = side * 0.025;
      pose.squash = -0.02 - down * 0.09;
      pose.chestLean = 0.04 + down * 0.12;
      pose.nod = down * -0.12;
      pose.leftArm = pose.rightArm = 0.55;
      pose.leftArmSwing = -0.95 - side * 0.5;
      pose.rightArmSwing = -0.95 + side * 0.5;
      pose.tilt = side * 0.08;
      pose.tailWag = side * -0.5;
    },
  ],
  openArms: [
    openArms,
    // On its toes with excitement
    (pose, time) => {
      openArms(pose, time, 0);
      bounce(pose, time * 7, 0.035);
    },
    // Tilting its head: please?
    (pose, time) => {
      openArms(pose, time, 0);
      pose.tilt = sin(time * 1.8) * 0.16;
      pose.chestSway = sin(time * 1.8) * 0.06;
    },
  ],
  pat: [
    // Stroking
    (pose, time) => {
      reachOut(pose, time, 0);
      pose.reachSide = sin(time * PATS.stroke) * 0.09;
    },
    // Pat, pat, pat
    (pose, time) => {
      reachOut(pose, time, 0);
      pose.reachUp = abs(sin(time * PATS.pat)) * 0.09;
    },
  ],
  hug: [
    hug,
    // Patting each other's back
    (pose, time) => {
      hug(pose, time, 0);
      pose.rightArm += abs(sin(time * 7)) * 0.2;
      pose.tailWag = sin(time * 7) * 0.35;
    },
    // Too happy to keep both feet on the ground
    (pose, time) => {
      hug(pose, time, 0);
      const up = smooth(0.7, 1.1, time) * (1 - smooth(3.1, 3.5, time));
      pose.leftLeg = up * 0.95;
      pose.tailLift = up * 0.2;
    },
  ],
  lie: [
    lie,
    // Flat out, with its paws along its sides
    (pose, time) => {
      lie(pose, time, 0);
      pose.nod = -1.2;
      pose.leftArm = pose.rightArm = 0.5;
      pose.leftArmSwing = pose.rightArmSwing = -0.15;
      pose.tailRoll = sin(time * 1.1) * 0.4;
    },
    // Kicking its feet
    (pose, time) => {
      lie(pose, time, 0);
      pose.leftLeg = 0.48 + sin(time * 5) * 0.3;
      pose.rightLeg = 0.48 - sin(time * 5) * 0.3;
      pose.lookTilt += sin(time * 1.6) * 0.08;
    },
  ],
  lieLeft: SIDE_TAKES,
  lieRight: SIDE_TAKES,
  lieBack: [
    lieOnBack,
    // Like a star
    (pose, time) => {
      lieOnBack(pose, time, 0);
      pose.leftArm = pose.rightArm = 1.75;
      pose.leftArmSwing = pose.rightArmSwing = 0;
      pose.leftLeg = pose.rightLeg = -0.1;
      pose.legSpread = 0.6;
    },
    // Wiggling its feet in the air
    (pose, time) => {
      lieOnBack(pose, time, 0);
      pose.leftLeg = -1.2 + sin(time * 4.5) * 0.3;
      pose.rightLeg = -1.2 - sin(time * 4.5) * 0.3;
      pose.tilt = sin(time * 1.5) * 0.1;
    },
    // Reaching for something up there
    (pose, time) => {
      lieOnBack(pose, time, 0);
      pose.leftArmSwing = -1.5 + sin(time * 3.2) * 0.35;
      pose.rightArmSwing = -1.5 - sin(time * 3.2) * 0.35;
      pose.leftLeg = -0.8;
    },
  ],
  sit: [
    sit,
    // Swinging its feet
    (pose, time) => {
      sit(pose, time, 0);
      pose.leftLeg += sin(time * 4) * 0.14 - 0.18;
      pose.rightLeg += sin(time * 4 + PI) * 0.14 - 0.18;
      pose.leftArmSwing = pose.rightArmSwing = 0.4;
    },
    // Leaning back on its paws
    (pose, time) => {
      sit(pose, time, 0);
      pose.lean = -0.2;
      pose.leftLeg = pose.rightLeg = -1.3;
      pose.leftArm = pose.rightArm = 0.55;
      pose.leftArmSwing = pose.rightArmSwing = 0.6;
      pose.nod = 0.08;
    },
    // Humming along to something, paws in its lap
    (pose, time) => {
      sit(pose, time, 0);
      pose.leftArm = pose.rightArm = 0.22;
      pose.leftArmSwing = pose.rightArmSwing = -1.2;
      pose.sway = sin(time * 2.1) * 0.06;
      pose.tilt = sin(time * 2.1) * 0.1;
      pose.tailWag = sin(time * 2.1) * 0.3;
    },
    // Paws on its knees
    (pose, time) => {
      sit(pose, time, 0);
      pose.lean = 0.05;
      pose.leftArm = pose.rightArm = 0.42;
      pose.leftArmSwing = pose.rightArmSwing = -1.1;
      pose.nod = -0.06;
    },
  ],
};

/** Sitting on an edge, with its legs hanging down and swinging a little. Changes the pose. */
export function dangle(pose: Joints, time: number) {
  pose.dangle = 1;
  pose.leftLeg += 0.6 + sin(time * 2.6) * 0.16;
  pose.rightLeg += 0.6 + sin(time * 2.6 + PI) * 0.16;
  pose.legSpread = 0.12;
}

/** One paw at its cheek, which leans into it. Changes the pose. */
export function scratch(pose: Joints, time: number) {
  const rub = sin(time * 24);
  pose.rightArm = 2.5 + rub * 0.16;
  pose.rightArmSwing = 1.15 + rub * 0.2;
  pose.chestSway += 0.05;
}

/**
 * Enjoying a paw on its head, whatever else it's doing, and bowing down to it. `from` is the way to whoever that is,
 * in radians to the left. Changes the pose.
 */
export function enjoy(pose: Joints, time: number, from: number) {
  pose.lookNod = 0.14;
  pose.lookTurn = 0;
  pose.lookTilt = sin(time * 8) * 0.07;
  if (abs(pose.lean) > 1) return;
  // Backwards nobody bows
  const [ahead, left] = [max(0, Math.cos(from)), sin(from)];
  pose.chestLean += ahead * 0.34;
  pose.chestSway -= left * 0.34;
  if (pose.rest > 0) return;
  // Far enough down that nobody has to reach up past their own head
  pose.lean += ahead * 0.3;
  pose.sway -= left * 0.3;
  pose.squash -= 0.08;
  raise(pose);
  pose.tailShake = 0.03;
}

/** How long someone is beside themselves with joy for somebody else, in seconds. */
const JOY = { from: 0.15, fades: 1.7, until: 2.3 };

/** Happy for someone else: hopping on its feet or on its seat, and clapping if its paws are free. Changes the pose. */
export function rejoice(
  pose: Joints,
  time: number,
  joy: number,
  { standing, claps }: { standing: boolean; claps: boolean },
) {
  const amount = joy * smooth(0, JOY.from, time) * (1 - smooth(JOY.fades, JOY.until, time));
  if (amount <= 0) return;
  const swing = sin(time * 9);
  const up = abs(swing) * amount;
  if (standing) pose.hop += up * 0.1;
  pose.squash += (abs(swing) - 0.5) * 0.09 * amount;
  pose.chestSway += swing * 0.07 * amount;
  pose.lookTilt += swing * 0.06 * amount;
  pose.tailWag += sin(time * 12) * 0.4 * amount;
  if (!claps) return;
  const clap = min(1, amount * 1.6);
  const open = 0.5 - Math.cos(time * 18) / 2;
  for (const arm of ['leftArm', 'rightArm'] as const) {
    pose[arm] += (open * 0.55 - 0.32 - pose[arm]) * clap;
    pose[`${arm}Swing`] += (-1.3 - pose[`${arm}Swing`]) * clap;
  }
}

/** Little steps, to turn around on the spot. `amount` goes up to 1. Changes the pose. */
export function shuffle(pose: Joints, time: number, amount: number) {
  const foot = sin(time * 13);
  pose.leftLeg += max(0, foot) * -0.5 * amount;
  pose.rightLeg += max(0, -foot) * -0.5 * amount;
  pose.shift += foot * -0.012 * amount;
  pose.sway += foot * 0.03 * amount;
  pose.hop += abs(foot) * 0.018 * amount;
}

/** A burning tail comes before anything else: paws flapping, and hopping from one foot to the other. */
export function flail(pose: Joints, time: number, standing: boolean) {
  const flap = sin(time * 26);
  pose.leftArm = 1.75 + flap * 0.4;
  pose.rightArm = 1.75 - flap * 0.4;
  pose.leftArmSwing = pose.rightArmSwing = 0.3;
  raise(pose);
  if (!standing) return;
  const foot = sin(time * 17);
  pose.leftLeg = max(0, foot) * -0.75;
  pose.rightLeg = max(0, -foot) * -0.75;
  pose.hop = abs(foot) * 0.06;
}

/** Keeps what hangs from its left paw off its body. Changes the pose. */
export function armOut(pose: Joints) {
  pose.leftArm = max(pose.leftArm, 1.05);
  pose.leftArmSwing = min(max(pose.leftArmSwing, -0.6), 0.5);
}

/** How quickly paws paddle, and beat the water in deep water, and how far they are behind what they're told. */
const PADDLE = { swims: 7, struggles: 13, behind: 0.06 };
/** How often its left paw has begun to pull through the water, and how often either of them has beaten it. */
export const strokesUntil = (time: number) => Math.floor((time * PADDLE.swims) / (PI * 2) + 0.25);
export const beatsUntil = (time: number) => Math.floor(((time - PADDLE.behind) * PADDLE.struggles) / PI + 0.5);

/** Paws resting on the ring around its belly, or paddling beside it. Changes the pose. */
export function armsOverRing(pose: Joints, paddling: number | null, speed: number) {
  pose.leftArm = max(pose.leftArm, 1.05);
  pose.rightArm = max(pose.rightArm, 1.05);
  if (paddling === null) return;
  const stroke = Math.min(1, speed / 2);
  pose.leftArm = pose.rightArm = 1.15;
  pose.leftArmSwing = -0.25 + sin(paddling * PADDLE.swims) * 0.55 * stroke;
  pose.rightArmSwing = -0.25 - sin(paddling * PADDLE.swims) * 0.55 * stroke;
}

/** Carried by a floatie: bobbing along, legs kicking behind it. Changes the pose. */
export function swim(pose: Joints, time: number, speed: number) {
  const stroke = Math.min(1, speed / 2);
  const kick = sin(time * (2.4 + stroke * 9)) * (0.22 + stroke * 0.3);
  pose.leftLeg = 0.15 + stroke * 0.55 + kick;
  pose.rightLeg = 0.15 + stroke * 0.55 - kick;
  pose.surge = 0;
  pose.twist = pose.shift = 0;
  pose.lean = 0.04 + stroke * 0.22;
  pose.nod = -0.04 - stroke * 0.18;
  pose.hop = sin(time * 1.9) * 0.022;
  pose.sway = sin(time * 1.4) * 0.05;
}

/** From 0 to 1 between two moments, slowly at first and in the end. */
export const smooth = (from: number, to: number, time: number) => {
  const t = Math.min(1, max(0, (time - from) / (to - from)));
  return t * t * (3 - 2 * t);
};
/** Up from 0 to 1 and back down again, between two moments. */
export const during = (from: number, to: number, time: number) => sin(PI * smooth(from, to, time));

/** What happens in deep water, in seconds: up from the first dip, struggling, going down, and gone. */
export const SINKING = { up: 0.45, down: 1.9, gone: 3.4 };

/** How hard it splashes around at a moment, up to 1. */
export const splashing = (time: number) =>
  smooth(0.15, SINKING.up, time) * (1 - smooth(SINKING.down - 0.2, SINKING.down + 0.35, time));

/** How far down the cat is at a moment, in metres below where it can just breathe. */
export function sinkDepth(time: number, deepest: number) {
  const dip = during(0, SINKING.up, time) * 0.42 - splashing(time) * 0.27;
  const bob = sin((time - SINKING.up) * 6.5) * 0.07 * smooth(0, SINKING.up, time);
  // A little lower every time, and then slowly at first
  const tired = smooth(SINKING.up, SINKING.down, time) * 0.1;
  // On its back it's as low as it was standing, so it has to come up for its paws to be seen
  const back = smooth(SINKING.down - 0.1, SINKING.down + 0.45, time) * 0.5;
  const gone = smooth(SINKING.down + 0.45, SINKING.gone + 0.15, time);
  return dip + (bob + tired - back) * (1 - gone) + deepest * gone;
}

/**
 * In deep water: paws beating the surface and feet kicking, until it tips over backwards and the last to be seen are
 * its paws, reaching up.
 * Changes the pose.
 */
export function struggle(pose: Joints, time: number) {
  const strength = splashing(time);
  const last = smooth(SINKING.down, SINKING.down + 0.55, time);
  const beat = sin(time * PADDLE.struggles);
  // Beating the water beside its head, and then straight up as it lies back
  const wave = sin(time * 9) * 0.2 * last;
  pose.leftArm = 2.05 + beat * 0.5 * strength - last * 1.75 + wave;
  pose.rightArm = 2.05 - beat * 0.5 * strength - last * 1.75 - wave;
  pose.leftArmSwing = -0.5 - last * 1;
  pose.rightArmSwing = -0.5 - last * 1.15;
  pose.leftLeg = sin(time * 10) * 0.75 * strength + last * 0.35;
  pose.rightLeg = -sin(time * 10) * 0.75 * strength - last * 0.2;
  pose.lean = -0.1 + sin(time * 4.1) * 0.07 * strength - last * 1.1;
  pose.twist = sin(time * 5) * 0.28 * strength;
  pose.sway = sin(time * 6.5) * 0.16 * strength;
  pose.chestSway = beat * 0.08 * strength;
  pose.lookTurn = sin(time * 3.4) * 0.45 * strength;
  pose.lookNod = -0.12;
  pose.nod = -0.18;
  pose.stretch = strength * 0.5 + last * 0.9;
  pose.tailLift = 0.15;
  pose.tailWag = sin(time * 9) * 0.5 * strength;
}

/**
 * What the limbs do on the way onto each side. Cats roll over their left shoulder: the lower arm gets out of
 * the way, and the upper arm and leg swing over and pull the body along. `swing` is that swing, `tuck` is
 * everything pulled in halfway.
 */
const ROLLS: Record<Lying, { swing: Partial<Joints>; tuck: Partial<Joints> }> = {
  // Pushing off the ground with the right paws
  lieLeft: {
    swing: { rightArm: 0.35, rightArmSwing: -1.35, rightLeg: -0.75, leftArm: 0.3, leftArmSwing: -1.9 },
    tuck: { rightArm: 0.7, rightArmSwing: -0.9, leftLeg: -0.7, rightLeg: -1.05 },
  },
  // Falling open, once the tail is out from under it
  lieBack: {
    swing: { rightArm: 1.5, rightArmSwing: -0.5, rightLeg: -0.2, leftLeg: -0.8, tailLift: -1.45 },
    tuck: { leftArm: 0.5, leftArmSwing: -1.2, leftLeg: -1.25, rightLeg: -1.05, legSpread: 0.45, tailLift: -1.45 },
  },
  // Reaching across the chest
  lieRight: {
    swing: { leftArm: -0.55, leftArmSwing: -1.5, leftLeg: -1.35, rightArm: 0.3, rightArmSwing: -1.9 },
    tuck: { leftArm: -0.3, leftArmSwing: -1.7, leftLeg: -1.2, rightLeg: -0.7 },
  },
  // The same as onto its left side
  sleep: {
    swing: { rightArm: 0.35, rightArmSwing: -1.35, rightLeg: -0.75, leftArm: 0.3, leftArmSwing: -1.9 },
    tuck: { rightArm: 0.7, rightArmSwing: -0.9, leftLeg: -0.7, rightLeg: -1.05 },
  },
  // Putting the paws down on the other side
  lie: {
    swing: { leftArm: 0.5, leftArmSwing: -1.5, leftLeg: -1.1, rightArm: 0.5, rightArmSwing: -1.6 },
    tuck: { leftArm: 0.9, leftArmSwing: -1.5, leftLeg: -0.5, rightLeg: -0.4 },
  },
};

/** Rolling over from one pose into the next, lying on `onto`, at `time` from 0 to 1. */
function rollOver(from: Joints, to: Joints, onto: Lying, time: number): Joints {
  const pose = { ...from };
  const settle = smooth(0.3, 0.95, time);
  for (const key of Object.keys(pose) as (keyof Joints)[]) pose[key] += (to[key] - from[key]) * settle;

  const { swing, tuck } = ROLLS[onto];
  for (const [joints, strength] of [
    [swing, during(0, 0.62, time)],
    [tuck, during(0.3, 0.9, time)],
  ] as const) {
    for (const key of Object.keys(joints) as (keyof Joints)[]) pose[key] += ((joints[key] ?? 0) - pose[key]) * strength;
  }

  // Always the same way around. First a little back to get going, and at the end a little too far.
  const around = (((from.roll - to.roll) % (PI * 2)) + PI * 2) % (PI * 2);
  // Not all the way around when it's on that side already
  const way = around > PI * 1.9 ? 0 : around;
  pose.roll = from.roll - way * smooth(0.12, 0.8, time) + during(0, 0.3, time) * 0.13 - during(0.68, 1, time) * 0.12;
  // The head goes first, and the tail keeps the balance, on the side where there's no ground
  pose.lookTurn -= during(0, 0.6, time) * 0.5;
  pose.tailRoll += during(0.1, 0.55, time) * (onto === 'lie' ? -0.7 : 0.7);
  pose.squash += during(0.72, 1, time) * -0.05;
  return pose;
}

type Posture = 'up' | 'sit' | 'down';
const postureOf = (action: Action): Posture =>
  action === 'sit' ? 'sit' : LYING.some((way) => way === action) || action === 'sleep' ? 'down' : 'up';

/** Paws on the ground ahead and knees under the belly, halfway between standing or sitting and lying. */
const ON_ALL_FOURS: Partial<Joints> = {
  leftArm: 0.35,
  rightArm: 0.35,
  leftArmSwing: -1.45,
  rightArmSwing: -1.45,
  leftLeg: -0.95,
  rightLeg: -0.95,
};

/** Getting from one posture into another: how long it takes, in seconds, and what the limbs do on the way. */
const WAYS: Partial<Record<`${Posture} ${Posture}`, { seconds: number; halfway: Partial<Joints> }>> = {
  // Feeling for the ground behind it
  'up sit': { seconds: 0.6, halfway: { lean: 0.3, leftArmSwing: 0.7, rightArmSwing: 0.7, nod: -0.15 } },
  // Leaning ahead to get its weight over its feet
  'sit up': { seconds: 0.6, halfway: { lean: 0.55, leftArmSwing: -1, rightArmSwing: -1, nod: -0.35 } },
  'up down': { seconds: 0.95, halfway: ON_ALL_FOURS },
  'down up': { seconds: 0.95, halfway: ON_ALL_FOURS },
  'sit down': { seconds: 0.9, halfway: ON_ALL_FOURS },
  'down sit': { seconds: 0.95, halfway: ON_ALL_FOURS },
};
const ROLL_SECONDS = 0.95;
const IN_THE_AIR = new Set<Action>(['hover', 'fly', 'soar', 'fall']);

/** A pose turning into another one. */
export class Change {
  private time = 0;
  private seconds: number;
  private halfway: Partial<Joints> = {};
  /** The side it's rolling over onto, if that's what it does. */
  readonly onto: Lying | null = null;

  constructor(
    private from: Joints,
    before: Action,
    private after: Action,
  ) {
    const [was, is] = [postureOf(before), postureOf(after)];
    const way = WAYS[`${was} ${is}`];
    if (was === 'down' && isLying(after as Emote) && before !== after) {
      this.onto = after as Lying;
      this.seconds = ROLL_SECONDS;
    } else if (after === 'jump') this.seconds = before === 'jump' ? 0.4 : 0.12;
    // Air is soft
    else if (IN_THE_AIR.has(after)) this.seconds = 0.5;
    // Whoever walks off doesn't take their time
    else if (after === 'walk' || after === 'run') this.seconds = was === 'up' ? 0.2 : 0.4;
    else if (way) ({ seconds: this.seconds, halfway: this.halfway } = way);
    else this.seconds = before === after ? 0.55 : 0.32;
  }

  /** How far it is, from 0 to 1. */
  get progress() {
    return Math.min(1, this.time / this.seconds);
  }

  /** The pose `seconds` later, on the way to `to`. */
  update(to: Joints, seconds: number): Joints {
    this.time += seconds;
    const time = this.progress;
    if (this.onto) return rollOver(this.from, to, this.onto, time);

    const { from } = this;
    const pose = { ...from };
    const gone = smooth(0, 1, time);
    for (const key of Object.keys(pose) as (keyof Joints)[]) pose[key] += (to[key] - from[key]) * gone;
    const strength = during(0, 1, time) * 0.9;
    for (const key of Object.keys(this.halfway) as (keyof Joints)[]) {
      pose[key] += ((this.halfway[key] ?? 0) - pose[key]) * strength;
    }
    // From its back or side it turns onto its belly first
    pose.roll = from.roll + turn(from.roll, to.roll) * smooth(0, 0.65, time);
    if (postureOf(this.after) !== 'down' && from.rest > 0.5)
      pose.lean += (from.lean - to.lean) * (gone - smooth(0.2, 1, time));
    // On the ground all the way, wherever its weight is
    pose.rest =
      to.rest > from.rest
        ? smooth(0, 0.2, time) * to.rest + from.rest * (1 - smooth(0, 0.2, time))
        : from.rest + (to.rest - from.rest) * smooth(0.8, 1, time);
    return pose;
  }
}

/** The same pose in a mirror. */
export function mirrored(pose: Joints): Joints {
  return {
    ...pose,
    sway: -pose.sway,
    roll: -pose.roll,
    twist: -pose.twist,
    shift: -pose.shift,
    chestSway: -pose.chestSway,
    chestTwist: -pose.chestTwist,
    tilt: -pose.tilt,
    headShift: -pose.headShift,
    headTurn: -pose.headTurn,
    tailWag: -pose.tailWag,
    tailRoll: -pose.tailRoll,
    tailSwing: -pose.tailSwing,
    tailTip: -pose.tailTip,
    leftArm: pose.rightArm,
    rightArm: pose.leftArm,
    leftArmSwing: pose.rightArmSwing,
    rightArmSwing: pose.leftArmSwing,
    leftReach: pose.rightReach,
    rightReach: pose.leftReach,
    reachSide: -pose.reachSide,
    leftLeg: pose.rightLeg,
    rightLeg: pose.leftLeg,
  };
}

/** How long to stay with one way of doing something, in seconds. The others last as long as they're done. */
const LENGTHS: Partial<Record<Action, readonly [min: number, max: number]>> = {
  idle: [4, 9],
  walk: [4, 9],
  run: [4, 8],
  hover: [6, 11],
  fly: [5, 9],
  soar: [6, 11],
  dance: [2.8, 4.8],
  sit: [5, 10],
  openArms: [5, 9],
  lie: [6, 12],
  lieLeft: [6, 12],
  lieBack: [6, 12],
  lieRight: [6, 12],
  sleep: [14, 26],
};

/** What isn't up to chance: which side a cat lies on is the same for everyone who sees it, and hugs have to fit. */
const SIDES: Partial<Record<Action, 1 | -1>> = { lieLeft: 1, lieRight: -1, sleep: 1, hug: 1 };

/** One way after another. */
const ONE_EACH = 1;

/** Picks a way to do things: any of them, but never the same one twice in a row, and the same one on every screen. */
export class Takes {
  style = 0;
  /** 1 as described, -1 mirrored. */
  side = 1;
  private rounds = new Map<Action, Rounds>();

  /**
   * `seed` is who does it. What goes on for longer changes with the `time`, in seconds, and what doesn't is the same until
   * the `count` of how many times they did it changes.
   */
  update(action: Action, seed: number, time: number, count: number) {
    const lasts = LENGTHS[action];
    let rounds = this.rounds.get(action);
    if (!rounds) {
      const lengths = POSES[action].map(() => (lasts ? 0 : ONE_EACH));
      this.rounds.set(action, (rounds = new Rounds(lengths, lasts)));
    }
    const { which, chance } = rounds.at(seed, lasts ? time : count * ONE_EACH);
    this.style = which;
    this.side = SIDES[action] ?? (chance < 0.5 ? 1 : -1);
    return this;
  }
}

/** How long a tail stays with one thing, in seconds. */
const TAIL_LENGTHS = [4, 9] as const;

/** Picks what a tail does, on its own time, so that it doesn't always go with the same pose. */
export class TailTakes {
  private rounds = new Map<TailMood, Rounds>();

  /** Changes the pose. `beat` is what the tail moves to, which are its owner's steps while they walk. */
  update(mood: TailMood, pose: Joints, seed: number, time: number, beat = time, effort = 0) {
    let rounds = this.rounds.get(mood);
    if (!rounds) {
      const lengths = TAILS[mood].map(() => 0);
      this.rounds.set(mood, (rounds = new Rounds(lengths, TAIL_LENGTHS)));
    }
    const { which, chance } = rounds.at(seed, time);
    TAILS[mood][which]?.(pose, beat, effort);
    const side = chance < 0.5 ? 1 : -1;
    pose.tailSwing *= side;
    pose.tailTip *= side;
  }
}

/** Which moves a dance is made of, and when: the same for everyone who dances it, on every screen. */
export class Choreography {
  private takes = new Takes();
  /** The only move there is, for some. */
  private only: number | null;

  constructor(readonly dance: Dance) {
    this.only = dance.seed < DANCE_MOVES.length ? dance.seed : null;
  }

  /** The move that many seconds into the dance. */
  at(seconds: number): Pick<Takes, 'style' | 'side'> {
    const { style, side } = this.takes.update('dance', this.dance.seed, seconds, 0);
    return { style: this.only ?? style, side };
  }
}
