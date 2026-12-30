import * as THREE from 'three';

import {
  EMOTE_SECONDS,
  isLasting,
  isLying,
  isTouch,
  RUN_SPEED,
  WALK_SPEED,
  type Catch,
  type Dance,
  type Emote,
  type Hat,
  type Look,
  type Species,
} from '@campfire/shared';

import type { Feeling, Notice } from './awareness';
import { castShadows } from './casters';
import { CatPaint, type EyesShape } from './cat-paint';
import {
  armOut,
  armsOverRing,
  beatsUntil,
  Change,
  Choreography,
  dangle,
  enjoy,
  flail,
  mirrored,
  patsUntil,
  perform,
  POSES,
  rejoice,
  REST,
  scratch,
  shuffle,
  SINKING,
  strokesUntil,
  struggle,
  swim,
  TailTakes,
  Takes,
  type Action,
  type Joints,
} from './cat-poses';
import {
  ARM,
  ARM_LENGTH,
  BELL,
  bodyAround,
  catShapes,
  headField,
  isCovered,
  JOINTS,
  onHead,
  SOLES,
  stretchJoint,
  stretchJoints,
  TAIL,
  tailOf,
  tallerWith,
} from './cat-shapes';
import { ContactShadow } from './contact-shadow';
import { finenessAt, hasLines, levelAt, seenFrom, setDetail } from './detail';
import { Expressions, isOngoing, type Beat, type Mood } from './expressions';
import { Fabric } from './fabric';
import { Figure, reachOf, type Limb } from './figure';
import { BURN_SECONDS, TailFire } from './fire';
import { fish, fishingFace, type FishingPhase } from './fishing';
import { Floatie, swimRing } from './floatie';
import { Floating } from './floating';
import { Wings } from './flying';
import { Footfalls } from './footfalls';
import { glassesShape } from './glasses';
import { Head } from './head';
import { CLOTH_PAINTS, colorOf } from './looks';
import type { MouthShape } from './mouths';
import { Quiet } from './quiet';
import { turn } from './remote-motion';
import { chanceOf, Rounds, seedOf } from './rounds';
import type { Field } from './sculpt';
import { DONE, snack, snackingFace, type Snacking } from './skewer';
import { Pelted, playInSnow, snowyFace, type Snowing } from './snow';
import { Tail } from './tail';
import { jointOutline, neckOutline, outline, OUTLINE_WIDTH, outlined } from './toon';
import { earRoom, garmentShape, hatShape, headWith, sleeveShape, TAIL_OUT, THICKNESS } from './wardrobe';
import { Wet } from './wet';
import { WHOLE_FROM, WholeCat, type WholePart } from './whole-cat';

export interface CatState {
  speed: number;
  grounded: boolean;
  /** Whether it flies, instead of only being in the air. */
  flies?: boolean;
  /** Which way is up from the ground, seen from the cat. Missing on top of things, which are level. */
  ground?: THREE.Vector3 | undefined;
  /** How high it is over what's below it, in metres, or null for water. */
  above?: number | null;
  /** Whether it sits on an edge, with its legs over it. */
  dangling?: boolean;
  /** Whether it's in deep water. */
  sinking?: boolean;
  /** How deep it stands or swims in the water, in metres. */
  depth?: number;
  /** Whether it stands in a puddle. */
  splashes?: boolean;
  /** Whether it rains on it, or on the roof above it. */
  rain?: 'none' | 'falls' | 'roof';
  /** Whether its floatie carries it. */
  floating?: boolean;
  /** From 0 to 1, how much it ducks to get under something. */
  ducked?: number;
  /** The server's clock in ms, which dances go by. */
  time?: number;
  /** The moment on that clock in which it is seen, in ms. Others are always seen a little late. */
  moment?: number;
  /** The way the camera looks from, in radians around y. */
  view?: number;
}

/** Room for the drawn line under whatever touches the ground. */
const GAP = OUTLINE_WIDTH + 0.001;
/** Puts the soles just off the ground. */
const STAND = GAP - SOLES;
/** How far a lying cat sinks into the ground, in metres, as something soft and heavy would. */
const SINK = 0.02;
const UP = new THREE.Vector3(0, 1, 0);
const DOWN = new THREE.Vector3(0, -1, 0);
const ONE = new THREE.Vector3(1, 1, 1);
const LEVEL = new THREE.Quaternion();
/** Anything faster than this looks like running, in m/s. */
const RUNNING = (WALK_SPEED + RUN_SPEED) / 2;
/** How long a blink lasts, in seconds, and the eyes that do it. */
const BLINK = 0.12;
/** How long until it blinks again, and so many times until that starts over. */
const BLINKS = { every: [1.5, 5.5], times: 8 } as const;
/** What it does for a moment is the same on every screen if it began within the same so many seconds. */
const MOMENT = 2;
/** Not all of them breathe at the same time: some are up to this far ahead, in seconds. */
const AHEAD = 600;
/** Whoever is in the air for longer than any jump, in seconds, falls, and gets ready to land this high up, in metres. */
const FALLS = { after: 1.1, lands: 2.5 };
const BLINKING = new Set(['open', 'wide', 'left', 'right', 'up']);
/** How long a landing presses the cat down, and how long it has to fall for that, in seconds. */
const LANDING = 0.22;
const SHORT_FALL = 0.25;
/** How long a burned tail shows on a face. */
const HURT_SECONDS = 5;
/** The longest a step of its bell may be, in seconds. */
const BELL_STEP = 1 / 60;
/** How far the bell gives way to the ground when the cat lies on it, in metres. */
const TUCK = 0.01;
/** From the middle of a paw to where it touches something, and how far an arm stretches. */
const PAW = 0.07;
const LONGEST_REACH = 0.9;
/** How far down the paw it holds something, from its middle at 0 to where it ends at 1. */
const GRIPPED = 0.7;
/** These need both arms, whatever is in its paw. */
const FREE_ARMS = new Set<Emote | null>(['cheer', 'laugh', 'dance', 'shrug', 'stretch', 'openArms']);
/** When the hearts begin to float up, in seconds, and the snoring once it's asleep. */
const HEARTS_AFTER: Partial<Record<Emote, number>> = { hug: 0.6, love: 0.3, kiss: 0.8 };
const SNORES_AFTER = 2;
/** And once it has eaten something that was just right. */
const DELICIOUS_AFTER = 1.6;
/** How far a shoulder goes along. */
const SHRUG = 0.05;
/** A head this high is easy to reach. Lower ones need some bending down. */
const EASY_REACH = 0.75;
/** How far to its own side of someone's head a cat puts its paw. 0 is right on top. */
const PAT_SIDE = 0.9;
/** How long someone still enjoys a paw on their head once it's gone, in seconds. */
const PAT_SECONDS = 0.25;
/**
 * How it turns to what has its attention, in radians: how much of the way its chest goes along, and how far at most, also
 * while it `hands` something over, and then its `head`. Its `eyes` do the rest, and what's `behind` it is too far.
 */
