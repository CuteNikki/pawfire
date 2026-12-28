import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { BITE_TIME, CATCH_INFO, type Catch, type Point } from '@campfire/shared';

import type { Cat } from './cat';
import type { EyesShape } from './cat-paint';
import { during, smooth, type Joints } from './cat-poses';
import { lengthOf, Prize } from './catches';
import { tinted } from './daylight';
import type { MouthShape } from './mouths';
import { painted } from './painted';
import { Quiet } from './quiet';
import { Pendulum, Rope } from './rope';
import { chanceOf } from './rounds';
import type { Splashes } from './splash';
import { outline, outlined, toon } from './toon';

const { sin } = Math;

/**
 * What someone with a rod is up to: `pull` lifts what's on the hook out of the water, and then they `carry` it around
 * until they `toss` it back.
 */
export type FishingPhase = 'cast' | 'wait' | 'bite' | 'reel' | 'pull' | 'carry' | 'toss';

/** How long each part takes, in seconds. Waiting and carrying take as long as they take. */
const SECONDS: Record<FishingPhase, number> = {
  cast: 1,
  wait: Infinity,
  bite: BITE_TIME / 1000,
  reel: 0.4,
  pull: 0.75,
  carry: Infinity,
  toss: 0.35,
};
/** When the bobber leaves the rod, and when it lands, in seconds after the cast began. */
const THROW = { from: 0.42, to: 0.95 };
/** How long something takes to fall back into the sea, and how high it flies, in metres above a straight line. */
const TOSS_SECONDS = 0.8;
const ARC = { cast: 0.9, pull: 0.5, toss: 0.6 };
/** How long it takes to get the rod out and to put it away, and for a line that's still out to come back, in seconds. */
const DRAW = { out: 0.6, away: 0.5, line: 0.28 };
/** How someone holds the rod on their back, and halfway from there, for it to come around their head. */
export const ON_BACK = { spot: new THREE.Vector3(-0.1, 0, -0.17), up: 2.3, over: 0.25 };
export const BESIDE = { spot: new THREE.Vector3(-0.5, 0.16, -0.02), up: 1.7, over: 1.15 };
/** How long someone is proud of a new catch, in seconds. */
export const PROUD = 2.6;
/** Seconds between two little nibbles. */
const NIBBLES = [1.6, 4] as const;
/** A nibble is two tugs, the second one weaker: when each begins and ends in seconds, and how strong it is. */
const TUGS = [
  { from: 0, to: 0.2, strength: 1 },
  { from: 0.26, to: 0.46, strength: 0.6 },
] as const;
/** How far a nibble pulls the bobber down, in metres. */
const DIP = 0.075;
/** How the rod springs back after a pull: swings a second, and how quickly it calms down. */
const SPRING = { swings: 3.4, calms: 9 };
/** How far something bends the rod at once, where 1 is as far as a bite. A line that goes slack lets it jump up. */
const PULLS = { lands: -0.45, tug: 0.4, bite: 1, thrash: 0.5, slack: -0.6 };
/** Seconds between two pulls of something that bites. */
const THRASHES = [0.16, 0.36] as const;
/** What a pull does to the rod and to whoever holds it, in radians. */
const PULLED = { up: 0.2, bend: 0.2, chest: 0.16, lean: 0.06 };
/** The bobber dives when it lands and comes back up: how deep in metres, bobs a second, and how quickly it calms down. */
const DIVE = { deep: 0.16, bobs: 1.9, calms: 3.2 };

/** In metres, with so many stiff pieces that it bends in a curve. Every few of them make up one that slides out. */
const ROD = { length: 1.15, parts: 9, slides: 3, thick: 0.016, thin: 0.0064 };
const PER_SLIDE = ROD.parts / ROD.slides;
/** How much of the bend is in each piece: more and more towards the tip. */
const FLEX = Array.from({ length: ROD.parts }, (_, i) => (6 * i) / (ROD.parts * (ROD.parts - 1)));
/** Where the rod is held, seen from the chest, in metres: with both paws, or off to the side with one. */
const GRIPS = { both: new THREE.Vector3(-0.02, 0.05, 0.25), one: new THREE.Vector3(-0.25, 0.04, 0.15) };
const PAWS_ON_ROD = { left: new THREE.Vector3(0.02, 0.01, 0.2), right: new THREE.Vector3(-0.04, 0.07, 0.28) };
/** From the middle of a catch to where the hook is, for one that's one long. */
const HOOK = 0.46;
const LINE_POINTS = 14;
const LINE_WIDTH = 0.0045;
const BOBBER = 0.055;

