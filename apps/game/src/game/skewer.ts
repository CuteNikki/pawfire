import * as THREE from 'three';

import { doneness, stageAt, type Snack, type Stage } from '@campfire/shared';

import type { Cat } from './cat';
import type { EyesShape, MouthShape } from './cat-paint';
import { during, smooth, type Joints } from './cat-poses';
import { Flames } from './fire';
import { BESIDE, ON_BACK } from './fishing';
import { Morsel } from './foods';
import { land } from './here';
import { painted } from './painted';
import { Quiet } from './quiet';
import { outlined, thinner, toon } from './toon';

const { sin, max } = Math;

export type SnackPhase = 'roast' | 'hold' | 'eat';

/** How long it takes to get a stick out and to put it away, in seconds. */
const DRAW = { out: 0.55, away: 0.4 };
/** From the paw to the tip, and how much of it sticks out behind the paw, in metres. */
const STICK = { length: 0.95, behind: 0.13, thick: 0.013, thin: 0.008 };
/** Where the paw is for each, seen from the chest, in metres. */
const GRIPS: Record<SnackPhase, THREE.Vector3> = {
  roast: new THREE.Vector3(-0.11, 0.03, 0.25),
  hold: new THREE.Vector3(-0.25, 0.03, 0.16),
  eat: new THREE.Vector3(-0.3, -0.07, 0.36),
};
/** Which way the stick points while it's only held: up, away from its owner's face. */
const HELD = new THREE.Vector3(-0.42, 0.8, 0.36).normalize();
const BEHIND = new THREE.Vector3(0.1, 1, -0.35).normalize();
/** Where food is best over the fire: this far from its middle and this high above the ground, in metres. */
const OVER_FIRE = { away: 0.2, high: 0.5 };
/** Where a mouth is on a head, as a direction from its middle. */
const MOUTH = new THREE.Vector3(0, -0.36, 0.93).normalize();
/** When it's bitten into, in seconds, how much is left then, and how long eating takes until the stick is put away. */
const BITES = [0.6, 1.6, 2.6] as const;
const LEFT = [1, 0.68, 0.36, 0] as const;
/** Everything has a crust by then. */
const CRUST: readonly Stage[] = ['dark', 'burning'];
const EATEN = 3.1;
const EATING = 4.4;
/** When the jaw closes after each bite, in seconds after that, and how long it's open before that. */
const CHEWS = [0.3, 0.52, 0.74] as const;
const JAW = 0.13;
const CLOSES = BITES.flatMap((bite) => CHEWS.map((chew) => bite + chew));
/** When everything has been swallowed. */
const DONE = BITES[2] + CHEWS[2] + 0.12;
/** How big the flames on something that burns are, next to those of the campfire. */
const FLAME = 0.24;
const Z = new THREE.Vector3(0, 0, 1);
const UP = new THREE.Vector3(0, 1, 0);

/** What someone does with food on a stick. */
export interface Snacking {
  phase: SnackPhase;
  time: number;
  stage: Stage;
  /** Where the paw holds the stick, seen from the chest. */
  paw: THREE.Vector3;
}

/** How close the food is to the mouth, up to 1 for a bite. */
const biting = (time: number) =>
  max(...BITES.map((bite) => smooth(bite - 0.3, bite, time) * (1 - smooth(bite + 0.1, bite + 0.35, time))));

const AFTER: Record<Stage, [EyesShape, MouthShape]> = {
  raw: ['sleepy', 'pout'],
  warm: ['happy', 'smile'],
  golden: ['stars', 'laugh'],
  dark: ['open', 'pout'],
  burning: ['squeezed', 'ouch'],
};

/** What it looks like meanwhile, or null for whatever it looked like. */
export function snackingFace({ phase, time, stage }: Snacking): [EyesShape, MouthShape] | null {
  if (phase === 'roast') return stage === 'burning' ? ['wide', 'oh'] : null;
  if (phase === 'hold') return null;
  if (BITES.some((bite) => time > bite - 0.24 && time < bite)) return ['open', 'yawn'];
  if (time > DONE) return AFTER[stage];
  if (time < BITES[0]) return ['open', 'smile'];
  return ['happy', CLOSES.some((close) => time > close - JAW && time < close) ? 'oh' : 'smile'];
}

