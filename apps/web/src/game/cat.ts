import * as THREE from 'three';

import { EMOTE_SECONDS, RUN_SPEED, type Emote, type Look } from '@campfire/shared';

import { CatPaint } from './cat-paint';
import { BELL, catShapes, JOINTS, SOLES, TAIL } from './cat-shapes';
import { Expressions, type Beat } from './expressions';
import { outline, OUTLINE_WIDTH, outlined } from './toon';

/** Everything that moves, as one set of numbers, so any pose can blend into any other. */
const REST = {
  hop: 0,
  lean: 0,
  sway: 0,
  twist: 0,
  squash: 0,
  nod: 0,
  tilt: 0,
  leftArm: 0.45,
  rightArm: 0.45,
  leftArmSwing: 0,
  rightArmSwing: 0,
  leftLeg: 0,
  rightLeg: 0,
  legSpread: 0,
  tailLift: 0,
  tailWag: 0,
  lookTurn: 0,
  lookTilt: 0,
  lookNod: 0,
};
type Joints = typeof REST;

export interface CatState {
  speed: number;
  grounded: boolean;
}

/** Puts the soles just off the ground, with room for the drawn line under them. */
const STAND = OUTLINE_WIDTH + 0.001 - SOLES;
/** How long a blink lasts, in seconds, and the eyes that do it. */
const BLINK = 0.12;
const BLINKING = new Set(['open', 'wide', 'left', 'right']);
/** How far the top of the head is above the neck. */
const HEAD_TOP = 0.29;

/** Joints in the order the skin counts them. */
const BONES = ['hips', 'head', 'leftArm', 'rightArm', 'leftLeg', 'rightLeg'] as const;

export class Cat {
  readonly root = new THREE.Group();
  private bones = Object.fromEntries(BONES.map((name) => [name, new THREE.Bone()])) as Record<
    (typeof BONES)[number],
    THREE.Bone
  >;
  private tail = TAIL.slice(1).map(() => new THREE.Bone());
  private skeleton: THREE.Skeleton;
  private paint = new CatPaint();
  private neckwear = new THREE.Group();
  private bell = new THREE.Group();
  /** How far the bell hangs to the side and to the front, and how fast that changes. */
  private swing = { x: 0, z: 0, speedX: 0, speedZ: 0 };

  private joints: Joints = { ...REST };
  private time = Math.random() * 10;
  private stride = 0;
  private nextBlink = 2;
  private expressions = new Expressions();
  private beat: Beat = this.expressions.update('idle', 0);
  private talking = 0;
  private emote: Emote | null = null;
  private emoteTime = 0;
  /** Seconds since the look last changed, for a little bounce. */
  private bounce = 10;

