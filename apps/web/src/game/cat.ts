import * as THREE from 'three';

import {
  EMOTE_SECONDS,
  isLasting,
  isLying,
  RUN_SPEED,
  WALK_SPEED,
  type Dance,
  type Emote,
  type Look,
} from '@campfire/shared';

import { CatPaint, type EyesShape, type MouthShape } from './cat-paint';
import {
  Change,
  Choreography,
  flail,
  mirrored,
  perform,
  POSES,
  REST,
  scratch,
  TailTakes,
  Takes,
  type Action,
  type Joints,
} from './cat-poses';
import { BELL, catShapes, JOINTS, onHead, SOLES } from './cat-shapes';
import { ContactShadow } from './contact-shadow';
import { Expressions, type Beat } from './expressions';
import { BURN_SECONDS, TailFire } from './fire';
import { turn } from './remote-motion';
import { Tail } from './tail';
import { outline, OUTLINE_WIDTH, outlined } from './toon';

export interface CatState {
  speed: number;
  grounded: boolean;
  /** Which way is up from the ground, seen from the cat. Missing on top of things, which are level. */
  ground?: THREE.Vector3;
  /** The server's clock in ms, which dances go by. */
  time?: number;
}

/** Room for the drawn line under whatever touches the ground. */
const GAP = OUTLINE_WIDTH + 0.001;
/** Puts the soles just off the ground. */
const STAND = GAP - SOLES;
/** How far a lying cat sinks into the ground, in metres, as something soft and heavy would. */
const SINK = 0.02;
const UP = new THREE.Vector3(0, 1, 0);
const ONE = new THREE.Vector3(1, 1, 1);
const LEVEL = new THREE.Quaternion();
/** Anything faster than this looks like running, in m/s. */
const RUNNING = (WALK_SPEED + RUN_SPEED) / 2;
/** How long a blink lasts, in seconds, and the eyes that do it. */
const BLINK = 0.12;
const BLINKING = new Set(['open', 'wide', 'left', 'right', 'up']);
/** How long a landing presses the cat down, and how long it has to fall for that, in seconds. */
const LANDING = 0.22;
const SHORT_FALL = 0.25;
/** How long a burned tail shows on a face. */
const HURT_SECONDS = 5;
/** How far the bell gives way to the ground when the cat lies on it, in metres. */
const TUCK = 0.01;
/** One for every way to jump. */
const JUMP_FACES: [EyesShape, MouthShape][] = [
  ['wide', 'oh'],
  ['happy', 'grin'],
  ['open', 'grin'],
  ['stars', 'laugh'],
  ['wide', 'grin'],
];

/** Joints in the order the skin counts them. */
const BONES = ['hips', 'head', 'leftArm', 'rightArm', 'leftLeg', 'rightLeg', 'chest'] as const;
const ON_CHEST = ['head', 'leftArm', 'rightArm'] as const;
const ON_HIPS = ['chest', 'leftLeg', 'rightLeg'] as const;

const NECK = new THREE.Vector3(...JOINTS.head).sub(new THREE.Vector3(...JOINTS.chest));
const HEAD_OFFSET = new THREE.Vector3();

/** How low a part of the cat reaches when it's placed by `matrix`. */
function lowestSpot(name: (typeof BONES)[number], { elements }: THREE.Matrix4) {
  const [, x = 0, , , , y = 0, , , , z = 0, , , , height = 0] = elements;
  let lowest = Infinity;
  for (const spot of catShapes.touching[name]) lowest = Math.min(lowest, spot.x * x + spot.y * y + spot.z * z);
  return lowest + height;
}

export class Cat {
  readonly root = new THREE.Group();
  /** Whether a butterfly sits on its head. */
  hasGuest = false;
  private bones = Object.fromEntries(BONES.map((name) => [name, new THREE.Bone()])) as Record<
    (typeof BONES)[number],
    THREE.Bone
  >;
  private tail = new Tail();
  private tailTakes = new TailTakes();
  /** Where it was a moment ago, for the tail to trail behind. */
  private before = { yaw: 0, height: 0 };
  private skeleton: THREE.Skeleton;
  private paint = new CatPaint();
  private neckwear = new THREE.Group();
  private bell = new THREE.Group();
  /** How far the bell hangs to the side and to the front, and how fast that changes. */
  private swing = { x: 0, z: 0, speedX: 0, speedZ: 0 };
  private matrix = new THREE.Matrix4();
  private still = new THREE.Matrix4();
  private stillChest = new THREE.Matrix4();
  private angles = new THREE.Euler();
  private up = new THREE.Vector3();
  private slope = new THREE.Quaternion();
  private planted = new THREE.Quaternion();

