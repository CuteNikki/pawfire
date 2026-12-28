import * as THREE from 'three';

import { SNOWBALL } from '@campfire/shared';

import type { Cat } from './cat';
import type { EyesShape } from './cat-paint';
import { during, smooth, type Joints } from './cat-poses';
import type { MouthShape } from './mouths';
import { Quiet } from './quiet';
import { outline, outlined, toon } from './toon';

const { sin, cos, max } = Math;

/** What someone does with a snowball: they make it, have it, and throw it. */
export type SnowPhase = 'scoop' | 'hold' | 'throw';

/** What the cat has to know about that. */
export interface Snowing {
  phase: SnowPhase;
  time: number;
  /** Which way it goes, in radians to its left. */
  way: number;
  /** Where its paws are, seen from the chest. */
  paws: { left?: THREE.Vector3; right?: THREE.Vector3 };
}

/** When it's out of the snow, and pressed into shape, as shares of the time that takes. */
const SCOOPED = 0.45;
/** How long the arm goes on after it let go, in seconds. */
const FOLLOWS = 0.3;
/** Where the right paw is, seen from the chest. The left one is on the other side, if it helps. */
const PAWS = {
  ground: new THREE.Vector3(-0.07, -0.2, 0.3),
  press: new THREE.Vector3(-0.085, 0.02, 0.27),
  hold: new THREE.Vector3(-0.27, 0.1, 0.15),
  back: new THREE.Vector3(-0.3, 0.3, -0.16),
  ahead: new THREE.Vector3(-0.1, 0.24, 0.4),
  after: new THREE.Vector3(0.04, -0.04, 0.32),
};
/** How far above the paw the ball lies, in metres. */
const IN_PAW = 0.06;

/** What it does meanwhile. Changes the pose. */
export function playInSnow(pose: Joints, { phase, time, way }: Snowing, standing: boolean) {
  if (phase === 'scoop') {
    const part = time / SNOWBALL.scoop;
    const down = during(-0.1, SCOOPED * 2, part);
    pose.chestLean += down * 0.55;
    pose.lookNod += (0.25 - pose.lookNod) * max(down, 0.6);
    pose.lookTurn *= 0.2;
    if (standing) {
      pose.lean += down * 0.35;
      pose.squash -= down * 0.16;
    }
    pose.tailLift += down * 0.12;
    return;
  }
  if (phase !== 'throw') return;
  const back =
    smooth(0, SNOWBALL.windUp * 0.7, time) * (1 - smooth(SNOWBALL.windUp * 0.8, SNOWBALL.windUp * 1.3, time));
  const ahead = during(SNOWBALL.windUp * 0.8, SNOWBALL.windUp + FOLLOWS, time);
  const turned =
    THREE.MathUtils.clamp(way, -1.1, 1.1) * (1 - smooth(SNOWBALL.windUp + 0.1, SNOWBALL.windUp + FOLLOWS, time));
  pose.chestTwist += turned - back * 0.45 + ahead * 0.4;
  pose.chestLean += ahead * 0.28 - back * 0.16;
  pose.lookTurn += back * 0.4 - ahead * 0.3;
  if (standing) pose.lean += ahead * 0.1 - back * 0.06;
}

export function snowyFace({ phase, time }: Snowing): [EyesShape, MouthShape] | null {
  if (phase === 'scoop') return ['open', 'blep'];
  if (phase === 'throw') return time < SNOWBALL.windUp ? ['squeezed', 'grin'] : ['happy', 'grin'];
  return null;
}

/** What happens to someone who gets one on their head, in seconds: the hit, a moment to think about it, and off with it. */
const HIT = { flinch: 0.4, shake: 1.5, calm: 2.3, over: 2.6 };
/** The most that piles up on someone's head. */
const LAYERS = 3;

/** The snow on someone's head, and how they take it. */
export class Pelted {
  readonly root = new Quiet();
  /** Seconds since the last one. */
  private time = Infinity;
  private layers = 0;
  /** Where that came from, in radians to their left. */
  private from = 0;
  private chance = 0;