/** What the rest of the cat does. Changes the pose. */
export function snack(pose: Joints, { phase, time, stage }: Snacking, standing: boolean) {
  if (phase === 'roast') {
    pose.lookTurn *= 0.4;
    pose.lookNod += 0.08;
    pose.chestLean += 0.05 + sin(time * 1.1) * 0.015;
    // Out with it!
    if (stage === 'burning') pose.chestTwist += sin(time * 23) * 0.05;
    return;
  }
  if (phase === 'hold') return;
  const bite = biting(time);
  pose.lookTurn *= 0.2;
  pose.nod += bite * 0.12 - 0.02;
  pose.chestLean += bite * 0.04;
  // Its head goes along with the jaw
  const chew = max(...CLOSES.map((close) => during(close - JAW, close + JAW, time)));
  pose.nod += chew * 0.05;
  pose.squash -= chew * 0.012;
  if (time < DONE) return;
  const joy = stage === 'golden' ? during(DONE, EATING, time) : 0;
  if (standing) pose.hop += Math.abs(sin(time * 9)) * 0.05 * joy;
  if (stage === 'burning' || stage === 'raw') pose.tilt += sin(time * 17) * 0.05;
}

const wood = toon({ vertexColors: true });
const shapes = (() => {
  const { length, behind, thick, thin } = STICK;
  const stick = painted(
    new THREE.CylinderGeometry(thin, thick, length + behind, 7)
      .rotateX(Math.PI / 2)
      .translate(0, 0, (length - behind) / 2),
    '#8d6242',
  );
  return { stick };
})();

/** Someone's stick, and what's on it. */
export class Skewer {
  /** What isn't attached to the cat: the flames on something that burns. */
  readonly root = new Quiet();
  phase: SnackPhase | null = null;
  /** Seconds since that began. */
  time = 0;
  stage: Stage = 'raw';
  private snack: Snack | null = null;
  private morsel: Morsel | null = null;
  private stick = new Quiet();
  private flames: Flames | null = null;
  /** How far it's out, from 0 on its owner's back to 1 in front of them. */
  private drawn = 0;
  private grip = GRIPS.hold.clone();
  /** Which way it points, seen from the chest, and how much of it is behind the paw. */
  private aim = HELD.clone();
  private slid = 0;
  /** Where the food is, in the world. */
  private spot = new THREE.Vector3();
  private paw = new THREE.Vector3();
  private burned = 0;

  constructor(private cat: Cat) {
    this.stick.add(new THREE.Group().add(outlined(shapes.stick, wood, thinner(0.6), true)));
    this.stick.visible = false;
    cat.chest.add(this.stick);
  }

  /** Has this on a stick from now on, or had it `already`. */
  take(snack: Snack, already = false) {
    const isSame = this.snack !== null && this.snack.since === snack.since;
    if (!isSame) this.put(snack);
    this.snack = snack;
    this.start(snack.taken === null ? 'roast' : 'hold');
    if (already) this.drawn = 1;
  }

  /** Eats what's on it, if there's something. */
  eat() {
    if (this.phase) this.start('eat');
  }

  /** Puts the stick away, with whatever is on it. */
  stop() {
    this.phase = null;
  }

  /** Where there's something to take or to eat, if there is. */
  get food() {
    return (this.phase === 'roast' || this.phase === 'hold') && this.drawn === 1 ? this.spot : null;
  }

  /** How many times it has been bitten into. */
  get bites() {
    return this.phase === 'eat' ? BITES.filter((bite) => this.time >= bite).length : 0;
  }

  /** How many times it has been chewed since then. */
  get chews() {
    return this.phase === 'eat' ? CLOSES.filter((close) => this.time >= close).length : 0;
  }

  /** Whether it crunches. */
  get isCrisp() {
    const food = this.snack?.food;
    return food === 'corn' || (food === 'bread' && this.stage === 'golden') || CRUST.includes(this.stage);
  }

  /** What it is that they could offer someone, if there's something. */
  get ready() {
    return this.phase === 'hold' ? this.snack : null;
  }

  get isBurning() {
    return this.burned > 0;
  }

  private put(snack: Snack) {
    this.morsel?.dispose();
    this.morsel = new Morsel(snack.food);
    this.morsel.root.position.z = STICK.length - this.morsel.length + 0.015;
    this.stick.children[0]?.add(this.morsel.root);
  }

  private start(phase: SnackPhase) {
    this.phase = phase;
    this.time = 0;
  }