  private joints: Joints = { ...REST };
  private time = Math.random() * 10;
  private stride = 0;
  private nextBlink = 2;
  private expressions = new Expressions();
  private beat: Beat = this.expressions.update('idle', 0);
  private takes = new Takes();
  private choreography: Choreography | null = null;
  private tailFire = new TailFire();
  private contactShadow = new ContactShadow();
  /** Seconds since it last burned itself. */
  private hurt = Infinity;
  private talking = 0;
  private emote: Emote | null = null;
  private emoteTime = 0;
  /** What it does now, and in which way. */
  private doing: { action: Action; way: string } = { action: 'idle', way: '' };
  /** How it gets there from what it did before. */
  private change: Change | null = null;
  /** Seconds it has been in the air, and since it landed from a real jump. */
  private airborne = 0;
  /** Its speed of a moment ago, in m/s. */
  private usualSpeed = 0;
  private landed = Infinity;
  /** Seconds since the look last changed, for a little bounce. */
  private bounce = 10;

  constructor(look: Look) {
    const { bones, tail } = this;
    const between = (from: readonly number[], to: readonly number[]) =>
      new THREE.Vector3(...to).sub(new THREE.Vector3(...from));
    bones.hips.position.set(...JOINTS.hips);
    for (const [parent, names] of [
      ['hips', ON_HIPS],
      ['chest', ON_CHEST],
    ] as const) {
      for (const name of names) {
        bones[name].position.copy(between(JOINTS[parent], JOINTS[name]));
        bones[parent].add(bones[name]);
      }
    }
    const [root] = tail.bones;
    if (root) {
      root.position.sub(new THREE.Vector3(...JOINTS.hips));
      bones.hips.add(root);
    }
    this.root.add(bones.hips, this.contactShadow.mesh);
    tail.tip?.add(this.tailFire.root);
    this.root.updateMatrixWorld(true);
    this.skeleton = new THREE.Skeleton([...BONES.map((name) => bones[name]), ...tail.bones]);

    for (const material of [this.paint.body, outline]) {
      const skin = new THREE.SkinnedMesh(catShapes.body, material);
      skin.bind(this.skeleton, new THREE.Matrix4());
      skin.castShadow = skin.receiveShadow = material !== outline;
      // Its bounds would be worked out anew for every pose, for a shape this small
      skin.frustumCulled = false;
      this.root.add(skin);
    }
    bones.head.add(outlined(catShapes.head, this.paint.head, outline));
    bones.leftArm.add(outlined(catShapes.leftArm, this.paint.arm, outline));
    bones.rightArm.add(outlined(catShapes.rightArm, this.paint.arm, outline));
    this.neckwear.position.set(0, -JOINTS.chest[1], 0);
    bones.chest.add(this.neckwear);
    this.bell.position.set(...BELL);
    this.bell.add(outlined(catShapes.bell, this.paint.bell, outline));

    this.setLook(look);
    this.bounce = 10;
    this.updateFace({ grounded: true, speed: 0 }, 0);
    this.apply();
  }

  setLook(look: Look) {
    this.paint.setLook(look);
    this.neckwear.clear();
    if (look.neck !== 'none') {
      this.neckwear.add(outlined(catShapes.neckwear(look.neck), this.paint.cloth, outline));
      if (look.neck === 'collar') this.neckwear.add(this.bell);
    }
    this.updateFace({ grounded: true, speed: 0 }, 0);
    this.bounce = 0;
    this.swing.speedZ += 4;
  }

  get currentEmote() {
    return this.emote;
  }

  /**
   * The highest spot on its head, whichever way it's turned: between the ears while standing, a cheek on its side.
   * Looking around doesn't change which spot that is, so what sits there moves along.
   */
  headTop() {
    const { joints } = this;
    const { chest, head } = this.bones;
    const calm = chest
      .getWorldQuaternion(new THREE.Quaternion())
      .multiply(this.planted.setFromEuler(this.angles.set(joints.nod, 0, joints.tilt)));
    const up = UP.clone().applyQuaternion(calm.invert());
    return head.localToWorld(onHead(up));
  }

