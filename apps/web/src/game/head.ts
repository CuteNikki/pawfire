import * as THREE from 'three';

import type { Species } from '@campfire/shared';

import type { EyesShape, MouthShape } from './cat-paint';
import { catShapes, earsOf } from './cat-shapes';
import { outline } from './toon';

/** How the ears are held, in radians: out to the side and down, and back. */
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

/** How firmly the ears and their tips are held, and how soon they stop swinging. */
const FIRMNESS = { root: 210, tip: 120 };
const DAMPING = 0.4;
/** Longer steps would make the springs overshoot more and more. */
const LONGEST_STEP = 1 / 60;
/** How far they trail behind: for each m/s up, and each radian a second the head tilts, nods or turns. */
const TRAIL = { rising: 0.07, tilting: 0.05, nodding: 0.045, turning: 0.02 };
const MOST = { rising: 6, tilting: 6, nodding: 6, turning: 8 };
/** The most and the least an ear goes to each side. */
const REACH = { min: -0.16, max: 1.25 };
/** How much is left of all that under a hat. */
const UNDER_HAT = 0.35;
/** One ear twitches every few seconds, for this long, and this far. */
const TWITCH = { every: [2.5, 8], guest: [0.5, 1.6], seconds: 0.2, far: 0.42 } as const;
/** Long ears bend over in the middle now and then, one or both, for a while in seconds. */
const FLOP = { every: [4, 11], far: 1.15, chance: 0.55 } as const;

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
  wind: number;
  shaking: number;
  /** Whether something sits between them. */
  tickled: boolean;
  /** 1 for lying down, where nothing swings about. */
  rest: number;
}

const between = ([min, max]: readonly [number, number]) => min + Math.random() * (max - min);
const within = (value: number, most: number) => THREE.MathUtils.clamp(value, -most, most);

/** A head, with ears that move by themselves. */
export class Head {
  readonly root = new THREE.Group();
  private still = new THREE.Bone();
  private ears = [1, -1].map((side) => ({
    side,
    root: new THREE.Bone(),
    tip: new THREE.Bone(),
    /** Where the ear and its tip are now, and how fast that changes. */
    now: { out: 0, back: 0, tipOut: 0, tipBack: 0 },
    speed: { out: 0, back: 0, tipOut: 0, tipBack: 0 },
    flop: 0,
  }));
  private skins: THREE.SkinnedMesh[] = [];
  private skeleton: THREE.Skeleton | null = null;
  private shape = earsOf('cat');
  private twitch = { side: 1, left: 3 };
  private nextFlop = 5;
  private time = 0;
  underHat = false;

  constructor(private material: THREE.Material) {
    for (const { root, tip } of this.ears) {
      root.add(tip);
      this.root.add(root);
    }
    this.root.add(this.still);
  }

  become(species: Species) {
    this.shape = earsOf(species);
    const { root, middle } = this.shape;
    this.skeleton?.dispose();
    for (const ear of this.ears) {
      ear.root.position.set(root[0] * ear.side, root[1], root[2]);
      ear.tip.position.set((middle[0] - root[0]) * ear.side, middle[1] - root[1], middle[2] - root[2]);
      ear.flop = 0;
    }
    const back = (x: number, y: number, z: number) => new THREE.Matrix4().makeTranslation(-x, -y, -z);
    const skeleton = new THREE.Skeleton(
      [this.still, ...this.ears.flatMap((ear) => [ear.root, ear.tip])],
      // As seen from the head, wherever that is right now
      [
        new THREE.Matrix4(),
        ...this.ears.flatMap(({ side }) => [
          back(root[0] * side, root[1], root[2]),
          back(middle[0] * side, middle[1], middle[2]),
        ]),
      ],
    );
    this.skeleton = skeleton;
    this.root.remove(...this.skins);
    this.skins = [this.material, outline].map((material) => {
      const skin = new THREE.SkinnedMesh(catShapes.head(species), material);
      skin.bind(skeleton, new THREE.Matrix4());
      skin.castShadow = skin.receiveShadow = material !== outline;
      // Its bounds would be worked out anew for every pose, for a shape this small
      skin.frustumCulled = false;
      return skin;
    });
    this.root.add(...this.skins);
  }