const ATTENTION = {
  chest: [0.3, 0.3],
  hands: [0.7, 0.75],
  head: 1,
  eyes: 0.25,
  behind: 2.5,
  up: 0.4,
  down: 0.35,
  lean: 0.07,
  /** How much of it is left while it has a stick in its mouth. */
  eating: 0.2,
} as const;
/** It can hardly wait. */
const LEANING = new Set<Feeling>(['hungry', 'hopeful']);
/** One for every way to jump. */
const JUMP_FACES: [EyesShape, MouthShape][] = [
  ['wide', 'oh'],
  ['happy', 'grin'],
  ['open', 'grin'],
  ['stars', 'laugh'],
  ['wide', 'grin'],
];

/** No more than one character gets finer or coarser pictures within so many ms. */
const DRAWS = 50;
let drawnAt = -Infinity;
/** How long someone has to be further away until their pictures get smaller, in ms: they may be back in a moment. */
const LEAVES = 20_000;

/** Joints in the order the skin counts them. */
const BONES = ['hips', 'head', 'leftArm', 'rightArm', 'leftLeg', 'rightLeg', 'chest'] as const;
const ON_CHEST = ['head', 'leftArm', 'rightArm'] as const;
const ON_HIPS = ['chest', 'leftLeg', 'rightLeg'] as const;

const [TAIL_ROOT = JOINTS.hips] = TAIL;
const NECK = new THREE.Vector3(...JOINTS.head).sub(new THREE.Vector3(...JOINTS.chest));
const SHOULDERS = {
  leftArm: new THREE.Vector3(...JOINTS.leftArm).sub(new THREE.Vector3(...JOINTS.chest)),
  rightArm: new THREE.Vector3(...JOINTS.rightArm).sub(new THREE.Vector3(...JOINTS.chest)),
};
const HEAD_OFFSET = new THREE.Vector3();

/** The shapes that are in the way of what flies, each made once: a head by whose it is and its hat, and a body by whose it is. */
const inTheWay = new Map<string, Omit<Limb, 'on'>[]>();
function once(key: string, fields: () => Field[]) {
  let made = inTheWay.get(key);
  if (!made) inTheWay.set(key, (made = fields().map((field) => ({ field, reach: reachOf(field) }))));
  return made;
}
const headInTheWay = (species: Species, hat: Hat) =>
  once(`${species} ${hat}`, () => {
    const [head, crown] = [headField(species, isCovered(hat)), headWith(hat, species)];
    return [(x, y, z) => Math.min(head(x, y, z), crown(x, y, z))];
  });
const TRUNK = ['hips', 'chest', 'leftLeg', 'rightLeg'] as const;
const bodyInTheWay = (species: Species) =>
  once(species, () => {
    const { tail, ...body } = bodyAround(species);
    return [...TRUNK.map((name) => body[name]), ...tail];
  });
/** An arm gets twice as long at most. */
const ARM_REACH = reachOf(ARM) * 2;
const RING_REACH = reachOf(swimRing);

/** Makes an arm longer, by that many times its own length. */
function stretch(arm: THREE.Bone, longer: number) {
  arm.userData.longer = longer;
  const [upper, paw] = arm.children;
  if (upper && paw) stretchJoints(upper, paw, longer);
  arm.traverse((part) => {
    if (part instanceof THREE.Mesh && part.morphTargetInfluences) part.morphTargetInfluences[0] = longer;
  });
}

/** How low a part of the cat reaches when it's placed by `matrix`. */
function lowestSpot(name: (typeof BONES)[number], { elements }: THREE.Matrix4) {
  const [, x = 0, , , , y = 0, , , , z = 0, , , , height = 0] = elements;
  let lowest = Infinity;
  for (const spot of catShapes.touching[name]) lowest = Math.min(lowest, spot.x * x + spot.y * y + spot.z * z);
  return lowest + height;
}

/** Whether a cat stands while it does this. */
/** What its face goes by: whichever side it lies on, it's the same, unless it sleeps. */
const moodOf = (emote: Emote) => (emote !== 'sleep' && isLying(emote) ? 'lie' : emote);
const emoteIsUp = (emote: Emote | null) => emote !== 'sit' && !isLying(emote);

/** Around a character in any pose. Without it that would be worked out anew for every one. */
const BOUNDS = new THREE.Sphere(new THREE.Vector3(0, 0.6, 0), 1.6);

export class Cat {
  readonly root = new Quiet();
  /** Whether a butterfly sits on its head. */
  hasGuest = false;
  /** Whose head it pats, or whom it hugs. */
  other: string | null = null;
  /** The spot in the world that it reaches for, while it pats someone. */
  readonly reachFor = new THREE.Vector3(0, EASY_REACH, 1);
  /** What it does with its fishing rod, and where its paws are for that, seen from its chest. */
  fishing: {
    phase: FishingPhase | null;
    time: number;
    /** How far the rod is out, from 0 to 1. */
    drawn: number;
    /** How much something pulls on it, up to about 1. */
    pulled: number;
    caught: Catch | null;
    paws: { left?: THREE.Vector3; right: THREE.Vector3 };
  } | null = null;
  /** What it does with food on a stick, in its right paw. */
  snacking: Snacking | null = null;
  /** What it does with a snowball. */
  snowing: Snowing | null = null;
  private pelted = new Pelted();
  /** What around it has its attention, and what it makes of that. */
  notice: Notice | null = null;
  /** Where its left paw holds a lantern or a torch, seen from its chest. */
  lamp: THREE.Vector3 | null = null;
  /** How far beside its nose what it looks at is, as far as its head goes, in radians to its left. */
  private glance = 0;
  private pawSpots = { left: new THREE.Vector3(), right: new THREE.Vector3() };
  /** From 0 to 1, how much its paws are there. */
  private holding = { left: 0, right: 0 };
  private bones = Object.fromEntries(BONES.map((name) => [name, new THREE.Bone()])) as Record<
    (typeof BONES)[number],
    THREE.Bone
  >;
  private tail = new Tail();
  private tailTakes = new TailTakes();
  /** Where it was a moment ago, for the tail to trail behind. */
  private before = { yaw: 0, height: 0 };
  /** How fast it turns, in radians a second. */
  private turning = 0;
  private skeleton: THREE.Skeleton;
  private paint: CatPaint;
  /** Its body and the line around it. */
  private skins: THREE.SkinnedMesh[] = [];
  private head: Head;
  /** How its head was turned a moment ago, for the ears to trail behind. */
  private headBefore = { tilt: 0, nod: 0 };
  /** The face it makes, without blinking or talking. */
  private face: [EyesShape, MouthShape] = ['open', 'smile'];
  private species: Species | null = null;
  private neckwear = new THREE.Bone();
  private hat = new THREE.Group();
  private hatFabric = new Fabric('hat');
  private glasses = new THREE.Group();
  private glassesFabric = new Fabric('hat');
  private clothesFabric = new Fabric('body', 'sleeve');
  /** All of it at once, for when it's further away. */
  private whole: WholeCat | null = null;
  /** Halfway between its hips and its head, seen from its root. */
  private middle = new THREE.Vector3();
  /** Its clothes and the line around them, on the same joints as its body. */
  private garment: THREE.SkinnedMesh[] = [];
  private arms: Partial<Record<'leftArm' | 'rightArm', THREE.Mesh>> = {};
  private sleeves = { leftArm: new THREE.Group(), rightArm: new THREE.Group() };
  /** What it looks like now. */
  private wears: Look | null = null;
  /** How far its clothes keep the bell from its chest, in metres. */
  private padding = 0;
  /** How its head ends, with a hat on. */
  private crown = headWith('none', 'cat');
  /** For what flies around it, and none until it has a look. */
  figure: Figure | null = null;
  private floatie = new Floatie('#fff');
  hasFloatie = false;
  private triesFloatie = false;
  private bell = new THREE.Bone();
  /** How far the bell hangs to the side and to the front, and how fast that changes. */
  private swing = { x: 0, z: 0, speedX: 0, speedZ: 0 };
  private matrix = new THREE.Matrix4();
  private still = new THREE.Matrix4();
  private stillChest = new THREE.Matrix4();
  private angles = new THREE.Euler();
  private up = new THREE.Vector3();
  private shrug = new THREE.Vector3();
  private slope = new THREE.Quaternion();
  private shadowSlope = new THREE.Quaternion();
  private planted = new THREE.Quaternion();