/** What it looks like while it fishes, or null for whatever it looked like. */
export function fishingFace(
  phase: FishingPhase | null,
  time: number,
  caught: Catch | null,
): [EyesShape, MouthShape] | null {
  switch (phase) {
    case 'cast':
      return ['open', 'grin'];
    case null:
    case 'wait':
      return null;
    case 'bite':
      return ['wide', 'oh'];
    case 'reel':
    case 'pull':
      return ['squeezed', 'smile'];
    case 'toss':
      return ['happy', 'grin'];
    case 'carry':
      if (time > PROUD) return null;
      if (caught?.kind === 'boot') return ['sleepy', 'pout'];
      return caught && CATCH_INFO[caught.kind].rare ? ['stars', 'laugh'] : ['happy', 'laugh'];
  }
}

/**
 * What the rest of the cat does while its paws are busy. Changes the pose. `drawn` is how far it has its rod out,
 * from 0 to 1, and `pulled` how much something pulls on it, up to about 1.
 */
export function fish(
  pose: Joints,
  phase: FishingPhase | null,
  { time, drawn, pulled }: { time: number; drawn: number; pulled: number },
  standing: boolean,
) {
  if (drawn < 1) {
    // Reaching behind its back, and swinging it to the front
    const back = during(0, 0.6, drawn);
    const ahead = during(0.45, 1, drawn);
    pose.chestTwist += ahead * 0.16 - back * 0.42;
    pose.chestLean += ahead * 0.12 - back * 0.06;
    pose.lookTurn += back * 0.12;
    if (standing) pose.squash += ahead * 0.04 - back * 0.03;
    return;
  }
  pose.chestLean += pulled * PULLED.chest;
  if (standing) pose.lean += pulled * PULLED.lean;
  switch (phase) {
    case 'cast': {
      const back = smooth(0, 0.28, time) * (1 - smooth(0.32, 0.46, time));
      const ahead = during(0.32, 1, time);
      pose.chestLean += ahead * 0.22 - back * 0.2;
      pose.chestTwist += ahead * 0.14 - back * 0.38;
      pose.lookTurn += back * 0.3;
      if (standing) pose.squash += ahead * 0.05 - back * 0.05;
      break;
    }
    case 'wait':
      pose.chestLean -= 0.03;
      break;
    case 'bite':
      pose.chestLean += sin(time * 31) * 0.02 - 0.12;
      pose.chestTwist += sin(time * 23) * 0.04;
      pose.lookTurn = 0;
      pose.lookNod = 0.06;
      break;
    case 'reel':
    case 'pull': {
      const pull = phase === 'reel' ? smooth(0, SECONDS.reel, time) : 1 - smooth(0.2, SECONDS.pull, time);
      pose.chestLean -= 0.34 * pull;
      if (standing) pose.lean -= 0.1 * pull;
      pose.lookTurn = 0;
      break;
    }
    case 'carry': {
      const proud = smooth(0, 0.3, time) * (1 - smooth(PROUD - 0.5, PROUD, time));
      pose.lookTurn += (-0.15 - pose.lookTurn) * proud;
      pose.lookNod *= 1 - proud;
      if (!standing) return;
      // Away from the weight
      pose.chestSway -= 0.05;
      pose.sway -= 0.03;
      pose.lookTilt += sin(time * 3) * 0.12 * proud;
      pose.leftArm += (1.5 + sin(time * 9) * 0.25 - pose.leftArm) * proud;
      pose.hop += Math.abs(sin(time * 7)) * 0.05 * (1 - smooth(1.1, 1.5, time));
      if (!proud) return;
      pose.tailLift = 0.34;
      pose.tailWag = sin(time * 8) * 0.25;
      break;
    }
    case 'toss': {
      const swing = during(0, SECONDS.toss, time);
      pose.chestTwist += swing * 0.3;
      pose.chestLean += swing * 0.16;
    }
  }
}

