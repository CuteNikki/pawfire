import * as THREE from 'three';

import { doneness, stageAt, type Snack, type Stage } from '@campfire/shared';

import type { Cat } from './cat';
import type { EyesShape } from './cat-paint';
import { during, smooth, type Joints } from './cat-poses';
import { Flames } from './fire';
import { BESIDE, ON_BACK } from './fishing';
import { leftAfter, Morsel } from './foods';
import { land } from './here';
import { clearUnder, Litter } from './litter';
import type { MouthShape } from './mouths';
import { painted } from './painted';
import { Quiet } from './quiet';
import type { Splashes } from './splash';
import { outlined, thinner, toon } from './toon';
import { STICK_COLOR } from './wood';

const { sin, max } = Math;

/** They `give` it to someone else, who will `get` it. */
export type SnackPhase = 'roast' | 'hold' | 'eat' | 'give' | 'get';

/** How long it takes to get a stick out and to put it away, in seconds. */
const DRAW = { out: 0.55, away: 0.4 };
/** From the paw to the tip, and how much of it sticks out behind the paw, in metres. It has many `parts` to be wet in some. */
const STICK = { length: 0.8, behind: 0.13, thick: 0.013, thin: 0.008, parts: 36 };
/** Where the paw is for each, seen from the chest, in metres. */
const GRIPS: Record<Exclude<SnackPhase, 'eat'>, THREE.Vector3> = {
  roast: new THREE.Vector3(-0.11, 0.03, 0.25),
  hold: new THREE.Vector3(-0.25, 0.03, 0.16),
  // Only until it's clear where they meet
  give: new THREE.Vector3(-0.1, 0.03, 0.4),
  get: new THREE.Vector3(-0.1, 0.03, 0.4),
};
/**
 * Where the paw is to eat something short, and something long: as far from the mouth as an arm gets, and low enough for the
 * stick to stay below whoever sits there. It's this far `behind` the food, and holds it this far from the mouth, or up to
 * this much further `away` from it between two bites, for everyone to see what's left, in metres. That goes `up` to the tip
 * of the stick on the way to the next bite, this quickly, or the bare stick would end up in the head.
 */
const EATS = {
  short: new THREE.Vector3(-0.13, 0.27, 0.44),
  long: new THREE.Vector3(-0.4, 0.12, 0.39),
  behind: 0.085,
  mouth: 0.015,
  away: 0.24,
  up: 14,
};
/**
 * Which ways an empty stick may fly, seen from the chest, the best one first. It goes where nobody is: no spot of it, so
 * far ahead of the paw, comes closer than `clear` to anyone, in metres.
 */
const TOSS = {
  ways: [
    [-0.95, 0.3],
    [-0.72, 0.7],
    [-0.25, 0.97],
    [0.3, 0.95],
  ].map(([x = 0, z = 0]) => new THREE.Vector3(x, -0.05, z).normalize()),
  spots: [0.25, 0.65, 1.05],
  /** Where sticks are held over a fire, as parts of the way there. */
  held: [0.4, 0.6, 0.8],
  clear: 0.6,
};
/** Where the paw lets go of it for one of those ways. */
const letGoAt = (way: THREE.Vector3) => new THREE.Vector3(way.x * 0.17 - 0.2, -0.02, way.z * 0.25 + 0.2);
/**
 * When a stick goes from one paw to the other, in seconds, and how long the other one waits for it at most. They meet a
 * little above the middle between them, unless they are too far apart, in metres. The paws are that far `apart` on it.
 * Whoever has it takes it in both paws first, and holds it out from then on, and whoever gets it does so with the paw on
 * that side: the left one for someone further than `across` to the left, in radians.
 */
const HAND_OVER = { at: 0.8, waits: 0.5, above: 0.04, far: 1.7, apart: 0.1, across: 0.4, out: 0.3 };
/** Where a stick is when it's in both paws, seen from the chest, and how it points: too far ahead to touch the face. */
const BOTH = { spot: new THREE.Vector3(0, 0, 0.45), aim: new THREE.Vector3(-0.05, 0.8, 0.6).normalize() };
/** Straight up, so that both hold it in the same way. */
const UPRIGHT = new THREE.Vector3(0, 1, 0);
/** How far the end of a stick stays above the ground while someone eats from it, in metres. */
const ABOVE_GROUND = 0.04;
/** How far food goes past the tip of the stick, in metres. */
const TIP = 0.015;
/** How wide the line around the stick is, next to the usual one. */
const THIN = 0.6;
/** Which way the stick points while it's only held: up, away from its owner's face. */
const HELD = new THREE.Vector3(-0.3, 0.76, 0.58).normalize();
/**
 * How a stick comes out from behind its owner's back: it points backwards there, then off to the side, and never up through
 * their head. It's small on the way, or it would hit whoever sits there, and nothing is left of how they held the last one.
 */