  private joints: Joints = { ...REST };
  /** Who it is, which decides what it does when. */
  private seed = Math.floor(Math.random() * AHEAD);
  /** Goes on in the same way on every screen, in seconds. */
  time = this.seed;
  private stride = 0;
  private feet = new Footfalls();
  /** Whether it hops along on both feet at once. */
  feetTogether = false;
  private blinks = new Rounds(
    Array.from({ length: BLINKS.times }, () => BLINK),
    BLINKS.every,
  );
  private expressions = new Expressions();
  private beat: Beat = this.expressions.at('idle', this.seed, this.time);
  /** What it's up to, since when in seconds, and a number for this time. */
  private mood: { name: Mood; time: number; seed: number; about?: number } = { name: 'idle', time: 0, seed: 0 };
  /** How many times it did what it does now, as far as everyone who sees it knows. */
  count = 0;
  private takes = new Takes();
  private choreography: Choreography | null = null;
  private tailFire = new TailFire();
  private contactShadow = new ContactShadow();
  /** Seconds since it last burned itself. */
  private hurt = Infinity;
  /** Seconds since there was a paw on its head. */
  private patted = Infinity;
  /** The same for one that is on its way, and where that comes from. */
  private offered = Infinity;
  private pattedFrom = 0;
  private hearts = new Floating('heart');
  private snores = new Floating('snore');
  private talking = 0;
  /** Seconds it has been in deep water. */
  private under = 0;
  private wet = new Wet(() => chanceOf(this.seed, this.now));
  private emote: Emote | null = null;
  private emoteTime = 0;
  /** When a hug began, so that both squeeze at the same time. */
  private hug: Dance | null = null;
  /** What it does now, and in which way. */
  private doing: { action: Action; way: string } = { action: 'idle', way: '' };
  /** How it gets there from what it did before. */
  private change: Change | null = null;
  /** Seconds it has been in the air, and since it landed from a real jump. */
  private airborne = 0;
  private wings = new Wings();
  /** How fast it goes up, in metres a second. */
  private rising = 0;
  /** When it jumped, as a number for that jump. */
  private jumped = 0;
  /** Its speed of a moment ago, in m/s. */
  private usualSpeed = 0;
  private landed = Infinity;
  /** Seconds since the look last changed, for a little bounce. */
  private bounce = 10;
  /** How fine its pictures are. */
  private fineness: number;
  private isFine: boolean;
  /** When it was last close enough to need them that fine. */
  private closeAt = 0;
  /** How many details it's drawn with, and whether all of its shapes have them yet. */
  private detail = { level: 0, isDone: true, isWhole: true };

  /**
   * `fineness` is how fine its pictures are until it's known how far away it is: see `finenessAt`. At 1, they always
   * stay like that, as for the player's own character.
   */
  constructor(look: Look, fineness = 1) {
    this.fineness = fineness;
    this.isFine = fineness === 1;
    this.paint = new CatPaint(fineness);
    this.head = new Head(this.paint.head);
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
    this.root.add(bones.hips, this.contactShadow.mesh, this.hearts.root, this.snores.root);
    this.root.updateMatrixWorld(true);
    this.skeleton = new THREE.Skeleton([...BONES.map((name) => bones[name]), ...tail.bones]);

    const onBones = (material: THREE.Material | undefined) => {
      const skin = new THREE.SkinnedMesh(catShapes.body(look.species), material);
      skin.bind(this.skeleton, new THREE.Matrix4());
      skin.receiveShadow = material !== jointOutline;
      if (skin.receiveShadow) castShadows(skin);
      skin.boundingSphere = BOUNDS;
      this.root.add(skin);
      return skin;
    };
    this.skins = [this.paint.body, jointOutline].map(onBones);
    this.garment = [this.clothesFabric.materials.body, jointOutline].map(onBones);
    for (const name of ['leftArm', 'rightArm'] as const) {
      // The first two are for its paw to get further away
      this.arms[name] = outlined(catShapes[name], this.paint.arm, outline);
      bones[name].add(new THREE.Bone(), new THREE.Bone(), this.arms[name], this.sleeves[name]);
    }
    bones.head.add(this.head.root, this.hat, this.glasses, this.pelted.root);
    this.neckwear.position.set(0, -JOINTS.chest[1], 0);
    bones.chest.add(this.neckwear);
    this.bell.position.set(...BELL);
    this.bell.add(outlined(catShapes.bell, this.paint.bell, outline));

    this.floatie.wear(bones.hips, JOINTS.hips[1]);
    this.floatie.root.visible = false;
    this.setLook(look);
    this.bounce = 10;
    this.updateFace({ grounded: true, speed: 0 }, 0);
    this.apply();
  }

  private become({ species, hat }: Look) {
    const covered = isCovered(hat);
    if (species !== this.species || covered !== this.head.underHat) {
      this.head.become(species, covered);
      this.startWhole();
    }
    this.head.underHat = covered;
    if (species === this.species) return;
    this.species = species;
    for (const skin of this.skins) skin.geometry = catShapes.body(species);
    const { line, end } = tailOf(species);
    this.tail.short = !line;
    const bone = this.tail.bones[end.bone];
    if (bone) this.tailFire.moveTo(bone, end.spot);
  }

  setLook(look: Look) {
    this.root.rests = false;
    this.become(look);
    this.paint.setLook(look);
    this.floatie.setColor(colorOf(CLOTH_PAINTS, look.floatie));
    this.neckwear.clear();
    if (look.neck !== 'none') {
      this.neckwear.add(outlined(catShapes.neckwear(look.neck), this.paint.cloth, neckOutline));
      if (look.neck === 'collar') this.neckwear.add(this.bell);
    }
    this.dress(look);
    this.figure = this.makeFigure(look);
    this.updateFace({ grounded: true, speed: 0 }, 0);
    this.bounce = 0;
    this.swing.speedZ += 4;
    // What's new has all of them, and the rest doesn't
    this.detail = { level: 0, isDone: false, isWhole: false };
    this.wears = look;
    this.whole?.forget();
    this.showWhole(false);
  }