/** How the rod is held: how far up, how far over to the right, and how bent it is, all in radians. */
function rodAt(phase: FishingPhase, time: number) {
  const rest = { up: 0.62, over: 0.1, bend: 0.03 };
  switch (phase) {
    case 'cast': {
      const back = smooth(0, 0.28, time) * (1 - smooth(0.32, 0.45, time));
      const ahead = during(0.34, 1, time);
      return {
        up: rest.up + back * 1.15 - ahead * 0.5,
        over: rest.over + back * 0.5,
        bend: rest.bend + ahead * 0.12 - back * 0.12,
      };
    }
    case 'wait':
      return { ...rest, up: rest.up + sin(time * 1.2) * 0.03 };
    case 'bite':
      return { ...rest, up: 0.55 + sin(time * 31) * 0.04, bend: 0.24 + sin(time * 37) * 0.06 };
    case 'reel': {
      const pull = smooth(0, SECONDS.reel, time);
      // Past its face
      return {
        up: 0.55 + pull * 0.65,
        over: rest.over + pull * 0.42,
        bend: 0.24 + during(0, SECONDS.reel, time) * 0.12 - pull * 0.16,
      };
    }
    case 'pull': {
      const part = smooth(0.25, SECONDS.pull, time);
      return { up: 1.2 - part * 0.25, over: rest.over + 0.42, bend: 0.16 - part * 0.04 };
    }
    case 'carry':
      return { up: 0.95, over: 0.52, bend: 0.12 };
    case 'toss': {
      const swing = during(0, SECONDS.toss, time);
      return { up: 0.95 - swing * 0.6, over: 0.52 - swing * 0.3, bend: 0.12 - swing * 0.1 };
    }
  }
}

const wood = toon({ vertexColors: true });
const string = tinted(new THREE.MeshBasicMaterial({ color: '#f4efe4' }));

const shapes = (() => {
  const part = ROD.length / ROD.parts;
  /** Lying along z, from `from` to `to` metres. An `open` one has no ends, so there's no outline between it and the next. */
  const stick = (from: number, to: number, thick: number, thin: number, color: string, open = false) =>
    painted(
      new THREE.CylinderGeometry(thin, thick, to - from, 9, 1, open)
        .rotateX(Math.PI / 2)
        .translate(0, 0, (from + to) / 2),
      color,
    );
  const rod = Array.from({ length: ROD.parts }, (_, i) => {
    const thickness = (along: number) => THREE.MathUtils.lerp(ROD.thick, ROD.thin, along / ROD.parts);
    const slide = Math.floor(i / PER_SLIDE);
    const parts = [
      stick(0, part, thickness(i), thickness(i + 1), slide % 2 ? '#c98b55' : '#b67643', i < ROD.parts - 1),
    ];
    if (i === 0) {
      parts.push(stick(-0.14, 0.09, 0.024, 0.022, '#e7cfa4'));
      // The reel, below its paws
      parts.push(
        painted(
          new THREE.CylinderGeometry(0.035, 0.035, 0.04, 14).rotateZ(Math.PI / 2).translate(0, -0.05, 0.12),
          '#e2574c',
        ),
      );
    } else if (i % PER_SLIDE === 0) {
      const ring = thickness(i) + 0.003;
      parts.push(stick(-0.008, 0.012, ring, ring, '#e2574c'));
    }
    return mergeGeometries(parts);
  });
  const half = (top: boolean, color: string) =>
    painted(new THREE.SphereGeometry(BOBBER, 18, 8, 0, Math.PI * 2, top ? 0 : Math.PI / 2, Math.PI / 2), color);
  const bobber = mergeGeometries([
    half(true, '#ec5546'),
    half(false, '#fffaf0'),
    painted(new THREE.CylinderGeometry(0.008, 0.01, 0.06, 7).translate(0, BOBBER + 0.02, 0), '#fffaf0'),
  ]);
  return { rod, bobber };
})();

/** Points from one spot to another, hanging down `sag` metres in the middle, but not into the water. */
const hanging = (from: THREE.Vector3, to: THREE.Vector3, sag: number) =>
  Array.from({ length: LINE_POINTS }, (_, i) => {
    const part = i / (LINE_POINTS - 1);
    const low = Math.min(from.y, Math.max(to.y, 0.01));
    const y = Math.max(low, THREE.MathUtils.lerp(from.y, to.y, part) - sag * 4 * part * (1 - part));
    return from.clone().lerp(to, part).setY(y);
  });