const COMES_OUT = {
  back: new THREE.Vector3(-0.35, 0.05, -0.93).normalize(),
  side: new THREE.Vector3(-1.5, 0.05, 0.1),
  small: 0.35,
  whole: 0.85,
  anew: 0.2,
};
/** Where food is best over the fire: this far from its middle and this high above the ground, in metres. */
const OVER_FIRE = { away: 0.2, high: 0.5 };
/** Where a mouth is on a head, as a direction from its middle. */
const MOUTH = new THREE.Vector3(0, -0.36, 0.93).normalize();
/** When it's bitten into, in seconds, and how long it takes until the stick is dropped. */
const BITES = [0.7, 2.2, 3.7] as const;
/** Everything has a crust by then. */
const CRUST: readonly Stage[] = ['dark', 'burning'];
/** How long the food takes to the mouth, and until it's away from there again. */
const COMES = 0.4;
const GOES = 0.45;
const LOWERED = BITES[2] + 0.15;
const EATEN = BITES[2] + 0.5;
const EATING = BITES[2] + 1.8;
/** When the jaw closes after each bite, in seconds after that, and how long it's open before that. */
const CHEWS = [0.3, 0.52, 0.74] as const;
const JAW = 0.13;
const CLOSES = BITES.flatMap((bite) => CHEWS.map((chew) => bite + chew));
/** When everything has been swallowed. */
export const DONE = BITES[2] + CHEWS[2] + 0.12;
/** How big the flames on something that burns are, next to those of the campfire. */
const FLAME = 0.24;
const Z = new THREE.Vector3(0, 0, 1);
const UP = new THREE.Vector3(0, 1, 0);

/** What someone does with food on a stick. */
export interface Snacking {
  phase: SnackPhase;
  time: number;
  stage: Stage;
  /** Where the paws that hold the stick are, seen from the chest. */
  paws: { left?: THREE.Vector3; right?: THREE.Vector3 };
}

/** How close the food is to the mouth, up to 1 for a bite. */
const biting = (time: number) =>
  max(...BITES.map((bite) => smooth(bite - COMES, bite, time) * (1 - smooth(bite + 0.08, bite + GOES, time))));

/** How much of the stick may be bare where food was bitten off, when the food is up to so far `away` from the mouth. */
function bareAt(time: number, away: number) {
  if (BITES.some((bite) => time > bite - COMES && time < bite)) return 0;
  // Until then it's still being pulled out of the mouth
  return BITES.some((bite) => time >= bite && time < bite + GOES) ? Infinity : away;
}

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
  if (phase === 'give') return ['happy', 'smile'];
  if (phase === 'get') return ['open', 'laugh'];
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
  if (phase === 'give' || phase === 'get') {
    const reach = smooth(0, HAND_OVER.at * 0.8, time);
    pose.chestLean += reach * 0.1;
    if (standing) pose.lean += reach * 0.05;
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
    new THREE.CylinderGeometry(thin, thick, length + behind, 7, STICK.parts)
      .rotateX(Math.PI / 2)
      .translate(0, 0, (length - behind) / 2),
    STICK_COLOR,
  );
  return { stick };
})();

/** Someone's stick, and what's on it. */
export class Skewer {
  /** What isn't attached to the cat: the flames on something that burns, and sticks on the ground. */
  readonly root = new THREE.Group();
  private fire = new Quiet();
  private litter: Litter[] = [];
  /** How many sticks have hit the ground so far. */
  landed = 0;
  /** Whether the last one landed in water. */
  landedWet = false;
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
  /** How far what's left of the food has gone up to the tip, in metres. */
  private up = 0;
  /** Where the food is, in the world. */
  private spot = new THREE.Vector3();
  /** Who they hand it to, or who hands it to them. */
  private other: Skewer | null = null;
  /** Who gave them what they have, or got what they had, if anyone. */
  bond: { cat: Cat; gave: boolean } | null = null;
  /** Which way the empty stick goes. */
  private toss: THREE.Vector3 | null = null;
  private people: readonly Cat[] = [];
  private burned = 0;