  /** All of it that's thick enough to be in the way. */
  private makeFigure({ species, hat }: Look) {
    const { bones, floatie } = this;
    const all = [bones.head, ...TRUNK.map((name) => bones[name]), ...this.tail.bones];
    const limbs = [...headInTheWay(species, hat), ...bodyInTheWay(species)].flatMap((shape, i) => {
      const on = all[i];
      return on ? [{ on, ...shape }] : [];
    });
    const arms = [bones.leftArm, bones.rightArm].map((on): Limb => {
      return { on, field: (x, y, z) => ARM(x, y / (1 + (on.userData.longer ?? 0)), z), reach: ARM_REACH };
    });
    const ring: Limb = {
      on: floatie.root,
      field: (x, y, z) => (floatie.root.visible ? swimRing(x, y, z) : Infinity),
      reach: RING_REACH,
    };
    return new Figure(bones.hips, bones.head, [...limbs, ...arms, ring]);
  }

  /** Leaves out what can't be seen from this far away, in metres. */
  setDistance(distance: number, crowded: boolean) {
    const { hips, chest, head } = this.bones;
    const toHead = this.middle.copy(head.position).applyQuaternion(chest.quaternion).add(chest.position);
    toHead.applyQuaternion(hips.quaternion).multiplyScalar(0.5).add(hips.position);
    const { detail } = this;
    const level = levelAt(seenFrom(distance), detail.level, crowded);
    this.drawFor(distance);
    if (level === detail.level && detail.isDone && detail.isWhole) return;
    const isDone = (level === detail.level && detail.isDone) || setDetail(this.root, level);
    this.detail = { level, isDone, isWhole: level < WHOLE_FROM || this.join(level) };
    this.showWhole(level >= WHOLE_FROM && this.whole?.isThere === true);
  }

  /** Has its pictures be as fine as they need to be. That takes a moment, so they take turns. */
  private drawFor(distance: number) {
    if (this.isFine) return;
    const fineness = finenessAt(distance);
    const now = performance.now();
    if (fineness >= this.fineness) this.closeAt = now;
    if (fineness === this.fineness || (fineness < this.fineness && now - this.closeAt < LEAVES)) return;
    if (now - drawnAt < DRAWS) return;
    drawnAt = now;
    this.fineness = fineness;
    this.paint.setFineness(fineness);
  }

  /** Shows either all of it at once, or every part. */
  private showWhole(on: boolean) {
    const { whole, skins, garment, arms, sleeves, head, hat, glasses, neckwear, wears } = this;
    if (whole) whole.root.visible = on;
    const parts = [...skins, ...Object.values(arms), ...Object.values(sleeves), head.root, hat, glasses, neckwear];
    for (const part of parts) part.visible = !on;
    for (const part of garment) part.visible = !on && wears?.clothes !== 'none';
  }

  /** Puts it together for a level of detail. Whether that's done. */
  private join(level: number) {
    const { whole, wears } = this;
    if (!whole || !wears) return false;
    const { species, hat, glasses, clothes, neck } = wears;
    const look = [species, isCovered(hat), hat, glasses, clothes, neck].join(' ');
    return whole.show(look, () => this.parts(wears), level, hasLines(level));
  }

  /** What there is of it. */
  private parts({ species, hat, glasses, clothes, neck }: Look): WholePart[] {
    const body = this.skeleton.bones.map((_, i) => i);
    const { ears, ...at } = this.slots;
    const onArm = (slot: number) => (_x: number, y: number) => slot + stretchJoint(y);
    const sleeve = clothes === 'none' ? null : sleeveShape(clothes);
    return [
      { piece: 'body', shape: catShapes.body(species), joints: body },
      { piece: 'head', shape: catShapes.head(species, isCovered(hat)), joints: [at.head, ...ears] },
      ...(['leftArm', 'rightArm'] as const).flatMap((name): WholePart[] => [
        { piece: 'arm', shape: catShapes[name], joints: onArm(at[name]) },
        ...(sleeve ? [{ piece: 'sleeve', shape: sleeve, joints: onArm(at[name]) } as const] : []),
      ]),
      ...(clothes === 'none' ? [] : [{ piece: 'clothes', shape: garmentShape(clothes), joints: body } as const]),
      ...(hat === 'none' ? [] : [{ piece: 'hat', shape: hatShape(hat, species), joints: at.head } as const]),
      ...(glasses === 'none'
        ? []
        : [{ piece: 'glasses', shape: glassesShape(glasses, species), joints: at.head } as const]),
      ...(neck === 'none'
        ? []
        : [{ piece: 'neckwear', shape: catShapes.neckwear(neck), joints: at.neckwear } as const]),
      ...(neck === 'collar' ? [{ piece: 'bell', shape: catShapes.bell, joints: at.bell } as const] : []),
    ];
  }

  /** Which joint of the whole is which, after those of its body. */
  private get slots() {
    const from = this.skeleton.bones.length;
    const [head, neckwear, bell, leftArm, rightArm, firstEar] = [
      from,
      from + 1,
      from + 2,
      from + 3,
      from + 6,
      from + 9,
    ];
    return { head, neckwear, bell, leftArm, rightArm, ears: this.head.rests.slice(1).map((_, i) => firstEar + i) };
  }

  /** Has the whole go by the joints there are now. */
  private startWhole() {
    this.whole?.dispose();
    const { bones, skeleton, neckwear, bell, paint, hatFabric, glassesFabric, clothesFabric } = this;
    const here = new THREE.Matrix4();
    const [skull, ...ears] = this.head.rests;
    if (!skull) return;
    const arms = [bones.leftArm, bones.rightArm].flatMap((arm) => [arm, ...arm.children.slice(0, 2)] as THREE.Bone[]);
    const rests = [
      ...skeleton.bones.map((bone, i) => [bone, skeleton.boneInverses[i] ?? here] as const),
      skull,
      ...[neckwear, bell, ...arms].map((bone) => [bone, here] as const),
      ...ears,
    ];
    this.whole = new WholeCat(
      paint,
      { hat: hatFabric, glasses: glassesFabric, clothes: clothesFabric },
      rests,
      this.slots.head,
      this.middle,
    );
    this.root.add(this.whole.root);
  }

  private dress(look: Look) {
    this.padding = THICKNESS[look.clothes];
    const { hat, hatFabric, glasses, glassesFabric, clothesFabric, sleeves } = this;
    hatFabric.set(look.hatColor, look.hatPattern, look.hatMark);
    glassesFabric.set(look.glassesColor, 'plain', look.glassesColor);
    clothesFabric.set(look.clothesColor, look.clothesPattern, look.clothesMark);
    this.crown = headWith(look.hat, look.species);
    this.head.fit(earRoom(look.hat, look.species));
    this.tail.bones[0]?.position.setZ(TAIL_ROOT[2] - JOINTS.hips[2] - TAIL_OUT[look.clothes]);
    hat.clear();
    if (look.hat !== 'none' && hatFabric.materials.hat) {
      hat.add(outlined(hatShape(look.hat, look.species), hatFabric.materials.hat, outline));
    }
    glasses.clear();
    if (look.glasses !== 'none' && glassesFabric.materials.hat) {
      glasses.add(outlined(glassesShape(look.glasses, look.species), glassesFabric.materials.hat, outline));
    }
    for (const part of this.garment) {
      part.visible = look.clothes !== 'none';
      if (look.clothes !== 'none') part.geometry = garmentShape(look.clothes);
    }
    const sleeve = look.clothes === 'none' ? null : sleeveShape(look.clothes);
    for (const arm of [sleeves.leftArm, sleeves.rightArm]) {
      arm.clear();
      if (sleeve && clothesFabric.materials.sleeve) arm.add(outlined(sleeve, clothesFabric.materials.sleeve, outline));
    }
  }