/** Along a straight line, but `height` metres above it halfway. */
const fly = (from: THREE.Vector3, to: THREE.Vector3, part: number, height: number) =>
  from
    .clone()
    .lerp(to, part)
    .setY(THREE.MathUtils.lerp(from.y, to.y, part) + height * 4 * part * (1 - part));

/** Someone's fishing rod, the line it's on, and what comes up with that. */
export class Angler {
  /** What isn't attached to the cat. */
  readonly root = new THREE.Group();
  phase: FishingPhase | null = null;
  /** Seconds since that began. */
  time = 0;
  /** Where the line is in the water. */
  readonly spot = new THREE.Vector3();
  caught: Catch | null = null;
  private rod = new Quiet();
  private parts: THREE.Group[] = [];
  private tip = new THREE.Object3D();
  private line = new Rope(LINE_POINTS, LINE_WIDTH, string);
  private bobber = outlined(shapes.bobber, wood, outline);
  private prize: Prize | null = null;
  /** On their way back into the sea. */
  private thrown: { prize: Prize; from: THREE.Vector3; to: THREE.Vector3; time: number }[] = [];
  /** How many times something nibbled. */
  nibbles = 0;
  private nextNibble = 0;
  /** Seconds since the last nibble, and since the bobber landed. */
  private nibble = 1;
  private landed = Infinity;
  /** How far the rod is bent by whatever pulls on it, how fast that changes, and when the next pull of a bite comes. */
  private pulled = 0;
  private pulling = 0;
  private nextThrash = 0;
  private from = new THREE.Vector3();
  /** Where the hook hangs. */
  private hook = new THREE.Vector3();
  private swing = new Pendulum();
  private held = { up: 0, over: 0, bend: 0 };
  private grip = GRIPS.both.clone();
  /** How far the rod is out, from 0 on its owner's back to 1 in their paws. */
  private drawn = 0;
  /** Seconds since its owner let go of a line that was still out. */
  private returning: number | null = null;

  /** `tell` hears about it once there's something to show. */
  constructor(
    private cat: Cat,
    private tell: (caught: Catch) => void,
  ) {
    let end: THREE.Object3D = this.rod;
    for (const shape of shapes.rod) {
      const part = new THREE.Group();
      part.add(outlined(shape, wood));
      end.add(part);
      this.parts.push(part);
      end = new THREE.Object3D();
      end.position.z = ROD.length / ROD.parts;
      part.add(end);
    }
    end.add(this.tip);
    this.rod.position.copy(GRIPS.both);
    this.rod.rotation.order = 'ZXY';
    this.root.add(this.line.mesh, this.bobber);
    this.rod.visible = this.line.mesh.visible = this.bobber.visible = false;
    cat.chest.add(this.rod);
  }

  /** Whether there's a line in the water, or on its way there. */
  get isFishing() {
    return this.phase === 'cast' || this.phase === 'wait' || this.phase === 'bite';
  }

  /** Throws the line out, or has it in the water already. */
  cast({ x, z }: Point, already = false) {
    this.stop();
    this.spot.set(x, 0, z);
    if (already) this.drawn = 1;
    this.landed = Infinity;
    this.start(already ? 'wait' : 'cast');
  }

  bite(splashes: Splashes) {
    if (this.phase !== 'wait' && this.phase !== 'cast') return;
    this.start('bite');
    this.nextThrash = THRASHES[1];
    this.pull(PULLS.bite);
    splashes.plop(this.spot.x, this.spot.z, 0.35);
  }

  /** Reels it in, with or without something on it. */
  reel(caught: Catch | null) {
    if (!this.isFishing) return;
    this.caught = caught;
    this.start('reel');
  }

  /** Where what it caught hangs, or null if there's nothing. */
  get carried() {
    return this.phase === 'carry' ? this.hook : null;
  }

  /** Has something on its rod already. */
  carry(caught: Catch) {
    this.stop();
    this.caught = caught;
    this.addPrize(caught);
    this.start('carry');
    this.drawn = 1;
    this.time = PROUD;
    this.swing.reset();
  }

  /** Throws back what it caught, to a spot in the sea. */
  release({ x, z }: Point) {
    const { prize } = this;
    if (!prize) return;
    this.spot.set(x, 0, z);
    this.thrown.push({ prize, from: prize.mesh.position.clone(), to: this.spot.clone(), time: 0 });
    this.prize = this.caught = null;
    prize.setVisible(true);
    this.start('toss');
  }