  constructor() {
    this.root.add(outlined(shapes().cap, snow, outline));
    this.root.visible = false;
  }

  /** `chance` is a number from 0 to 1, the same one on every screen. */
  hit(from: number, chance: number) {
    this.layers = Math.min(LAYERS, this.isOn ? this.layers + 1 : 1);
    this.from = from;
    this.chance = chance;
    this.time = 0;
  }

  get isOn() {
    return this.time < HIT.over;
  }

  get shaking() {
    return smooth(HIT.shake, HIT.shake + 0.15, this.time) * (1 - smooth(HIT.calm - 0.3, HIT.calm, this.time));
  }

  /** `top` is where the head ends, seen from its middle. Returns whether the snow flies off in this moment. */
  update(top: THREE.Vector3, seconds: number) {
    const before = this.time;
    this.time += seconds;
    const falls = smooth(HIT.shake + 0.1, HIT.shake + 0.45, this.time);
    this.root.visible = this.isOn && falls < 1;
    if (!this.root.visible) return false;
    const lands = 1 + during(0, 0.25, this.time) * 0.35;
    const size = (0.75 + 0.25 * this.layers) * (1 - falls);
    this.root.position.copy(top).multiplyScalar(0.97);
    this.root.scale.set(size * lands, max(0.01, (size * (0.7 + 0.3 * this.layers)) / lands), size * lands);
    const flies = HIT.shake + 0.2;
    return before < flies && this.time >= flies;
  }

  get face(): [EyesShape, MouthShape] | null {
    const { time, chance } = this;
    if (!this.isOn) return null;
    if (time < HIT.flinch) return ['squeezed', 'ouch'];
    if (time > HIT.calm - 0.15) return ['happy', 'grin'];
    if (time > HIT.shake) return ['squeezed', 'smile'];
    if (chance < 0.4) return ['happy', 'laugh'];
    return chance < 0.75 ? ['up', 'oh'] : ['up', 'pout'];
  }

  /** Changes the pose. Whoever doesn't stand only moves their head. */
  flinch(pose: Joints, standing: boolean) {
    const { time, from, shaking } = this;
    if (!this.isOn) return;
    const push = during(-0.12, HIT.flinch, time);
    pose.nod -= cos(from) * push * 0.22;
    pose.tilt -= sin(from) * push * 0.25;
    if (standing) {
      pose.chestLean -= cos(from) * push * 0.2;
      pose.squash -= push * 0.06;
      pose.leftArm += push * 0.6;
      pose.rightArm += push * 0.6;
    }
    // Up at what's on there
    const looks = smooth(HIT.flinch, HIT.flinch + 0.15, time) * (1 - smooth(HIT.shake - 0.15, HIT.shake, time));
    pose.lookNod += (-0.16 - pose.lookNod) * looks;
    pose.lookTurn *= 1 - max(looks, shaking);
    pose.tilt += sin(time * 34) * 0.26 * shaking;
    pose.lookTurn += sin(time * 34 - 0.8) * 0.3 * shaking;
    if (shaking > 0.1) pose.tailShake = 0.16 * shaking;
  }

  dispose() {
    this.root.removeFromParent();
  }
}

export const snow = toon({ color: '#f6faff' });
let made: { ball: THREE.BufferGeometry; cap: THREE.BufferGeometry } | null = null;
/** A ball that isn't quite round, and what's left of it on a head. */
export function shapes() {
  if (made) return made;
  const lumpy = (geometry: THREE.BufferGeometry, much: number) => {
    const position = geometry.getAttribute('position');
    const at = new THREE.Vector3();
    for (let i = 0; i < position.count; i++) {
      at.fromBufferAttribute(position, i);
      const { x, y, z } = at.clone().normalize();
      at.multiplyScalar(1 + much * (sin(x * 5.1 + z * 2.3) + sin(y * 6.3 - x * 3.7) + sin(z * 5.7 + y * 2.9)));
      position.setXYZ(i, at.x, at.y, at.z);
    }
    geometry.computeVertexNormals();
    return geometry;
  };
  const cap = lumpy(new THREE.SphereGeometry(1, 28, 18), 0.05).scale(0.15, 0.075, 0.14);
  made = { ball: lumpy(new THREE.SphereGeometry(SNOWBALL.radius, 18, 12), 0.025), cap };
  return made;
}