  /** Where something in its left paw is, in the world. */
  leftPaw(spot: THREE.Vector3) {
    const { leftArm } = this.bones;
    const longer: number = leftArm.userData.longer ?? 0;
    return leftArm.localToWorld(spot.set(0, -ARM_LENGTH * (1 + longer) - PAW * GRIPPED, 0));
  }

  /** Where its head ends in a direction from its middle, in the world. */
  surfaceOfHead(way: THREE.Vector3, spot: THREE.Vector3) {
    return this.bones.head.localToWorld(spot.copy(onHead(way)));
  }

  /** For what it holds. */
  get chest(): THREE.Object3D {
    return this.bones.chest;
  }

  /** Where one of its joints is in the world, as of the last picture. */
  joint(name: 'head' | 'hips') {
    return this.bones[name].matrixWorld;
  }

  /** How much higher it is than a cat, in metres. */
  get taller() {
    return this.wears ? tallerWith(this.wears.species, this.wears.hat) : 0;
  }

  get currentEmote() {
    return this.emote;
  }

  /** Puts on its floatie or takes it off, with a little bounce. */
  setFloatie(on: boolean) {
    this.hasFloatie = on;
    this.showFloatie();
  }

  /** Shows the floatie it would get, without it carrying anyone. */
  tryFloatie(on: boolean) {
    this.triesFloatie = on;
    this.showFloatie();
  }

  private showFloatie() {
    const { root } = this.floatie;
    const shown = this.hasFloatie || this.triesFloatie;
    if (shown === root.visible) return;
    root.visible = shown;
    this.bounce = 0;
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
    return head.localToWorld(onHead(up, this.crown));
  }

