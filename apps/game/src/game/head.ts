import * as THREE from 'three';

import type { Species } from '@campfire/shared';

import { castShadows } from './casters';
import type { EyesShape } from './cat-paint';
import { catShapes, earsOf } from './cat-shapes';
import type { MouthShape } from './mouths';
import { chanceOf, Rounds } from './rounds';
import { jointOutline } from './toon';
import type { EarRoom } from './wardrobe';

/** How the ears are held: 1 for hanging all the way down, and how far they lean back, in radians. */
interface EarPose {
  out: number;
  back: number;
}

/** What ears do along with each pair of eyes. Below 0 they go up, and ahead. */
const WITH_EYES: Record<EyesShape, EarPose> = {
  open: { out: 0, back: 0 },
  wide: { out: -0.14, back: -0.14 },
  stars: { out: -0.14, back: -0.1 },
  up: { out: -0.06, back: -0.16 },
  left: { out: 0, back: -0.08 },
  right: { out: 0, back: -0.08 },
  wink: { out: 0.06, back: 0 },
  winkLeft: { out: 0.06, back: 0 },
  happy: { out: 0.16, back: 0.1 },
  cozy: { out: 0.28, back: 0.14 },
  closed: { out: 0.34, back: 0.1 },
  sleepy: { out: 0.34, back: 0.1 },
  squeezed: { out: 0.4, back: 0.24 },
  teary: { out: 0.85, back: 0.1 },
  scared: { out: 0.7, back: 0.3 },
};
/** What some mouths add to that. */
const WITH_MOUTH: Partial<Record<MouthShape, EarPose>> = {
  pout: { out: 0.34, back: 0.04 },
  ouch: { out: 0.22, back: 0.1 },
  wail: { out: 0.16, back: 0.1 },
  yawn: { out: 0.1, back: 0.26 },
  oh: { out: -0.04, back: -0.06 },
};

/** How firmly each part of an ear follows the one before, and how soon it stops swinging. The tip is the loosest. */
const FIRMNESS = { root: 210, tip: 115 };
const DAMPING = 0.4;
/** Longer steps would make the springs overshoot more and more. */
const LONGEST_STEP = 1 / 60;
/** How far they trail behind: for each m/s up, and each radian a second the head tilts, nods or turns. */
const TRAIL = { rising: 0.07, tilting: 0.05, nodding: 0.045, turning: 0.02 };
const MOST = { rising: 6, tilting: 6, nodding: 6, turning: 8 };
/** The least and the most that an ear hangs down, and how far it swings to each side of that. */
const DROOP = { min: -0.16, max: 1 };
const SWING = { in: -0.25, out: 0.9 };
/** How much is left of all that under a hat, and how high up on the head that ends. */
const UNDER_HAT = { share: 0.35, top: 0.48 };
/** One ear twitches every few seconds, for this long, and this far. */
const TWITCH = { every: [2.5, 8], guest: [0.5, 1.6], seconds: 0.2, far: 0.42 } as const;
/** Long ears flop over now and then, one or both, for a while in seconds. */
const FLOP = { every: [4, 11], chance: 0.6, least: 0.7 } as const;
/** So many of them until their order starts over. */
const many = (seconds: number) => Array.from({ length: 8 }, () => seconds);

/** What moves the ears apart from a mood, all by the second. */
export interface EarPush {
  rising: number;
  tilting: number;
  nodding: number;
  turning: number;
}

export interface EarState extends EarPush {
  eyes: EyesShape;
  mouth: MouthShape;
  /** From 0 to 1: how much they hang down, being wet, how much wind there is, and how hard it shakes itself. */
  soaked: number;
  /** The same for how much they're laid back to get under something. */
  ducked: number;
  wind: number;
  shaking: number;
  /** Whether something sits between them. */
  tickled: boolean;
  /** 1 for lying down, where nothing swings about. */
  rest: number;
  /** Whose ears they are, and the time that what they do by themselves goes by, in seconds. */
  seed: number;
  time: number;
}