  /** The dance it's dancing. */
  get dance() {
    return this.emote === 'dance' ? (this.choreography?.dance ?? null) : null;
  }

  /** The server knows best when a dance began. */
  correct(dance: Dance) {
    if (this.dance?.seed === dance.seed && this.dance.since !== dance.since)
      this.choreography = new Choreography(dance);
  }

  play(emote: Emote, dance: Dance | null = null) {
    this.emote = emote;
    this.choreography = dance && new Choreography(dance);
    this.takes.next();
    this.hurt = Infinity;
    this.emoteTime = 0;
    this.expressions.start(isLying(emote) ? 'lie' : emote);
  }

  /** Someone sat down in the campfire. */
  burn() {
    if (this.hurt > 0.3) this.expressions.start('hurt');
    this.hurt = 0;
    this.tailFire.light();
  }

  /** Ends an emote that would otherwise go on, as sitting does. */
  stopLooping() {
    if (isLasting(this.emote)) this.emote = null;
  }

  update(state: CatState, seconds: number) {
    this.time += seconds;
    this.emoteTime += seconds;
    if (this.dance && state.time !== undefined) this.emoteTime = Math.max(0, (state.time - this.dance.since) / 1000);
    this.bounce += seconds;
    this.hurt += seconds;
    this.landed += seconds;
    this.usualSpeed += (state.speed - this.usualSpeed) * (1 - Math.exp(-6 * seconds));
    if (state.grounded && this.airborne > SHORT_FALL) this.landed = 0;
    this.airborne = state.grounded ? 0 : this.airborne + seconds;
    const length = this.emote && EMOTE_SECONDS[this.emote];
    if (length && this.emoteTime > length) this.emote = null;

    const emote = isLying(this.emote) ? 'lie' : this.emote;
    const still = state.grounded && state.speed <= 0.1;
    const calm = !this.emote || this.emote === 'sit' || isLying(this.emote);
    const usual = this.hasGuest && still && calm ? 'guest' : (emote ?? (state.speed > 0.1 ? 'walk' : 'idle'));
    const mood = this.hurt < HURT_SECONDS ? 'hurt' : usual;
    this.beat = this.expressions.update(mood, seconds);
    const target = this.pose(state, seconds);
    // Changes are smooth by themselves
    const blend = 1 - Math.exp((this.change ? -30 : -14) * seconds);
    // Looking around is calmer than everything else
    const slowBlend = 1 - Math.exp(-6 * seconds);
    for (const key of Object.keys(target) as (keyof Joints)[]) {
      const slow = key.startsWith('look') && !this.change;
      this.joints[key] += (target[key] - this.joints[key]) * (slow ? slowBlend : blend);
    }
    this.apply();
    this.settle(state.ground ?? UP);
    this.contactShadow.show(state.ground ? this.joints.rest : 0, this.joints.lean, this.slope);
    this.swingTail(seconds);
    this.swingBell(state, seconds);
    this.updateFace(state, seconds);
  }

  private pose({ speed, grounded }: CatState, seconds: number): Joints {
    const { turn = 0, tilt = 0, nod = 0 } = this.beat;
    const pose = { ...REST, lookTurn: turn, lookTilt: tilt, lookNod: nod };
    pose.squash = Math.sin(this.time * 2.2) * 0.012;

    const walking = grounded && speed > 0.1;
    const gait = speed > RUNNING ? 'run' : 'walk';
    const action = this.emote ?? (walking ? gait : grounded ? 'idle' : 'jump');
    const { style, side } =
      action === 'dance' && this.choreography
        ? this.choreography.at(this.emoteTime)
        : this.takes.update(action, seconds);
    const { time } = this;
    if (isLying(this.emote)) pose.tailRoll = Math.sin(time * 1.7) * 0.16;
    // Emotes move the tail themselves, and those who dance together do so in sync
    else if (!walking && (!this.emote || this.emote === 'sit'))
      this.tailTakes.update(this.tailMood(), pose, time, 0, seconds);
    if (this.hurt < HURT_SECONDS) pose.tailPuff = 1 - this.hurt / HURT_SECONDS;
    // Whatever it does, that fire has to go out
    if (this.tailFire.burning) pose.tailShake = 0.26;
    else if (this.hurt < HURT_SECONDS) pose.tailShake = 0.08;
    if (walking) {
      this.stride += seconds * (5 + speed * 1.7);
      const effort = Math.min(1, speed / RUN_SPEED);
      this.tailTakes.update(gait, pose, this.stride, effort, seconds);
      POSES[gait][style]?.(pose, this.stride, effort);
    } else {
      // Every stop makes the next walk start with either foot
      this.stride = side > 0 ? 0 : Math.PI;
      if (!grounded) POSES.jump[style]?.(pose, time, 0);
      else if (!this.emote) POSES.idle[style]?.(pose, time, 0);
    }
    if (this.emote) perform(POSES[this.emote][style], pose, this.emoteTime);
    // Into it to get going, and back to stop
    if (!this.emote && grounded) pose.lean += THREE.MathUtils.clamp((speed - this.usualSpeed) * 0.05, -0.24, 0.12);
    if (this.hurt < BURN_SECONDS) flail(pose, time, grounded && !walking);
    const seen = side > 0 || walking ? pose : mirrored(pose);
    if (this.beat.scratch && !isLying(this.emote)) scratch(seen, time);
    const way = `${action} ${style} ${side}`;
    if (way !== this.doing.way) {
      this.change = new Change({ ...this.joints }, this.doing.action, action);
      this.doing = { action, way };
    }
    const next = this.change?.update(seen, seconds);
    if (this.change?.progress === 1) this.change = null;
    // However often it rolled over
    seen.roll += Math.round((this.joints.roll - seen.roll) / (Math.PI * 2)) * Math.PI * 2;
    return next ?? seen;
  }