  private addPrize(caught: Catch) {
    this.prize = new Prize(caught);
    this.root.add(this.prize.mesh, this.prize.loose);
  }

  /** Something bends the rod all at once, and it springs back. */
  private pull(strength: number) {
    // About as fast as it has to be to get that far
    this.pulling += strength * SPRING.swings * 2 * Math.PI * 1.45;
  }

  private spring(seconds: number) {
    // In small steps, or it would never calm down with only a few pictures a second
    const steps = Math.ceil(seconds / 0.008);
    const step = Math.min(seconds, 0.1) / steps;
    for (let i = 0; i < steps; i++) {
      this.pulling -= ((SPRING.swings * 2 * Math.PI) ** 2 * this.pulled + 2 * SPRING.calms * this.pulling) * step;
      this.pulled += this.pulling * step;
    }
  }

  /** Ends whatever it was, and puts the rod away. */
  stop() {
    if (this.isFishing && this.bobber.visible) {
      this.returning = 0;
      this.from.copy(this.bobber.position);
    }
    this.prize?.dispose();
    this.prize = null;
    this.caught = null;
    this.phase = null;
  }

  private start(phase: FishingPhase) {
    this.phase = phase;
    this.returning = null;
    this.time = 0;
    this.nibble = 1;
    this.nextNibble = this.pick(NIBBLES, 0);
    this.from.copy(this.bobber.position);
  }

  /** How long until something tugs again, in seconds: the same on every screen, as it depends on where the bobber is. */
  private pick([min, max]: readonly [number, number], time: number) {
    const { x, z } = this.spot;
    return min + chanceOf(x.toFixed(1), z.toFixed(1), Math.round(time)) * (max - min);
  }

  /** After the cat has moved. It's `stowed` while there's no paw left for the rod. */
  update(seconds: number, splashes: Splashes, stowed: boolean) {
    this.fallBack(seconds, splashes);
    if (seconds > 0) this.spring(seconds);
    const { phase } = this;
    const out = phase !== null && !stowed;
    if (this.returning !== null && (this.returning += seconds) > DRAW.line) this.returning = null;
    if (out) this.drawn = Math.min(1, this.drawn + seconds / DRAW.out);
    else if (this.returning === null) this.drawn = Math.max(0, this.drawn - seconds / DRAW.away);
    // Nobody casts before they have it in their paws
    if (phase !== 'cast' || this.drawn === 1) this.time += seconds;
    if (phase && this.time > SECONDS[phase]) this.finish(phase, splashes);
    this.landed += seconds;
    this.show(seconds, splashes, out);
  }

  private finish(phase: FishingPhase, splashes: Splashes) {
    if (phase === 'bite') this.pull(PULLS.slack);
    if (phase === 'cast' || phase === 'bite') this.start('wait');
    else if (phase === 'reel' && this.caught) {
      this.start('pull');
      this.addPrize(this.caught);
      splashes.plop(this.spot.x, this.spot.z, 0.7);
    } else if (phase === 'pull' && this.caught) {
      this.start('carry');
      this.tell(this.caught);
    } else this.stop();
  }