/** Someone's paws in the snow, and the ball they make. */
export class Thrower {
  phase: SnowPhase | null = null;
  /** Seconds since that began. */
  time = 0;
  /** How many balls left their paw, and how many they made. */
  thrown = 0;
  private ball = new Quiet();
  private paw = PAWS.hold.clone();
  /** Which way it goes, in the world. */
  private yaw = 0;

  constructor(private cat: Cat) {
    this.ball.add(outlined(shapes().ball, snow, outline));
    this.ball.visible = false;
    cat.chest.add(this.ball);
  }

  /** Whether there's one to throw. */
  get isReady() {
    return this.phase === 'hold';
  }

  scoop() {
    this.start('scoop');
  }

  /** Has one already. */
  have() {
    this.start('hold');
  }

  /** Throws it that way, in radians around y. */
  throw(yaw: number) {
    this.yaw = yaw;
    this.start('throw');
  }

  stop() {
    this.phase = null;
  }

  private start(phase: SnowPhase) {
    this.phase = phase;
    this.time = 0;
  }

  /** Where it leaves the paw, in the world. */
  spot(to: THREE.Vector3) {
    return this.ball.getWorldPosition(to);
  }

  /** It's `stowed` while there's no paw left for it. */
  update(seconds: number, stowed: boolean) {
    const { cat, ball, paw } = this;
    this.time += seconds;
    if (this.phase === 'scoop' && this.time > SNOWBALL.scoop) this.start('hold');
    if (this.phase === 'throw' && this.time > SNOWBALL.windUp + FOLLOWS) this.stop();
    const { phase, time } = this;
    if (!phase || stowed) {
      ball.visible = false;
      cat.snowing = null;
      return;
    }
    const part = time / SNOWBALL.scoop;
    const helps = phase === 'scoop' && !cat.lamp;
    if (phase === 'scoop') {
      paw.lerpVectors(PAWS.ground, PAWS.press, smooth(SCOOPED * 0.7, SCOOPED * 1.3, part));
      // Pressed together twice
      paw.x -= Math.abs(sin((part - SCOOPED) * 11)) * 0.035 * smooth(SCOOPED, SCOOPED + 0.1, part);
    } else if (phase === 'hold') paw.lerp(PAWS.hold, 1 - Math.exp(-14 * seconds));
    else {
      const { windUp } = SNOWBALL;
      const out = smooth(windUp * 0.75, windUp * 1.15, time);
      paw.lerpVectors(PAWS.hold, PAWS.back, smooth(0, windUp * 0.7, time)).lerp(PAWS.ahead, out);
      paw.lerp(PAWS.after, smooth(windUp * 1.2, windUp + FOLLOWS, time));
    }
    const grown = phase === 'scoop' ? smooth(SCOOPED * 0.4, 1, part) : 1;
    ball.visible = grown > 0 && (phase !== 'throw' || time < SNOWBALL.windUp);
    ball.scale.setScalar(max(0.01, grown));
    ball.position.copy(paw);
    if (helps) ball.position.x = 0;
    else ball.position.y += IN_PAW;
    const left = helps ? new THREE.Vector3(-paw.x, paw.y, paw.z) : null;
    cat.snowing = {
      phase,
      time,
      way: phase === 'throw' ? cat.wayTo(ahead(cat, this.yaw)) : 0,
      paws: { right: paw, ...(left && { left }) },
    };
  }

  dispose() {
    this.ball.removeFromParent();
  }
}

const ahead = ({ root: { position } }: Cat, yaw: number) =>
  new THREE.Vector3(position.x + sin(yaw), 0, position.z + cos(yaw));