  constructor(look: Look) {
    const { bones, tail } = this;
    const between = (from: readonly number[], to: readonly number[]) =>
      new THREE.Vector3(...to).sub(new THREE.Vector3(...from));
    bones.hips.position.set(...JOINTS.hips);
    for (const name of BONES) {
      if (name === 'hips') continue;
      bones[name].position.copy(between(JOINTS.hips, JOINTS[name]));
      bones.hips.add(bones[name]);
    }
    tail.forEach((bone, i) => {
      bone.position.copy(between(TAIL[i - 1] ?? JOINTS.hips, TAIL[i] ?? JOINTS.hips));
      (tail[i - 1] ?? bones.hips).add(bone);
    });
    this.root.add(bones.hips);
    this.root.updateMatrixWorld(true);
    this.skeleton = new THREE.Skeleton([...BONES.map((name) => bones[name]), ...tail]);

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
    this.neckwear.position.set(0, -JOINTS.hips[1], 0);
    bones.hips.add(this.neckwear);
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

  /** The middle of the top of its head, between the ears. */
  headTop() {
    return this.bones.head.localToWorld(new THREE.Vector3(0, HEAD_TOP, 0));
  }

  play(emote: Emote) {
    this.emote = emote;
    this.emoteTime = 0;
    this.expressions.start(emote);
  }

  /** Ends an emote that would otherwise go on, as sitting does. */
  stopLooping() {
    if (this.emote && EMOTE_SECONDS[this.emote] === null) this.emote = null;
  }

  update(state: CatState, seconds: number) {
    this.time += seconds;
    this.emoteTime += seconds;
    this.bounce += seconds;
    const length = this.emote && EMOTE_SECONDS[this.emote];
    if (length && this.emoteTime > length) this.emote = null;

    this.beat = this.expressions.update(this.emote ?? (state.speed > 0.1 ? 'walk' : 'idle'), seconds);
    const target = this.pose(state, seconds);
    const blend = 1 - Math.exp(-14 * seconds);
    // Looking around is calmer than everything else
    const slowBlend = 1 - Math.exp(-6 * seconds);
    for (const key of Object.keys(target) as (keyof Joints)[]) {
      this.joints[key] += (target[key] - this.joints[key]) * (key.startsWith('look') ? slowBlend : blend);
    }
    this.apply();
    this.swingBell(state, seconds);
    this.updateFace(state, seconds);
  }

  private pose({ speed, grounded }: CatState, seconds: number): Joints {
    const { sin, abs, PI } = Math;
    const { turn = 0, tilt = 0, nod = 0 } = this.beat;
    const pose = { ...REST, lookTurn: turn, lookTilt: tilt, lookNod: nod };
    pose.squash = sin(this.time * 2.2) * 0.012;
    pose.tailWag = sin(this.time * 1.7) * 0.16;

    if (!grounded) {
      Object.assign(pose, { leftArm: 1.7, rightArm: 1.7, leftLeg: -0.5, rightLeg: 0.5, squash: 0.06, tailLift: 0.18 });
    } else if (speed > 0.1) {
      const effort = Math.min(1, speed / RUN_SPEED);
      this.stride += seconds * (5 + speed * 1.7);
      const swing = sin(this.stride) * (0.45 + effort * 0.55);
      pose.leftLeg = swing;
      pose.rightLeg = -swing;
      pose.leftArmSwing = -swing * 0.9;
      pose.rightArmSwing = swing * 0.9;
      pose.leftArm = pose.rightArm = 0.45 + effort * 0.25;
      pose.hop = abs(sin(this.stride)) * (0.025 + effort * 0.04);
      pose.lean = effort * 0.2;
      pose.nod = effort * -0.12;
      pose.sway = sin(this.stride) * 0.05;
      pose.tailWag = sin(this.stride) * 0.25;
      pose.tailLift = effort * 0.14;
    }

    const beat = this.emoteTime * PI * 2;
    switch (this.emote) {
      case 'wave':
        // Out to the side and forward, as straight up the head would hide it
        pose.rightArm = 2.05 + sin(beat * 2.2) * 0.32;
        pose.rightArmSwing = 0.6;
        pose.tilt = 0.14;
        break;
      case 'cheer':
        pose.leftArm = pose.rightArm = 2.1 + sin(beat * 2) * 0.2;
        pose.leftArmSwing = pose.rightArmSwing = 0.5;
        pose.hop = abs(sin(beat * 1.1)) * 0.22;
        pose.nod = -0.12;
        break;
      case 'laugh':
        pose.nod = -0.32 + sin(beat * 4) * 0.05;
        pose.hop = abs(sin(beat * 2)) * 0.025;
        pose.leftArm = pose.rightArm = 0.2;
        pose.leftArmSwing = pose.rightArmSwing = -0.9;
        pose.lean = -0.1;
        break;
      case 'dance': {
        const side = sin(beat * 1.05);
        pose.sway = side * 0.16;
        pose.twist = side * 0.35;
        pose.tilt = side * -0.2;
        pose.hop = abs(sin(beat * 1.05)) * 0.07;
        pose.leftArm = 1.35 + side * 0.7;
        pose.rightArm = 1.35 - side * 0.7;
        pose.leftLeg = side * 0.35;
        pose.rightLeg = side * -0.35;
        pose.tailWag = side * 0.45;
        break;
      }
      case 'sit':
        pose.hop = -0.06;
        pose.leftLeg = pose.rightLeg = -1.45;
        pose.legSpread = 0.3;
        pose.leftArmSwing = pose.rightArmSwing = -0.35;
        pose.lean = -0.06;
        pose.tailLift = 0;
        break;
    }
    return pose;
  }

  private apply() {
    const { joints, bones } = this;
    bones.hips.position.y = JOINTS.hips[1] + STAND + joints.hop;
    bones.hips.rotation.set(joints.lean, joints.twist, joints.sway);
    const squash = joints.squash + Math.sin(this.bounce * 22) * 0.09 * Math.exp(-this.bounce * 7);
    bones.hips.scale.set(1 - squash / 2, 1 + squash, 1 - squash / 2);
    bones.head.rotation.set(joints.nod + joints.lookNod, joints.lookTurn, joints.tilt + joints.lookTilt);
    bones.leftArm.rotation.set(joints.leftArmSwing, 0, joints.leftArm);
    bones.rightArm.rotation.set(joints.rightArmSwing, 0, -joints.rightArm);
    bones.leftLeg.rotation.set(joints.leftLeg, joints.legSpread, 0, 'YXZ');
    bones.rightLeg.rotation.set(joints.rightLeg, -joints.legSpread, 0, 'YXZ');
    this.tail.forEach((bone, i) => {
      bone.rotation.x = joints.tailLift;
      bone.rotation.z = joints.tailWag * (0.3 + i * 0.2);
    });
  }

  /** The bell trails behind the body like a little pendulum. */
  private swingBell({ speed }: CatState, seconds: number) {
    const { swing, joints } = this;
    const pull = 160;
    const drag = 5;
    const targetZ = joints.sway * -2.5 + joints.twist * -0.8 + Math.sin(this.stride) * Math.min(1, speed) * 0.25;
    const targetX = joints.hop * -4 + joints.lean * -0.5;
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
    if (!this.emote && !grounded) [eyes, mouth] = ['wide', 'oh'];
    if (this.nextBlink < 0 && BLINKING.has(eyes)) eyes = 'closed';
    // Mouths open and close about four times a second
    if (this.talking > 0) mouth = Math.sin(this.time * 26) > 0 ? 'talk' : 'smile';
    this.paint.setFace(eyes, mouth);
  }

  dispose() {
    this.root.removeFromParent();
    this.skeleton.dispose();
    this.paint.dispose();
  }
}