  constructor(private cat: Cat) {
    this.stick.add(new THREE.Group().add(outlined(shapes.stick, wood, thinner(THIN), true)));
    this.stick.visible = false;
    cat.chest.add(this.stick);
    this.root.add(this.fire);
  }

  /** Has this on a stick from now on, or had it `already`. */
  take(snack: Snack, already = false) {
    const isSame = this.snack !== null && this.snack.since === snack.since;
    if (!isSame) {
      this.put(snack);
      this.bond = null;
    }
    this.snack = snack;
    this.start(snack.taken === null ? 'roast' : 'hold');
    if (already) this.drawn = 1;
  }

  /** Holds it out to someone, until they take it. */
  give(other: Skewer) {
    if (!this.phase) return;
    this.other = other;
    this.bond = { cat: other.cat, gave: true };
    this.start('give');
  }

  /** Reaches out for what someone else holds out to them. */
  get(snack: Snack, other: Skewer) {
    this.put(snack);
    this.snack = snack;
    this.other = other;
    this.bond = { cat: other.cat, gave: false };
    this.drawn = 0;
    this.start('get');
  }

  /** Eats what's on it, if there's something. */
  eat() {
    if (this.phase) this.start('eat');
  }

  /** Puts the stick away, with whatever is on it. */
  stop() {
    this.phase = null;
  }

  /** Where the food is, in the world. */
  get at(): THREE.Vector3 {
    return this.spot;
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
    this.up = 0;
    this.morsel = new Morsel(snack.food);
    this.stick.scale.setScalar(1);
    this.stick.children[0]?.add(this.morsel.root);
  }

  private start(phase: SnackPhase) {
    this.toss = null;
    this.phase = phase;
    this.time = 0;
  }

