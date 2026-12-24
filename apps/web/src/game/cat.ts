import * as THREE from 'three';

import { EMOTE_SECONDS, RUN_SPEED, type Emote, type Look } from '@campfire/shared';

import { CatPaint, type Face } from './cat-paint';
import { ARM_REST, catShapes, JOINTS, TAIL } from './cat-shapes';
import { outline, outlined, softOutline } from './toon';

/** Everything that moves, as one set of numbers, so any pose can blend into any other. */
const REST = {
  hop: 0,
  lean: 0,
  sway: 0,
  twist: 0,
  squash: 0,
  nod: 0,
  tilt: 0,
  leftArm: 0.5,
  rightArm: 0.5,
  leftArmSwing: 0,
  rightArmSwing: 0,
  leftLeg: 0,
  rightLeg: 0,
  legSpread: 0,
  tailLift: 0,
  tailWag: 0,
};
type Joints = typeof REST;

export interface CatState {
  speed: number;
  grounded: boolean;
}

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

  private joints: Joints = { ...REST };
  private time = Math.random() * 10;
  private stride = 0;
  private nextBlink = 2;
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

    for (const material of [this.paint.body, softOutline]) {
      const skin = new THREE.SkinnedMesh(catShapes.body, material);
      skin.bind(this.skeleton, new THREE.Matrix4());
      skin.castShadow = skin.receiveShadow = material !== softOutline;
      // Its bounds would be worked out anew for every pose, for a shape this small
      skin.frustumCulled = false;
      this.root.add(skin);
    }
    bones.head.add(outlined(catShapes.head, this.paint.head, softOutline));
    this.neckwear.position.set(0, -JOINTS.hips[1], 0);
    bones.hips.add(this.neckwear);

    this.setLook(look);
    this.bounce = 10;
    this.updateFace(0);
    this.apply();
  }

  setLook(look: Look) {
    this.paint.setLook(look);
    this.neckwear.clear();
    if (look.neck !== 'none') {
      this.neckwear.add(outlined(catShapes.neckwear(look.neck), this.paint.cloth, outline));
      if (look.neck === 'collar') this.neckwear.add(outlined(catShapes.bell, this.paint.bell, outline));
    }
    this.updateFace(0);
    this.bounce = 0;
  }

  get currentEmote() {
    return this.emote;
  }

  play(emote: Emote) {
    this.emote = emote;
    this.emoteTime = 0;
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

    const target = this.pose(state, seconds);
    const blend = 1 - Math.exp(-14 * seconds);
    for (const key of Object.keys(target) as (keyof Joints)[]) {
      this.joints[key] += (target[key] - this.joints[key]) * blend;
    }
    this.apply();
    this.updateFace(seconds);
  }

  private pose({ speed, grounded }: CatState, seconds: number): Joints {
    const { sin, abs, PI } = Math;
    const pose = { ...REST };
    pose.squash = sin(this.time * 2.2) * 0.012;
    pose.tailWag = sin(this.time * 1.7) * 0.16;

    if (!grounded) {
      Object.assign(pose, { leftArm: 1.5, rightArm: 1.5, leftLeg: -0.5, rightLeg: 0.5, squash: 0.06, tailLift: 0.18 });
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
        pose.leftArm = 1.5 + side * 0.9;
        pose.rightArm = 1.5 - side * 0.9;
        pose.leftLeg = side * 0.35;
        pose.rightLeg = side * -0.35;
        pose.tailWag = side * 0.45;
        break;
      }
      case 'sit':
        pose.hop = -0.13;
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
    bones.hips.position.y = JOINTS.hips[1] + joints.hop;
    bones.hips.rotation.set(joints.lean, joints.twist, joints.sway);
    const squash = joints.squash + Math.sin(this.bounce * 22) * 0.09 * Math.exp(-this.bounce * 7);
    bones.hips.scale.set(1 - squash / 2, 1 + squash, 1 - squash / 2);
    bones.head.rotation.set(joints.nod, 0, joints.tilt);
    // Swings go around the shoulder, on top of how far the arm is held out
    bones.leftArm.rotation.set(joints.leftArmSwing, 0, joints.leftArm - ARM_REST);
    bones.rightArm.rotation.set(joints.rightArmSwing, 0, ARM_REST - joints.rightArm);
    bones.leftLeg.rotation.set(joints.leftLeg, joints.legSpread, 0, 'YXZ');
    bones.rightLeg.rotation.set(joints.rightLeg, -joints.legSpread, 0, 'YXZ');
    this.tail.forEach((bone, i) => {
      bone.rotation.x = joints.tailLift;
      bone.rotation.z = joints.tailWag * (0.3 + i * 0.2);
    });
  }

  private updateFace(seconds: number) {
    this.nextBlink -= seconds;
    if (this.nextBlink < -0.12) this.nextBlink = 2 + Math.random() * 4;
    let face: Face = this.nextBlink < 0 ? 'closed' : 'open';
    if (this.emote === 'wave' || this.emote === 'dance') face = 'happy';
    if (this.emote === 'laugh' || this.emote === 'cheer') face = 'joy';
    this.paint.setFace(face);
  }

  dispose() {
    this.root.removeFromParent();
    this.skeleton.dispose();
    this.paint.dispose();
  }
}