  private tailMood() {
    if (this.hasGuest) return 'guest';
    return this.emote === 'sit' ? 'sit' : 'idle';
  }

  private apply() {
    const { joints, bones } = this;
    bones.hips.rotation.set(joints.lean, joints.twist + joints.roll, joints.sway);
    const landing = this.landed < LANDING ? Math.sin((this.landed / LANDING) * Math.PI) * -0.16 : 0;
    const squash = joints.squash + landing + Math.sin(this.bounce * 22) * 0.09 * Math.exp(-this.bounce * 7);
    bones.hips.scale.set(1 - squash / 2, 1 + squash, 1 - squash / 2);
    // Squashed from its soles up, which stay where they are
    const ground = STAND + joints.hop + SOLES;
    bones.hips.position.set(joints.shift, ground + (JOINTS.hips[1] - SOLES) * (1 + squash), joints.surge);
    bones.chest.rotation.set(joints.chestLean, joints.chestTwist, joints.chestSway);
    bones.head.position.copy(NECK).add(HEAD_OFFSET.set(joints.headShift, 0, joints.headAhead));
    bones.head.rotation.set(joints.nod + joints.lookNod, joints.lookTurn, joints.tilt + joints.lookTilt);
    bones.leftArm.rotation.set(joints.leftArmSwing, 0, joints.leftArm);
    bones.rightArm.rotation.set(joints.rightArmSwing, 0, -joints.rightArm);
    this.placeLeg(bones.leftLeg, 1, joints.leftLeg);
    this.placeLeg(bones.rightLeg, -1, joints.rightLeg);
    this.bell.position.z = BELL[2] - joints.bellTuck * TUCK;
  }

  /** While it stands, the feet stay where they are and the hips move over them. */
  private placeLeg(leg: THREE.Bone, side: number, swing: number) {
    const { joints, planted } = this;
    const { hips } = this.bones;
    const planting = 1 - joints.rest;
    leg.rotation.set(swing, joints.legSpread * side, 0, 'YXZ');
    leg.position.set(JOINTS.leftLeg[0] * side, JOINTS.leftLeg[1] - JOINTS.hips[1], 0);
    if (planting < 0.01) return;
    const back = this.slope.copy(hips.quaternion).invert();
    // Where the leg would be if the hips were straight up
    const place = this.up.copy(leg.position).multiply(hips.scale);
    place.x -= joints.shift;
    leg.position.lerp(place.applyQuaternion(back).divide(hips.scale), planting);
    leg.quaternion.slerp(planted.copy(back).multiply(leg.quaternion), planting);
  }