  /** A spot on top of its head, a little to the side that `from` is on. */
  headSpot(from: THREE.Vector3) {
    const { head } = this.bones;
    const middle = head.getWorldPosition(new THREE.Vector3());
    const way = from.clone().sub(middle).setY(0).normalize().multiplyScalar(PAT_SIDE).add(UP).normalize();
    return head.localToWorld(onHead(way.applyQuaternion(head.getWorldQuaternion(this.planted).invert()), this.crown));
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

  /** `count` is how many times it did that, for it to look the same on every screen. */
  play(emote: Emote, dance: Dance | null = null, other: string | null = null, count = this.now) {
    this.emote = emote;
    this.other = other;
    this.choreography = emote === 'dance' && dance ? new Choreography(dance) : null;
    this.hug = emote === 'hug' ? dance : null;
    this.hurt = Infinity;
    this.emoteTime = 0;
    this.count = count;
    // Those who dance together still each have a face of their own
    this.feel(moodOf(emote), seedOf(this.seed, dance?.seed ?? count));
  }

  /** Someone sat down in the campfire. */
  burn() {
    if (this.hurt > 0.3) this.feel('hurt');
    this.hurt = 0;
    this.tailFire.light();
    this.wet.dry();
  }

  /** A snowball hits it, coming from `from`. */
  pelt(from: THREE.Vector3) {
    this.pelted.hit(this.wayTo(from), chanceOf(this.seed, this.now));
  }

  /** Whether there's snow on its head. */
  get isPelted() {
    return this.pelted.isOn;
  }

  /** Hears when the snow flies off its head again. */
  onSnowOff: () => void = () => {};

  /** Someone at `from` reaches for its head, and `touches` it. */
  pat(from: THREE.Vector3, touches: boolean) {
    this.offered = 0;
    if (touches) this.patted = 0;
    this.pattedFrom = this.wayTo(from);
  }

  /** Whether it bows down for a pat, which every other emote waits for. */
  private get bows() {
    return this.offered < PAT_SECONDS && !isTouch(this.emote);
  }

  /** Who it is, for it to do the same on every screen. */
  setWho(id: string) {
    this.seed = seedOf(id);
  }

  /** The moment it is, for what begins now to be the same on every screen. */
  private get now() {
    return Math.floor(this.time / MOMENT);
  }

  /** Starts on a mood, also when it's the one it is in already. */
  private feel(name: Mood, seed = seedOf(this.seed, name, this.now)) {
    this.mood = { name, time: 0, seed };
  }

  /** What it does in the air. */
  private inTheAir({ flies = false, above }: CatState) {
    if (flies) return this.wings.action;
    // Feet first in the end
    return this.airborne > FALLS.after && (above ?? 0) > FALLS.lands ? 'fall' : 'jump';
  }

  /** The way to a spot in the world, in radians to its left. */
  wayTo({ x, z }: THREE.Vector3) {
    const { position, rotation } = this.root;
    return turn(rotation.y, Math.atan2(x - position.x, z - position.z));
  }

  /** Whether its tail is on fire. */
  get isBurning() {
    return this.tailFire.burning;
  }

  get isPatted() {
    return this.patted < PAT_SECONDS;
  }

  /** Seconds it has been in deep water, or null if it isn't. */
  get sinking() {
    return this.under || null;
  }

  /** How hard it shakes the water out of its fur, up to 1. */
  get shaking() {
    return this.shakes ? this.wet.shaking : 0;
  }

  /** Whether it has the time for that. What's more than its feet, it can do while it sits. */
  private get shakes() {
    return !this.emote || (this.emote === 'sit' && this.wet.soaked !== 'feet');
  }

  /** What's still dripping of it. */
  get soaked() {
    return this.wet.isDripping ? this.wet.soaked : null;
  }

  /** Whether its paw is where it reaches for. */
  get isPatting() {
    return this.emote === 'pat' && Math.max(this.joints.leftReach, this.joints.rightReach) > 0.6;
  }

  /** How it pats someone, and how often its paw came down by now. */
  get pats() {
    return this.isPatting ? patsUntil(this.takes.style, this.emoteTime) : null;
  }

  /** How often a paw pulled through the water by now, while its floatie carries it, or beat the water without one. */
  get strokes() {
    return this.sinking === null ? strokesUntil(this.time) : beatsUntil(this.sinking);
  }

  /** How many steps it has taken. */
  get steps() {
    return this.feet.count;
  }

  /** How long it has been doing what it does, in seconds. */
  get emoteSeconds() {
    return this.emoteTime;
  }

  /** Ends an emote that would otherwise go on, as sitting does, or that keeps it in its place. */
  stopLooping() {
    if (isLasting(this.emote) || isTouch(this.emote)) this.emote = null;
  }

  update(state: CatState, seconds: number) {
    this.time = state.moment === undefined ? this.time + seconds : state.moment / 1000 + (this.seed % AHEAD);
    this.emoteTime += seconds;
    const together = this.dance ?? (this.emote === 'hug' ? this.hug : null);
    if (together && state.time !== undefined) this.emoteTime = Math.max(0, (state.time - together.since) / 1000);
    this.bounce += seconds;
    if (this.pelted.update(onHead(UP, this.crown), seconds)) this.onSnowOff();
    this.hurt += seconds;
    this.patted += seconds;
    this.offered += seconds;
    this.landed += seconds;
    // It starts over on the ground, not in the air
    this.under = state.sinking ? this.under + seconds : 0;
    this.wet.update(state.depth ?? 0, state.grounded, !state.grounded || state.speed > 0.1, seconds);
    const lands = state.grounded && this.airborne > SHORT_FALL;
    this.wet.puddle(state.splashes ?? false, lands, seconds);
    this.wet.weather(state.rain ?? 'none', state.grounded && (!this.emote || this.emote === 'sit'), seconds);
    this.usualSpeed += (state.speed - this.usualSpeed) * (1 - Math.exp(-6 * seconds));
    if (lands) this.landed = 0;
    if (state.flies) this.wings.update(state.speed, this.rising, this.turning, seconds);
    else this.wings.rest();
    // Whoever stops flying hasn't jumped, but falls from there
    if (state.grounded) this.airborne = 0;
    else if (state.flies) this.airborne = FALLS.after;
    else {
      // One jump looks the same until the landing
      if (!this.airborne) this.jumped = this.now;
      this.airborne += seconds;
    }
    const length = this.emote && EMOTE_SECONDS[this.emote];
    if (length && this.emoteTime > length) this.emote = null;

    const emote = this.emote && moodOf(this.emote);
    const still = state.grounded && state.speed <= 0.1;
    const calm = !this.emote || this.emote === 'sit' || isLying(this.emote);
    const usual = this.hasGuest && still && calm ? 'guest' : (emote ?? (state.speed > 0.1 ? 'walk' : 'idle'));
    const own = calm && this.notice && state.grounded ? this.notice.feeling : usual;
    const mood = this.hurt < HURT_SECONDS ? 'hurt' : this.isPatted && usual !== 'hug' ? 'patted' : own;
    const notice = mood === this.notice?.feeling ? this.notice : null;
    if (mood !== this.mood.name || this.mood.about !== notice?.about) {
      const about = notice?.about ?? (mood === this.emote ? together?.seed : undefined);
      this.feel(mood, about === undefined ? undefined : seedOf(this.seed, about));
      this.mood.about = notice?.about;
    } else this.mood.time += seconds;
    // What they look at, and what they do together, began at the same moment for everyone, also for those who came later
    if (notice) this.mood.time = notice.time;
    else if (mood === this.emote && together) this.mood.time = this.emoteTime;
    this.beat = isOngoing(mood)
      ? this.expressions.at(mood, this.seed, this.time)
      : this.expressions.at(mood, this.mood.seed, this.mood.time);
    this.glance = 0;
    const target = this.pose(state, seconds);
    // Changes are smooth by themselves
    const blend = 1 - Math.exp((this.shaking > 0 || this.pelted.shaking > 0 ? -90 : this.change ? -30 : -14) * seconds);
    // Looking around is calmer than everything else
    const slowBlend = 1 - Math.exp(-6 * seconds);
    for (const key of Object.keys(target) as (keyof Joints)[]) {
      const slow = key.startsWith('look') && !this.change;
      this.joints[key] += (target[key] - this.joints[key]) * (slow ? slowBlend : blend);
    }
    this.apply();
    this.settle(state.ground ?? UP);
    this.reach(this.bones.leftArm, this.joints.leftReach);
    this.reach(this.bones.rightArm, this.joints.rightReach);
    this.hold(seconds);
    this.contactShadow.show(
      state.ground ? this.joints.rest : 0,
      this.joints.lean,
      this.shadowSlope.setFromUnitVectors(UP, state.ground ?? UP),
      state.above ?? null,
    );
    this.swingTail(state, seconds);
    const from = () => this.root.worldToLocal(this.headTop());
    const toCamera = (state.view ?? 0) - this.root.rotation.y;
    const heartsAfter = this.emote && HEARTS_AFTER[this.emote];
    const { snacking } = this;
    const isDelicious = snacking?.phase === 'eat' && snacking.stage === 'golden' && snacking.time > DELICIOUS_AFTER;
    const loved = this.isPatted || isDelicious || (typeof heartsAfter === 'number' && this.emoteTime > heartsAfter);
    this.hearts.update(loved, from, toCamera, seconds);
    this.snores.update(this.emote === 'sleep' && this.emoteTime > SNORES_AFTER, from, toCamera, seconds);
    this.swingBell(state, seconds);
    this.updateFace(state, seconds);
    this.figure?.move();
  }

  private pose(state: CatState, seconds: number): Joints {
    const { speed, grounded, dangling = false, sinking = false, floating = false, view = 0 } = state;
    const { turn = 0, tilt = 0, nod = 0 } = this.beat;
    const pose = { ...REST, lookTurn: turn, lookTilt: tilt, lookNod: nod };
    pose.squash = Math.sin(this.time * 2.2) * 0.012;

    const walking = grounded && speed > 0.1;
    const gait = speed > RUNNING ? 'run' : 'walk';
    // Dancing and waving wait for a pat, and go on after it
    const still = grounded && !walking;
    const waits = this.bows && still && emoteIsUp(this.emote);
    const emote = waits ? null : this.emote;
    const action = emote ?? (walking ? gait : grounded ? 'idle' : this.inTheAir(state));
    const { style, side: usualSide } =
      action === 'dance' && this.choreography
        ? this.choreography.at(this.emoteTime)
        : action === 'hug' && this.hug
          ? { style: this.hug.seed % POSES.hug.length, side: 1 }
          : this.takes.update(action, this.seed, this.time, emote ? this.count : this.jumped);
    // Waves with the paw that's free
    const side = action === 'pat' ? this.patSide : action === 'wave' && this.lamp ? 1 : usualSide;
    const { time } = this;
    if (isLying(emote)) pose.tailRoll = Math.sin(time * 1.7) * 0.16;
    // Emotes move the tail themselves, and those who dance together do so in sync
    else if (!walking && (!emote || emote === 'sit')) this.tailTakes.update(this.tailMood(), pose, this.seed, time);
    if (this.hurt < HURT_SECONDS) pose.tailPuff = 1 - this.hurt / HURT_SECONDS;
    // Whatever it does, that fire has to go out
    if (this.tailFire.burning) pose.tailShake = 0.26;
    else if (this.hurt < HURT_SECONDS) pose.tailShake = 0.08;
    if (walking) {
      this.stride += seconds * (5 + speed * 1.7);
      const effort = Math.min(1, speed / RUN_SPEED);
      this.tailTakes.update(gait, pose, this.seed, time, this.stride, effort);
      POSES[gait][style]?.(pose, this.stride, effort);
      this.feet.update(pose.hop);
      this.feetTogether = pose.leftLeg === pose.rightLeg;
    } else {
      // Every stop makes the next walk start with either foot
      this.stride = side > 0 ? 0 : Math.PI;
      if (!emote) POSES[action][style]?.(pose, time, 0);
    }
    if (emote) perform(POSES[emote][style], pose, this.emoteTime);
    if (emote === 'sit' && dangling) dangle(pose, time);
    if (emote === 'pat') {
      // Down to those who sit or lie
      const down = THREE.MathUtils.clamp(EASY_REACH - (this.reachFor.y - this.root.position.y), 0, 0.5);
      pose.sway += down * 0.9 * pose.rightReach;
      pose.chestSway += down * 1.1 * pose.rightReach;
      pose.tilt += down * 0.6 * pose.rightReach;
    }
    if (!emote && still) shuffle(pose, time, THREE.MathUtils.clamp(Math.abs(this.turning) / 2 - 0.2, 0, 1));
    // Into it to get going, and back to stop
    if (!emote && grounded) pose.lean += THREE.MathUtils.clamp((speed - this.usualSpeed) * 0.05, -0.24, 0.12);
    if (this.hurt < BURN_SECONDS) flail(pose, time, grounded && !walking);
    if (this.floatie.root.visible) armsOverRing(pose, floating && !emote ? time : null, speed);
    if (floating && emote !== 'sit') swim(pose, time, speed);
    if (sinking) struggle(pose, this.under);
    if (this.wet.isDripping && this.shakes) this.wet.shakeOff(pose, !still || emote === 'sit');
    if (this.fishing) {
      const { phase, time: since, drawn, pulled } = this.fishing;
      fish(pose, phase, { time: since, drawn, pulled }, still && !emote && !floating);
    }
    if (this.snacking) snack(pose, this.snacking, still && !emote && !floating);
    if (this.snowing) playInSnow(pose, this.snowing, still && !emote && !floating);
    this.pelted.flinch(pose, still && !isLying(emote));
    const seen = side > 0 || walking ? pose : mirrored(pose);
    if (this.lamp && FREE_ARMS.has(emote)) armOut(seen);
    if (this.beat.scratch && !isLying(emote)) scratch(seen, time);
    // Cheek to cheek, with their faces to whoever is looking
    if (emote === 'hug') seen.lookTurn = THREE.MathUtils.clamp(Math.sin(view - this.root.rotation.y) * 2, -1, 1) * 0.6;
    if (this.notice && grounded && (!emote || emote === 'sit')) this.attend(seen, this.notice, still);
    if (this.bows && still) enjoy(seen, time, this.pattedFrom);
    if (state.flies && !emote) this.wings.steer(seen);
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

  /** Turns to what has its attention, as far as what it does allows, and is happy with whom it's about. */
  private attend(pose: Joints, { at, feeling, joy, time }: Notice, still: boolean) {
    const phase = this.snacking?.phase;
    const hands = phase === 'give' || phase === 'get';
    const eats = phase === 'eat' && (this.snacking?.time ?? 0) < DONE;
    const way = this.wayTo(at);
    if (Math.abs(way) < ATTENTION.behind) {
      // Whoever has something in its paws only turns its head
      const free = still && ((!this.snacking && !this.fishing) || hands);
      const [share, most] = hands ? ATTENTION.hands : ATTENTION.chest;
      const body = free ? THREE.MathUtils.clamp(way * share, -most, most) : 0;
      const { head } = ATTENTION;
      const left = way - body - pose.twist - pose.chestTwist;
      const turned = THREE.MathUtils.clamp(left, -head, head);
      const eyes = this.up.setFromMatrixPosition(this.bones.head.matrixWorld);
      const down = Math.atan2(eyes.y - at.y, Math.hypot(at.x - eyes.x, at.z - eyes.z));
      const much = eats ? ATTENTION.eating : 1;
      pose.chestTwist += body;
      pose.lookTurn += (turned - pose.lookTurn) * much;
      pose.lookNod += (THREE.MathUtils.clamp(down, -ATTENTION.up, ATTENTION.down) - pose.lookNod) * much;
      this.glance = left - turned;
    }
    if (still && LEANING.has(feeling)) pose.chestLean += ATTENTION.lean;
    const pawsFree = !this.snacking && !this.fishing && !this.lamp;
    if (joy && still && !eats) rejoice(pose, time, joy, { standing: pose.rest === 0, claps: pawsFree });
  }

  /** 1 if whoever it pats is on its right, and -1 on its left. */
  private get patSide() {
    return this.wayTo(this.reachFor) > 0 ? -1 : 1;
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
    bones.head.rotation.set(
      joints.nod + joints.lookNod,
      joints.headTurn + joints.lookTurn,
      joints.tilt + joints.lookTilt,
    );
    bones.leftArm.rotation.set(joints.leftArmSwing, 0, joints.leftArm);
    bones.rightArm.rotation.set(joints.rightArmSwing, 0, -joints.rightArm);
    bones.leftArm.position.copy(SHOULDERS.leftArm);
    bones.rightArm.position.copy(SHOULDERS.rightArm);
    stretch(bones.leftArm, joints.stretch);
    stretch(bones.rightArm, joints.stretch);
    this.placeLeg(bones.leftLeg, 1, joints.leftLeg);
    this.placeLeg(bones.rightLeg, -1, joints.rightLeg);
    this.bell.position.z = BELL[2] + this.padding - joints.bellTuck * TUCK;
  }

  /** Brings a paw to the spot the cat reaches for, or as close as it gets. */
  private reach(arm: THREE.Bone, amount: number) {
    if (amount < 0.01) return;
    const { yaw, spot } = { yaw: this.root.rotation.y, spot: this.up.copy(this.reachFor) };
    const { reachSide, reachUp } = this.joints;
    spot.x += Math.cos(yaw) * reachSide;
    spot.z -= Math.sin(yaw) * reachSide;
    spot.y += reachUp;
    this.bones.chest.updateWorldMatrix(true, false);
    this.putPaw(arm, amount, this.bones.chest.worldToLocal(spot));
  }

  /** Its paws on what it holds. */
  private hold(seconds: number) {
    const { holding, pawSpots, bones } = this;
    for (const side of ['left', 'right'] as const) {
      const lamp = side === 'left' && !FREE_ARMS.has(this.emote) ? this.lamp : null;
      const spot =
        this.fishing?.paws[side] ?? this.snacking?.paws[side] ?? this.snowing?.paws[side] ?? lamp ?? undefined;
      holding[side] += (Number(spot !== undefined) - holding[side]) * (1 - Math.exp(-14 * seconds));
      if (spot) pawSpots[side].lerp(spot, holding[side] < 0.05 ? 1 : 1 - Math.exp(-24 * seconds));
      if (holding[side] > 0.01) this.putPaw(bones[`${side}Arm`], holding[side], this.up.copy(pawSpots[side]));
    }
  }

  /** Brings a paw to a spot, seen from the chest. */
  private putPaw(arm: THREE.Bone, amount: number, spot: THREE.Vector3) {
    spot.sub(arm.position);
    // The arm's joint goes along a little, and is put back by the next pose
    arm.position.addScaledVector(this.shrug.copy(spot).normalize(), SHRUG * amount);
    spot.addScaledVector(this.shrug, -SHRUG * amount);
    const longer = THREE.MathUtils.clamp((spot.length() - PAW) / ARM_LENGTH - 1, 0, LONGEST_REACH);
    arm.quaternion.slerp(this.planted.setFromUnitVectors(DOWN, spot.normalize()), amount);
    stretch(arm, longer * amount);
  }

  /** What one paw holds goes to the other. */
  passPaw(from: 'left' | 'right', to: 'left' | 'right') {
    if (from === to) return;
    this.pawSpots[to].copy(this.pawSpots[from]);
  }

  /** Moves a spot, seen from the chest, to where one of its paws gets on the way there, if it's too far away. */
  withinReach(side: 'left' | 'right', spot: THREE.Vector3) {
    const { position } = this.bones[`${side}Arm`];
    const reach = ARM_LENGTH * (1 + LONGEST_REACH) + PAW + SHRUG;
    return spot.sub(position).clampLength(0, reach).add(position);
  }

  /** While it stands, the feet stay where they are and the hips move over them. */
  private placeLeg(leg: THREE.Bone, side: number, swing: number) {
    const { joints, planted } = this;
    const { hips } = this.bones;
    const planting = 1 - Math.max(joints.rest, joints.loose);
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
    for (const name of ['leftArm', 'rightArm'] as const) {
      bones[name].updateMatrix();
      lowest = Math.min(lowest, lowestSpot(name, matrix.multiplyMatrices(trunk, bones[name].matrix)));
    }
    let legs = lowest;
    for (const name of ['leftLeg', 'rightLeg'] as const) {
      bones[name].updateMatrix();
      legs = Math.min(legs, lowestSpot(name, matrix.multiplyMatrices(body, bones[name].matrix)));
    }
    // Over an edge there's nothing below them
    lowest = THREE.MathUtils.lerp(legs, lowest, joints.dangle);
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

  /** The tail and the ears trail behind when the cat turns, jumps or falls. */
  private swingTail({ speed, sinking = false, ducked = 0 }: CatState, seconds: number) {
    const { before, joints, root } = this;
    const yaw = root.rotation.y + joints.twist;
    const height = root.position.y + joints.hop;
    const push = seconds
      ? { turning: turn(before.yaw, yaw) / seconds, rising: (height - before.height) / seconds }
      : { turning: 0, rising: 0 };
    this.before = { yaw, height };
    this.rising = push.rising;
    this.turning += (push.turning - this.turning) * (1 - Math.exp(-12 * seconds));
    this.tail.update(joints, push, seconds);
    this.tailFire.update(this.time, seconds);

    const tilt = joints.tilt + joints.lookTilt + joints.sway + joints.chestSway;
    const nod = joints.nod + joints.lookNod + joints.lean + joints.chestLean;
    const [eyes, mouth] = this.face;
    this.head.update(
      {
        ...push,
        tilting: seconds ? (tilt - this.headBefore.tilt) / seconds : 0,
        nodding: seconds ? (nod - this.headBefore.nod) / seconds : 0,
        eyes,
        mouth,
        soaked: Number(sinking || (this.wet.isDripping && this.wet.soaked !== 'feet' && !this.shaking)),
        ducked,
        wind: Math.min(1, speed / RUN_SPEED) ** 2,
        shaking: this.wet.soaked === 'feet' ? 0 : this.shaking,
        tickled: this.hasGuest,
        rest: joints.rest,
        seed: this.seed,
        time: this.time,
      },
      seconds,
    );
    this.headBefore = { tilt, nod };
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
    // Those who can't be seen move seldom, and with steps that long it would swing more and more, and ring, all by itself
    const steps = Math.ceil(seconds / BELL_STEP);
    const step = seconds / Math.max(1, steps);
    for (let i = 0; i < steps; i++) {
      swing.speedZ += ((targetZ - swing.z) * pull - swing.speedZ * drag) * step;
      swing.speedX += ((targetX - swing.x) * pull - swing.speedX * drag) * step;
      swing.z = THREE.MathUtils.clamp(swing.z + swing.speedZ * step, -0.8, 0.8);
      // Backwards there is a chest in the way
      swing.x = THREE.MathUtils.clamp(swing.x + swing.speedX * step, -0.7, 0.05);
    }
    this.bell.rotation.set(swing.x, 0, swing.z);
  }

  /** How fast the bell on its collar swings, in radians per second, or 0 without one. */
  get bellSpeed() {
    return this.neckwear.children.includes(this.bell) ? Math.hypot(this.swing.speedX, this.swing.speedZ) : 0;
  }

  /** Whether it says something. */
  get isTalking() {
    return this.talking > 0;
  }

  /** Moves the mouth, for as long as it takes to say something. */
  talk(seconds: number) {
    this.talking = Math.max(this.talking, seconds);
  }

  private updateFace(state: CatState, seconds: number) {
    const { grounded, sinking } = state;
    this.talking -= seconds;

    let { eyes, mouth } = this.beat;
    if (!this.emote && !grounded && !state.flies && this.hurt > HURT_SECONDS)
      [eyes, mouth] = JUMP_FACES[this.takes.style] ?? ['wide', 'oh'];
    if (state.flies && !this.emote && this.wings.action === 'soar') mouth = 'grin';
    // Holding its breath in the end
    if (sinking) [eyes, mouth] = this.under < SINKING.down + 0.2 ? ['scared', 'wail'] : ['squeezed', 'ouch'];
    if (this.wet.face && this.shakes) [eyes, mouth] = this.wet.face;
    const snowLooks = this.pelted.face ?? (this.snowing && snowyFace(this.snowing));
    if (snowLooks) [eyes, mouth] = snowLooks;
    const fishingLooks = this.fishing && fishingFace(this.fishing.phase, this.fishing.time, this.fishing.caught);
    if (fishingLooks) [eyes, mouth] = fishingLooks;
    const snackingLooks = this.snacking && snackingFace(this.snacking);
    if (snackingLooks) [eyes, mouth] = snackingLooks;
    // It takes some effort, and then it's fun
    if (this.change?.onto) [eyes, mouth] = this.change.progress < 0.6 ? ['squeezed', 'smile'] : ['happy', 'grin'];
    if (eyes === 'open' && Math.abs(this.glance) > ATTENTION.eyes) eyes = this.glance > 0 ? 'left' : 'right';
    this.face = [eyes, mouth];
    if (BLINKING.has(eyes) && this.blinks.at(this.seed, this.time).since < BLINK) eyes = 'closed';
    // Mouths open and close about four times a second
    if (this.talking > 0) mouth = Math.sin(this.time * 26) > 0 ? 'talk' : 'smile';
    this.paint.setFace(eyes, mouth);
  }

  dispose() {
    this.root.removeFromParent();
    this.pelted.dispose();
    this.whole?.dispose();
    this.tailFire.dispose();
    this.head.dispose();
    this.floatie.dispose();
    this.hearts.dispose();
    this.snores.dispose();
    this.contactShadow.dispose();
    this.skeleton.dispose();
    this.paint.dispose();
    this.hatFabric.dispose();
    this.glassesFabric.dispose();
    this.clothesFabric.dispose();
  }
}