  update(state: EarState, seconds: number) {
    this.time += seconds;
    const { shape, twitch } = this;
    const calm = 1 - state.rest;
    const awake = state.eyes !== 'closed' && state.eyes !== 'sleepy';

    twitch.left -= seconds;
    if (twitch.left < -TWITCH.seconds) {
      Object.assign(twitch, {
        side: Math.random() < 0.5 ? 1 : -1,
        left: between(state.tickled ? TWITCH.guest : TWITCH.every),
      });
    }
    this.nextFlop -= seconds;
    if (this.nextFlop < 0) {
      this.nextFlop = between(FLOP.every);
      for (const ear of this.ears) ear.flop = Math.random() < FLOP.chance ? 0 : FLOP.far * (0.7 + Math.random() * 0.3);
    }

    const [eyes, mouth] = [WITH_EYES[state.eyes], WITH_MOUTH[state.mouth]];
    const mood = { out: eyes.out + (mouth?.out ?? 0), back: eyes.back + (mouth?.back ?? 0) };
    const rising = within(state.rising, MOST.rising) * TRAIL.rising * calm;
    const tilting = within(state.tilting, MOST.tilting) * TRAIL.tilting * calm;
    const nodding = within(state.nodding, MOST.nodding) * TRAIL.nodding * calm;
    const turning = within(state.turning, MOST.turning) * TRAIL.turning * calm;
    const share = this.underHat ? UNDER_HAT : 1;

    for (const ear of this.ears) {
      const { side, now, speed } = ear;
      const twitching =
        twitch.side === side && twitch.left < 0 ? Math.sin((-twitch.left / TWITCH.seconds) * Math.PI) : 0;
      const flapping = Math.sin(this.time * 42 + side) * state.shaking * 0.4;
      // The one on the side it looks to is ahead of the other
      const listening = (state.eyes === 'left' ? side : state.eyes === 'right' ? -side : 0) * 0.14;
      const winking = state.eyes === 'wink' ? side < 0 : state.eyes === 'winkLeft' && side > 0;
      const swing = rising + (tilting - turning) * side;
      const out = mood.out + state.soaked * 0.7 + (winking ? 0.3 : 0) + twitching * TWITCH.far + flapping + swing;
      const behind = mood.back + state.wind * 0.45 + nodding - listening + twitching * 0.2;
      // Long ones hang over as soon as they are down, and only stand up all the way when something is going on
      const hanging = Math.max(0, mood.out + state.soaked * 0.7) * 1.3 + (awake ? ear.flop * calm : 0);
      const target = {
        out: THREE.MathUtils.clamp(out * shape.bends.root, REACH.min, REACH.max) * share,
        back: behind * shape.bends.root * share,
        tipOut:
          THREE.MathUtils.clamp((hanging + swing * 1.6 + flapping) * shape.bends.tip, REACH.min, REACH.max) * share,
        tipBack: (state.wind * 0.5 + nodding * 1.6) * shape.bends.tip * share,
      };
      const steps = Math.max(1, Math.ceil(seconds / LONGEST_STEP));
      const step = seconds / steps;
      for (const key of ['out', 'back', 'tipOut', 'tipBack'] as const) {
        const firmness = key.startsWith('tip') ? FIRMNESS.tip : FIRMNESS.root;
        const slowing = 2 * DAMPING * Math.sqrt(firmness);
        for (let n = 0; n < steps; n++) {
          speed[key] += ((target[key] - now[key]) * firmness - speed[key] * slowing) * step;
          now[key] += speed[key] * step;
        }
      }
      ear.root.rotation.set(-now.back, 0, -side * now.out);
      ear.tip.rotation.set(-now.tipBack, 0, -side * now.tipOut);
    }
  }

  dispose() {
    this.root.removeFromParent();
    this.skeleton?.dispose();
  }
}