const UP = new THREE.Vector3(0, 1, 0);
const FORWARD = new THREE.Vector3(0, 0, 1);

const within = (value: number, most: number) => THREE.MathUtils.clamp(value, -most, most);

/** Around it, however the ears hang. Without it that would be worked out anew for every pose. */
const BOUNDS = new THREE.Sphere(new THREE.Vector3(0, 0.1, 0), 0.8);

/** A head, with ears that move by themselves. */
export class Head {
  readonly root = new THREE.Group();
  private still = new THREE.Bone();
  private ears: {
    side: number;
    /** From 0 to 1, how far it flops over. */
    flop: number;
    parts: { bone: THREE.Bone; out: number; back: number; speedOut: number; speedBack: number }[];
  }[] = [];
  private skeleton: THREE.Skeleton | null = null;
  private joints = earsOf('cat');
  private twitches = {
    every: new Rounds(many(TWITCH.seconds), TWITCH.every),
    guest: new Rounds(many(TWITCH.seconds), TWITCH.guest),
  };
  private flops = new Rounds(many(0), FLOP.every);
  /** Which of those there was last. */
  private flopped = NaN;
  private hinge = new THREE.Vector3();
  private fold = new THREE.Quaternion();
  private turn = new THREE.Quaternion();
  underHat = false;

  constructor(private material: THREE.Material) {
    this.root.add(this.still);
  }

  become(species: Species, bare: boolean) {
    this.joints = earsOf(species);
    this.skeleton?.dispose();
    this.root.clear();
    this.root.add(this.still);
    // As seen from the head, wherever that is right now
    const inverses = [new THREE.Matrix4()];
    this.ears = [1, -1].map((side) => {
      let before: THREE.Object3D = this.root;
      const from = new THREE.Vector3();
      const parts = this.joints.map(({ at }) => {
        const bone = new THREE.Bone();
        const spot = new THREE.Vector3(at[0] * side, at[1], at[2]);
        inverses.push(new THREE.Matrix4().makeTranslation(-spot.x, -spot.y, -spot.z));
        bone.position.subVectors(spot, from);
        before.add(bone);
        before = bone;
        from.copy(spot);
        return { bone, out: 0, back: 0, speedOut: 0, speedBack: 0 };
      });
      return { side, flop: 0, parts };
    });
    const bones = [this.still, ...this.ears.flatMap(({ parts }) => parts.map(({ bone }) => bone))];
    const skeleton = new THREE.Skeleton(bones, inverses);
    this.skeleton = skeleton;
    for (const material of [this.material, jointOutline]) {
      const skin = new THREE.SkinnedMesh(catShapes.head(species, bare), material);
      skin.bind(skeleton, new THREE.Matrix4());
      skin.receiveShadow = material !== jointOutline;
      if (skin.receiveShadow) castShadows(skin);
      skin.boundingSphere = BOUNDS;
      this.root.add(skin);
    }
  }

  /** Makes the ears fit under a hat. */
  fit({ size, down }: EarRoom) {
    const [root] = this.joints;
    if (!root) return;
    for (const { side, parts } of this.ears) {
      const bone = parts[0]?.bone;
      bone?.position.set(root.at[0] * side, root.at[1] - down, root.at[2]);
      bone?.scale.setScalar(size);
    }
  }