  /** After the cat has moved. `now` is the server's clock. It's `stowed` while there's no paw left for it. */
  update(seconds: number, now: number, stowed: boolean) {
    const { cat, stick } = this;
    this.time += seconds;
    if (this.phase === 'eat' && this.time > EATING) this.stop();
    const out = this.phase !== null && !stowed && !(this.phase === 'eat' && this.time > EATEN);
    this.drawn = THREE.MathUtils.clamp(this.drawn + (out ? seconds / DRAW.out : -seconds / DRAW.away), 0, 1);
    stick.visible = this.drawn > 0.1;
    cat.snacking = null;
    if (this.drawn === 0) {
      if (!this.phase) {
        this.morsel?.dispose();
        this.morsel = this.snack = null;
      }
      this.burn(0);
      // Still chewing
      if (this.phase === 'eat') cat.snacking = { phase: 'eat', time: this.time, stage: this.stage, paw: this.paw };
      return;
    }
    if (this.snack && this.phase !== 'eat') {
      const done = doneness(this.snack, now);
      this.stage = stageAt(done);
      this.morsel?.brown(done);
    }
    this.hold(seconds);
    const isOnFire = this.stage === 'burning' && this.phase === 'roast';
    this.burn(THREE.MathUtils.clamp(this.burned + (isOnFire ? seconds : -seconds) * 2, 0, 1));
    cat.snacking = {
      phase: this.phase ?? 'hold',
      time: this.time,
      stage: this.stage,
      paw: stick.position,
    };
  }

  private hold(seconds: number) {
    const { cat, stick, grip, aim, morsel, drawn, time } = this;
    const phase = this.phase ?? 'hold';
    const ease = 1 - Math.exp(-13 * seconds);
    cat.chest.updateWorldMatrix(true, false);
    grip.lerp(GRIPS[phase], ease);
    const target = HELD.clone();
    let slid = 0;
    if (phase === 'roast') {
      const { x, z } = cat.root.position;
      const fire = land.fireNear(x, z);
      const out = new THREE.Vector2(x - fire.x, z - fire.z).setLength(OVER_FIRE.away);
      const [atX, atZ] = [fire.x + out.x, fire.z + out.y];
      const high = land.terrainHeight(atX, atZ) + OVER_FIRE.high + sin(time * 1.3) * 0.02;
      cat.chest
        .worldToLocal(target.set(atX, high, atZ))
        .sub(grip)
        .normalize();
    } else if (phase === 'eat') {
      // The end of what's left of it goes to the mouth, a little closer for every bite
      cat.chest.worldToLocal(cat.surfaceOfHead(MOUTH, target)).sub(grip);
      const reach = target.length() - 0.09 * (1 - biting(time)) - 0.015;
      const long = morsel ? morsel.length * (LEFT[this.bites] ?? 0) : 0;
      slid = STICK.length - (morsel?.length ?? 0) + long - reach;
      target.normalize();
    }
    aim.lerp(target, ease).normalize();
    this.slid += (slid - this.slid) * ease;

    // Around its owner's head, in a curve that passes beside it
    const part = smooth(0.1, 0.9, drawn);
    for (const axis of ['x', 'y', 'z'] as const) {
      stick.position[axis] =
        ON_BACK.spot[axis] * (1 - part) ** 2 + BESIDE.spot[axis] * 2 * part * (1 - part) + grip[axis] * part ** 2;
    }
    stick.quaternion.setFromUnitVectors(Z, BEHIND.clone().lerp(aim, part).normalize());
    const inner = stick.children[0];
    if (inner) inner.position.z = -this.slid * part;
    if (morsel) {
      const left = phase === 'eat' ? (LEFT[this.bites] ?? 0) : 1;
      morsel.root.visible = left > 0;
      morsel.root.scale.set(1, 1, max(left, 0.01));
      stick.updateWorldMatrix(true, true);
      morsel.root.localToWorld(this.spot.set(0, 0, morsel.length / 2));
    }
  }

  /** `size` is how big the flames on it are, from 0 to 1. */
  private burn(size: number) {
    this.burned = size;
    this.root.visible = size > 0;
    if (!size) return;
    if (!this.flames) {
      this.flames = new Flames();
      this.root.add(this.flames.root);
    }
    this.flames.update(this.time * 1.6);
    this.root.position.copy(this.spot).addScaledVector(UP, -0.03);
    this.root.scale.setScalar(size * FLAME);
  }

  dispose() {
    this.morsel?.dispose();
    this.flames?.dispose();
    this.stick.removeFromParent();
    this.root.removeFromParent();
  }
}