  private show(seconds: number, splashes: Splashes, out: boolean) {
    const { phase, time, cat, rod, line, bobber, prize, spot, drawn } = this;
    const ready = out && drawn === 1;
    rod.visible = drawn > 0.12;
    line.mesh.visible = (rod.visible && !!prize) || (ready && phase !== 'toss') || this.returning !== null;
    bobber.visible = (ready && (this.isFishing || phase === 'reel')) || this.returning !== null;
    // What hangs on it goes along
    const size = smooth(0.15, 0.7, drawn);
    prize?.setVisible(rod.visible && size > 0, ready);
    prize?.mesh.scale.setScalar(Math.max(size, 0.01));
    cat.fishing = null;
    if (drawn === 0) return;

    this.holdRod(seconds);
    cat.chest.updateWorldMatrix(true, true);
    const tip = this.tip.getWorldPosition(new THREE.Vector3());

    if (this.returning !== null) {
      const back = tip.clone().setY(tip.y - 0.16);
      bobber.position.copy(fly(this.from, back, smooth(0, DRAW.line, this.returning), 0.4));
      line.follow(hanging(tip, bobber.position, 0));
    } else if (!ready && !prize) return;
    else if (phase === 'cast') {
      const part = THREE.MathUtils.clamp((time - THROW.from) / (THROW.to - THROW.from), 0, 1);
      if (part === 0) this.from.copy(tip).setY(tip.y - 0.16);
      bobber.position.copy(fly(this.from, spot, part, ARC.cast));
      if (part < 1) this.landed = Infinity;
      else if (this.landed === Infinity) {
        this.landed = 0;
        this.pull(PULLS.lands);
        splashes.ring(spot.x, spot.z, 0.65);
        splashes.ring(spot.x, spot.z, 0.35);
        splashes.spray(spot.x, 0, spot.z, 16, 2.3);
      }
      bobber.position.y += this.dive();
      line.follow(hanging(tip, bobber.position, part * 0.15));
    } else if (phase === 'wait') {
      this.nibble += seconds;
      if (time > this.nextNibble) {
        this.nextNibble = time + this.pick(NIBBLES, time);
        this.nibble = 0;
        this.nibbles++;
      }
      let dip = 0;
      for (const { from, to, strength } of TUGS) {
        dip += during(from, to, this.nibble) * strength;
        if (this.nibble < from || this.nibble - seconds >= from) continue;
        this.pull(PULLS.tug * strength);
        splashes.ring(spot.x, spot.z, 0.42 * strength);
        splashes.spray(spot.x, 0, spot.z, 4, 1.1);
      }
      bobber.position.set(spot.x, sin(time * 2.3) * 0.008 - dip * DIP + this.dive(), spot.z);
      bobber.rotation.set(sin(time * 1.7) * 0.12, 0, sin(time * 1.3) * 0.12);
      // Whatever pulls on it pulls it straight
      line.follow(hanging(tip, bobber.position, 0.3 * (1 - dip * 0.8)));
    } else if (phase === 'bite') {
      if (time > this.nextThrash) {
        this.nextThrash = time + this.pick(THRASHES, time);
        this.pull(PULLS.thrash * (0.6 + Math.random() * 0.8));
      }
      const [dx, dz] = [sin(time * 13) * 0.09, sin(time * 17) * 0.09];
      // Down at once, and then it fights
      const deep = 0.07 + Math.abs(sin(time * 9)) * 0.06 + during(0, 0.45, time) * 0.16;
      bobber.position.set(spot.x + dx, -deep, spot.z + dz);
      if (Math.random() < seconds * 9) {
        splashes.ring(spot.x + dx, spot.z + dz, 0.35);
        splashes.spray(spot.x + dx, 0, spot.z + dz, 3, 1.5);
      }
      line.follow(hanging(tip, bobber.position, 0));
    } else if (phase === 'reel') {
      const back = tip.clone().setY(tip.y - 0.16);
      // Nothing on it, so it comes flying
      if (!this.caught) bobber.position.copy(fly(this.from, back, smooth(0.05, SECONDS.reel, time), 0.5));
      line.follow(hanging(tip, bobber.position, 0));
    } else if (prize && this.caught) {
      const length = lengthOf(this.caught);
      // Long ones hang on a shorter line, or they'd touch the ground
      const reach = Math.max(0.16, 0.62 - length * 0.6);
      if (phase === 'pull') {
        const end = tip.clone().setY(tip.y - reach);
        this.hook.copy(fly(spot, end, smooth(0, SECONDS.pull, time), ARC.pull));
        this.swing.reset();
      } else this.hook.copy(this.swing.update(tip, reach, seconds));
      this.hang(prize.mesh, tip, length);
      prize.update(seconds);
      line.follow(hanging(tip, this.hook, 0));
    }
  }

  /** How far the bobber is above or below the water after it landed, in metres. */
  private dive() {
    if (this.landed > 3) return 0;
    return -DIVE.deep * sin(this.landed * DIVE.bobs * 2 * Math.PI) * Math.exp(-DIVE.calms * this.landed);
  }