  update(state: EarState, seconds: number) {
    const { seed, time } = state;
    const calm = 1 - state.rest;
    const awake = state.eyes !== 'closed' && state.eyes !== 'sleepy';

    const twitch = this.twitches[state.tickled ? 'guest' : 'every'].at(seed, time);
    const twitchingSide = twitch.chance < 0.5 ? 1 : -1;
    const { count } = this.flops.at(seed, time);
    if (count !== this.flopped) {
      this.flopped = count;
      for (const ear of this.ears) {
        const chance = chanceOf(seed, count, ear.side);
        ear.flop =
          chance < FLOP.chance ? 0 : FLOP.least + (1 - FLOP.least) * ((chance - FLOP.chance) / (1 - FLOP.chance));
      }
    }

    const [eyes, mouth] = [WITH_EYES[state.eyes], WITH_MOUTH[state.mouth]];
    const mood = { out: eyes.out + (mouth?.out ?? 0), back: eyes.back + (mouth?.back ?? 0) };
    const rising = within(state.rising, MOST.rising) * TRAIL.rising * calm;
    const tilting = within(state.tilting, MOST.tilting) * TRAIL.tilting * calm;
    const nodding = within(state.nodding, MOST.nodding) * TRAIL.nodding * calm;
    const turning = within(state.turning, MOST.turning) * TRAIL.turning * calm;

    const steps = Math.max(1, Math.ceil(seconds / LONGEST_STEP));
    const step = seconds / steps;

    for (const { side, flop, parts } of this.ears) {
      const twitching =
        twitchingSide === side && twitch.since < TWITCH.seconds
          ? Math.sin((twitch.since / TWITCH.seconds) * Math.PI)
          : 0;
      const flapping = Math.sin(time * 42 + side) * state.shaking * 0.4;
      // The one on the side it looks to is ahead of the other
      const listening = (state.eyes === 'left' ? side : state.eyes === 'right' ? -side : 0) * 0.14;
      const winking = state.eyes === 'wink' ? side < 0 : state.eyes === 'winkLeft' && side > 0;
      const droop = THREE.MathUtils.clamp(
        mood.out + state.soaked * 0.7 + state.ducked + (winking ? 0.3 : 0),
        DROOP.min,
        DROOP.max,
      );
      const hanging = Math.max(0, droop);
      const swing = THREE.MathUtils.clamp(
        rising + (tilting - turning) * side + twitching * TWITCH.far + flapping,
        SWING.in,
        SWING.out,
      );
      const behind = mood.back + state.wind * 0.5 + state.ducked * 0.5 + nodding - listening + twitching * 0.2;
      // Down already, there's nothing left to flop over
      const flopped = awake ? flop * calm * (1 - hanging) : 0;

      this.joints.forEach((joint, i) => {
        const part = parts[i];
        const firmness = THREE.MathUtils.lerp(FIRMNESS.root, FIRMNESS.tip, i / parts.length);
        if (!part) return;
        const share = this.underHat && joint.at[1] < UNDER_HAT.top ? UNDER_HAT.share : 1;
        const out = (droop * joint.out + swing * joint.swing) * share;
        const back = (behind * joint.lean - hanging * joint.fold - flopped * joint.flop) * share;
        const slowing = 2 * DAMPING * Math.sqrt(firmness);
        for (let n = 0; n < steps; n++) {
          part.speedOut += ((out - part.out) * firmness - part.speedOut * slowing) * step;
          part.speedBack += ((back - part.back) * firmness - part.speedBack * slowing) * step;
          part.out += part.speedOut * step;
          part.back += part.speedBack * step;
        }
        const [x, y, z] = joint.hinge;
        // Mirrored, it runs the other way
        this.hinge.set(x, y * side, z).normalize();
        part.bone.quaternion
          .setFromAxisAngle(FORWARD, -side * part.out)
          .multiply(this.turn.setFromAxisAngle(UP, side * hanging * joint.twist * share))
          .multiply(this.fold.setFromAxisAngle(this.hinge, -part.back));
      });
    }
  }

  /** Its joints, the skull first, with where each was when the head was made. */
  get rests(): (readonly [bone: THREE.Bone, rest: THREE.Matrix4])[] {
    const { bones = [], boneInverses = [] } = this.skeleton ?? {};
    return bones.map((bone, i) => [bone, boneInverses[i] ?? new THREE.Matrix4()]);
  }

  dispose() {
    this.root.removeFromParent();
    this.skeleton?.dispose();
  }
}