  /**
   * Lays the cat down on whatever part of it is lowest, so nothing hangs in the air. Breathing and looking around
   * don't count, or the whole cat would rock along: only the head makes up for where it looks.
   */
  private settle(ground: THREE.Vector3) {
    const { joints, bones, matrix } = this;
    if (joints.rest < 0.01) return;
    const { chest, head, hips } = bones;
    const body = this.still.compose(hips.position, hips.quaternion, ONE);
    chest.updateMatrix();
    const trunk = this.stillChest.multiplyMatrices(body, chest.matrix);
    const calmHead = matrix
      .makeRotationFromEuler(this.angles.set(joints.nod, 0, joints.tilt))
      .setPosition(head.position);
    const headLow = lowestSpot('head', calmHead.premultiply(trunk));
    let lowest = Math.min(headLow + joints.headSink, lowestSpot('hips', body), lowestSpot('chest', trunk));
    for (const name of ['leftArm', 'rightArm', 'leftLeg', 'rightLeg'] as const) {
      bones[name].updateMatrix();
      const parent = name === 'leftArm' || name === 'rightArm' ? trunk : body;
      lowest = Math.min(lowest, lowestSpot(name, matrix.multiplyMatrices(parent, bones[name].matrix)));
    }
    const lift = GAP - SINK * joints.rest - lowest;
    hips.position.y += lift > 0 ? lift : lift * joints.rest;

    head.updateMatrix();
    const raise = headLow - lowestSpot('head', matrix.multiplyMatrices(trunk, head.matrix));
    head.position.addScaledVector(
      this.up.copy(UP).applyQuaternion(this.slope.copy(hips.quaternion).multiply(chest.quaternion).invert()),
      raise * joints.rest,
    );

    // And along the slope
    this.slope.setFromUnitVectors(UP, ground).slerp(LEVEL, 1 - joints.rest);
    bones.hips.position.applyQuaternion(this.slope);
    bones.hips.quaternion.premultiply(this.slope);
  }

  /** The tail trails behind when the cat turns, jumps or falls. */
  private swingTail(seconds: number) {
    const { before, joints, root } = this;
    const yaw = root.rotation.y + joints.twist;
    const height = root.position.y + joints.hop;
    const push = seconds
      ? { turning: turn(before.yaw, yaw) / seconds, rising: (height - before.height) / seconds }
      : { turning: 0, rising: 0 };
    this.before = { yaw, height };
    this.tail.update(joints, push, seconds);
    this.tailFire.update(this.time, seconds);
  }

  /** The bell trails behind the body like a little pendulum. */
  private swingBell({ speed }: CatState, seconds: number) {
    const { swing, joints } = this;
    const pull = 160;
    const drag = 5;
    const targetZ =
      (joints.sway + joints.chestSway) * -2.5 +
      (joints.twist + joints.chestTwist) * -0.8 +
      Math.sin(this.stride) * Math.min(1, speed) * 0.25;
    const targetX = joints.hop * -4 + (joints.lean + joints.chestLean) * -0.5 * (1 - joints.bellTuck);
    swing.speedZ += ((targetZ - swing.z) * pull - swing.speedZ * drag) * seconds;
    swing.speedX += ((targetX - swing.x) * pull - swing.speedX * drag) * seconds;
    swing.z = THREE.MathUtils.clamp(swing.z + swing.speedZ * seconds, -0.8, 0.8);
    // Backwards there is a chest in the way
    swing.x = THREE.MathUtils.clamp(swing.x + swing.speedX * seconds, -0.7, 0.05);
    this.bell.rotation.set(swing.x, 0, swing.z);
  }

  /** Moves the mouth, for as long as it takes to say something. */
  talk(seconds: number) {
    this.talking = seconds;
  }

  private updateFace({ grounded }: CatState, seconds: number) {
    this.talking -= seconds;
    this.nextBlink -= seconds;
    if (this.nextBlink < -BLINK) this.nextBlink = 1.5 + Math.random() * 4;

    let { eyes, mouth } = this.beat;
    if (!this.emote && !grounded && this.hurt > HURT_SECONDS)
      [eyes, mouth] = JUMP_FACES[this.takes.style] ?? ['wide', 'oh'];
    // It takes some effort, and then it's fun
    if (this.change?.onto) [eyes, mouth] = this.change.progress < 0.6 ? ['squeezed', 'smile'] : ['happy', 'grin'];
    if (this.nextBlink < 0 && BLINKING.has(eyes)) eyes = 'closed';
    // Mouths open and close about four times a second
    if (this.talking > 0) mouth = Math.sin(this.time * 26) > 0 ? 'talk' : 'smile';
    this.paint.setFace(eyes, mouth);
  }

  dispose() {
    this.root.removeFromParent();
    this.tailFire.dispose();
    this.contactShadow.dispose();
    this.skeleton.dispose();
    this.paint.dispose();
  }
}