  /** The rod in its owner's paws, or on the way there from their back. */
  private holdRod(seconds: number) {
    const { phase, time, cat, rod, held, grip, drawn } = this;
    // The other paw may have a lantern in it
    const one =
      cat.lamp !== null || phase === 'carry' || phase === 'toss' || (phase === 'pull' && time > SECONDS.pull / 2);
    if (phase) {
      // Everything moves on from where it was, or starts there
      const starts = phase === 'cast' && time < 0.1;
      const ease = starts ? 1 : 1 - Math.exp(-(phase === 'pull' || one ? 12 : 30) * seconds);
      grip.lerp(one ? GRIPS.one : GRIPS.both, ease);
      const target = rodAt(phase, time);
      for (const key of ['up', 'over', 'bend'] as const) held[key] += (target[key] - held[key]) * ease;
    }
    // Around its owner's head, in a curve that passes beside it
    const part = smooth(0.12, 0.75, drawn);
    const curve = (from: number, middle: number, to: number) =>
      from * (1 - part) ** 2 + middle * 2 * part * (1 - part) + to * part ** 2;
    for (const axis of ['x', 'y', 'z'] as const) {
      rod.position[axis] = curve(ON_BACK.spot[axis], BESIDE.spot[axis], grip[axis]);
    }
    // It whips past where it's going to be
    const whip = during(0.6, 1, drawn);
    rod.rotation.set(
      -curve(ON_BACK.up, BESIDE.up, held.up) + whip * 0.3 + this.pulled * PULLED.up,
      0,
      curve(ON_BACK.over, BESIDE.over, held.over),
    );
    for (const [i, piece] of this.parts.entries()) {
      piece.rotation.x = (FLEX[i] ?? 0) * (held.bend + this.pulled * PULLED.bend - whip * 0.16);
      if (i === 0) continue;
      // The pieces slide out of each other, one after the other
      const slide = Math.floor(i / PER_SLIDE);
      const slid = slide ? smooth(0.3 + slide * 0.17, 0.5 + slide * 0.17, drawn) : 1;
      piece.position.z = ((slid - 1) * ROD.length) / ROD.parts;
      // Only the first of each is thinner while it's inside, as the others hang on that one
      if (i % PER_SLIDE === 0) piece.scale.set(0.6 + slid * 0.4, 0.6 + slid * 0.4, 1);
    }
    const both = !one && drawn > 0.8 && phase !== null;
    cat.fishing = {
      phase,
      time,
      drawn,
      pulled: this.pulled,
      caught: this.caught,
      paws: both ? PAWS_ON_ROD : { right: rod.position },
    };
  }

  /** Hangs the catch on the hook, along the line, with its side to where the cat looks. */
  private hang(prize: THREE.Mesh, tip: THREE.Vector3, length: number) {
    const { time, caught } = this;
    const up = tip.clone().sub(this.hook).normalize();
    const turn = this.cat.root.rotation.y + sin(time * 0.9) * 0.45;
    const side = new THREE.Vector3(Math.sin(turn), 0, Math.cos(turn));
    side.addScaledVector(up, -side.dot(up)).normalize();
    const across = side.clone().cross(up);
    const star = caught?.kind === 'starfish';
    // Fish hang on their mouths and boots on their toes, but a starfish on one of its arms
    if (star) prize.matrix.makeBasis(across.negate(), up, side);
    else prize.matrix.makeBasis(up, across, side);
    prize.quaternion.setFromRotationMatrix(prize.matrix);
    if (!star && caught?.kind !== 'boot' && caught?.kind !== 'blahaj') {
      // It wriggles a lot at first, and now and then later on
      const lively =
        this.phase === 'pull'
          ? 1
          : Math.max(this.swing.shaken, Math.exp(-time * 0.9), smooth(0.8, 1, sin(time * 0.7)) * 0.6);
      prize.rotateZ(sin(time * 24) * 0.2 * lively);
    }
    const middle = new THREE.Vector3(star ? 0 : HOOK, star ? HOOK : 0, 0).multiplyScalar(length);
    prize.position.copy(this.hook).sub(middle.applyQuaternion(prize.quaternion));
  }

  private fallBack(seconds: number, splashes: Splashes) {
    this.thrown = this.thrown.filter((one) => {
      one.time += seconds;
      const part = Math.min(1, one.time / TOSS_SECONDS);
      one.prize.mesh.position.copy(fly(one.from, one.to, part, ARC.toss));
      one.prize.mesh.rotateZ(seconds * 9);
      one.prize.update(seconds);
      if (part < 1) return true;
      splashes.plop(one.to.x, one.to.z, 0.55);
      one.prize.dispose();
      return false;
    });
  }

  dispose() {
    for (const { prize } of this.thrown) prize.dispose();
    this.prize?.dispose();
    this.line.dispose();
    this.rod.removeFromParent();
    this.root.removeFromParent();
  }
}