  /**
   * After the cat has moved. `now` is the server's clock. It's `stowed` while there's no paw left for it. `people` are all
   * who are there.
   */
  update(seconds: number, now: number, stowed: boolean, people: readonly Cat[]) {
    const { cat, stick } = this;
    this.people = people;
    this.time += seconds;
    for (const litter of this.litter) {
      const wasDown = litter.isDown;
      litter.update(seconds);
      if (litter.isDown && !wasDown) {
        this.landed++;
        this.landedWet = litter.isWet;
      }
      if (litter.isGone) {
        litter.root.removeFromParent();
        litter.dispose();
      }
    }
    if (this.litter[0]?.isGone) this.litter.shift();
    if (this.phase === 'get' && !this.takeOver()) {
      stick.visible = false;
      const paw = this.meet(this.grip, HAND_OVER.apart);
      cat.snacking = { phase: 'get', time: this.time, stage: this.stage, paws: { [this.takingPaw]: paw } };
      return;
    }
    // Whoever it was for isn't there anymore
    if (this.phase === 'give' && this.time > HAND_OVER.at + HAND_OVER.waits) this.stop();
    if (this.phase === 'eat' && this.time > EATING) this.stop();
    if (this.phase === 'eat' && this.time > EATEN && this.drawn > 0) this.drop();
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
      if (this.phase === 'eat') cat.snacking = { phase: 'eat', time: this.time, stage: this.stage, paws: {} };
      return;
    }
    if (this.snack && this.phase !== 'eat') {
      const done = doneness(this.snack, now);
      this.stage = stageAt(done);
      this.morsel?.brown(done);
    }
    this.hold(seconds);
    if (this.phase === 'roast' && this.drawn === 1) clearUnder(stick.getWorldPosition(new THREE.Vector3()), this.spot);
    const isOnFire = this.stage === 'burning' && this.phase === 'roast';
    this.burn(THREE.MathUtils.clamp(this.burned + (isOnFire ? seconds : -seconds) * 2, 0, 1));
    cat.snacking = {
      phase: this.phase ?? 'hold',
      time: this.time,
      stage: this.stage,
      paws: this.paws,
    };
  }

  /** Its paws on the stick: both of them to give it to someone, the left one below the right one. */
  private get paws() {
    const { cat, phase, stick } = this;
    if (phase !== 'give' || cat.lamp) return { right: stick.position };
    const down = Z.clone().applyQuaternion(stick.quaternion).multiplyScalar(-HAND_OVER.apart);
    return { right: stick.position, left: down.add(stick.position) };
  }

  /** The paw on the side of whoever hands it something, unless there's a lamp in it. */
  private get takingPaw() {
    const { cat, other } = this;
    return other && !cat.lamp && cat.wayTo(other.cat.root.position) > HAND_OVER.across ? 'left' : 'right';
  }

  /** Where the two of them meet, seen from the chest, or how it's held if they are too far apart for that. */
  private meet(to: THREE.Vector3, higher = 0) {
    const { cat, other, phase } = this;
    const [mine, theirs] = [cat, other?.cat].map((one) => one?.chest.getWorldPosition(new THREE.Vector3()));
    if (!mine || !theirs || mine.distanceTo(theirs) > HAND_OVER.far) return to.copy(GRIPS.give);
    cat.chest.updateWorldMatrix(true, false);
    to.lerpVectors(mine, theirs, 0.5).y += HAND_OVER.above + higher;
    // Sticks don't float, so whoever holds it does so for as long as the other one can't get there
    cat.chest.worldToLocal(to);
    if (phase === 'get') return cat.withinReach(this.takingPaw, to);
    if (!cat.lamp) cat.withinReach('left', to);
    return cat.withinReach('right', to);
  }

  /** Gets it from the other paw once both are there. Returns whether they have it now. */
  private takeOver() {
    const { other, cat, stick, time } = this;
    const isHeldOut = other?.phase === 'give' && other.time >= HAND_OVER.at;
    if (time < HAND_OVER.at || (!isHeldOut && time < HAND_OVER.at + HAND_OVER.waits)) return false;
    if (other && isHeldOut) {
      // Right where it is, and from there it comes closer
      cat.chest.updateWorldMatrix(true, false);
      other.stick.updateWorldMatrix(true, false);
      cat.chest.worldToLocal(other.stick.getWorldPosition(this.grip));
      const turned = cat.chest.getWorldQuaternion(new THREE.Quaternion()).invert();
      this.aim.copy(Z).applyQuaternion(turned.multiply(other.stick.getWorldQuaternion(new THREE.Quaternion())));
      this.slid = other.slid;
      const up = this.aim.clone().multiplyScalar(HAND_OVER.apart);
      this.grip.add(up);
      this.slid += HAND_OVER.apart;
      this.stage = other.stage;
      other.letGo();
    }
    stick.visible = true;
    cat.passPaw(this.takingPaw, 'right');
    this.other = null;
    this.drawn = 1;
    this.start('hold');
    return true;
  }

  /** Somebody else has it now. */
  private letGo() {
    this.phase = this.other = null;
    this.drawn = 0;
    this.stick.visible = false;
    this.morsel?.dispose();
    this.morsel = this.snack = null;
  }

  /** What the sticks it dropped do to the water they lie in. */
  stir(splashes: Splashes) {
    for (const litter of this.litter) litter.stir(splashes);
  }

  /** There's nothing left on it. */
  private drop() {
    const inner = this.stick.children[0];
    const stick = inner?.children[0];
    if (!stick) return;
    const litter = new Litter(stick, -STICK.behind, STICK.length, STICK.thick);
    this.litter.push(litter);
    this.root.add(litter.root);
    this.drawn = 0;
    this.stick.visible = false;
  }

  /** The first way for an empty stick on which nobody is or holds something, or the one with the most room. */
  private freeWay() {
    const { cat, people } = this;
    const { x, z } = cat.root.position;
    const taken: { x: number; z: number }[] = [land.fireNear(x, z)];
    // Whoever has just eaten may well take the next one
    for (const other of people) {
      const { position } = other.root;
      if (other !== cat) taken.push(position);
      if (other !== cat && other.snacking?.phase !== 'roast') continue;
      const fire = land.fireNear(position.x, position.z);
      for (const part of TOSS.held) {
        taken.push({ x: position.x + (fire.x - position.x) * part, z: position.z + (fire.z - position.z) * part });
      }
    }
    const roomOn = (way: THREE.Vector3) =>
      Math.min(
        ...TOSS.spots.flatMap((ahead) => {
          const spot = cat.chest.localToWorld(letGoAt(way).addScaledVector(way, ahead));
          return taken.map((one) => Math.hypot(one.x - spot.x, one.z - spot.z));
        }),
      );
    const ways = TOSS.ways.map((way) => ({ way, room: roomOn(way) }));
    const most = ways.reduce((best, one) => (one.room > best.room ? one : best));
    return (ways.find(({ room }) => room > TOSS.clear) ?? most).way;
  }

  private hold(seconds: number) {
    const { cat, stick, grip, aim, morsel, drawn, time } = this;
    const phase = this.phase ?? 'hold';
    // Wherever it was the last time, it starts anew
    const ease = drawn < COMES_OUT.anew ? 1 : 1 - Math.exp(-13 * seconds);
    cat.chest.updateWorldMatrix(true, false);
    if (phase === 'eat' && time > LOWERED) this.toss ??= this.freeWay();
    const { toss } = this;
    const closer = phase === 'give' && time < HAND_OVER.out;
    // What's left to eat, where it goes, and how far from there the paw has to be to hold only the stick
    const left = morsel ? morsel.length * leftAfter(this.bites) : 0;
    const mouth = cat.chest.worldToLocal(cat.surfaceOfHead(MOUTH, new THREE.Vector3()));
    const room = left + EATS.mouth + EATS.behind;
    const [near, far] = [mouth.distanceTo(EATS.short), mouth.distanceTo(EATS.long)];
    const lowered = phase === 'eat' ? 1 - biting(time) : 0;
    const further = THREE.MathUtils.clamp((room + EATS.away * lowered - near) / (far - near), 0, 1);
    const eaten = morsel ? morsel.length - left : 0;
    const spot = closer
      ? BOTH.spot
      : phase === 'give'
        ? this.meet(new THREE.Vector3())
        : toss
          ? letGoAt(toss)
          : phase === 'eat'
            ? new THREE.Vector3().lerpVectors(EATS.short, EATS.long, further)
            : GRIPS[phase];
    grip.lerp(spot, ease);
    const target = HELD.clone();
    let slid = 0;
    if (closer) {
      target.copy(BOTH.aim);
    } else if (phase === 'give') {
      target.copy(UPRIGHT).transformDirection(cat.chest.matrixWorld.clone().invert());
    } else if (toss) {
      target.copy(toss);
    } else if (phase === 'roast') {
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
      target.copy(mouth).sub(grip);
      const away = THREE.MathUtils.clamp(target.length() - room, 0, EATS.away);
      const bare = eaten - bareAt(time, away);
      if (bare > this.up) this.up += (bare - this.up) * (1 - Math.exp(-EATS.up * seconds));
      const reach = target.length() - away * lowered - EATS.mouth;
      slid = STICK.length - eaten + this.up - reach;
      target.normalize();
    }
    aim.lerp(target, ease).normalize();
    this.slid += (slid - this.slid) * ease;
    if (phase === 'eat') this.slid = Math.min(this.slid, this.roomBelow());

    const part = smooth(0.1, 0.9, drawn);
    const curve = (to: THREE.Vector3, from: THREE.Vector3, past: THREE.Vector3, end: THREE.Vector3) =>
      to
        .copy(from)
        .multiplyScalar((1 - part) ** 2)
        .addScaledVector(past, 2 * part * (1 - part))
        .addScaledVector(end, part ** 2);
    curve(stick.position, ON_BACK.spot, BESIDE.spot, grip);
    stick.quaternion.setFromUnitVectors(Z, curve(new THREE.Vector3(), COMES_OUT.back, COMES_OUT.side, aim).normalize());
    stick.scale.setScalar(COMES_OUT.small + (1 - COMES_OUT.small) * smooth(0, COMES_OUT.whole, drawn));
    const inner = stick.children[0];
    if (inner) inner.position.z = -this.slid * part;
    if (morsel) {
      morsel.bitten(this.bites);
      morsel.root.position.z = STICK.length - morsel.length + TIP + this.up;
      stick.updateWorldMatrix(true, true);
      morsel.root.localToWorld(this.spot.set(0, 0, (morsel.length * leftAfter(this.bites)) / 2));
    }
  }

  /** How much of the stick can be behind the paw without its end going into the ground. */
  private roomBelow() {
    const { cat, grip, aim } = this;
    const steep = aim.clone().transformDirection(cat.chest.matrixWorld).y;
    if (steep < 0.01) return STICK.length;
    const high = cat.chest.localToWorld(grip.clone()).y - cat.root.position.y - ABOVE_GROUND;
    return max(0, high / steep - STICK.behind);
  }

  /** `size` is how big the flames on it are, from 0 to 1. */
  private burn(size: number) {
    this.burned = size;
    this.fire.visible = size > 0;
    if (!size) return;
    if (!this.flames) {
      this.flames = new Flames();
      this.fire.add(this.flames.root);
    }
    this.flames.update(this.time * 1.6);
    this.fire.position.copy(this.spot).addScaledVector(UP, -0.03);
    this.fire.scale.setScalar(size * FLAME);
  }

  dispose() {
    for (const litter of this.litter) litter.dispose();
    this.morsel?.dispose();
    this.flames?.dispose();
    this.stick.removeFromParent();
    this.root.removeFromParent();
  }
}
