import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { BITE_TIME, CATCH_INFO, type Catch, type Point } from '@campfire/shared';

import type { Cat } from './cat';
import type { EyesShape, MouthShape } from './cat-paint';
import { during, smooth, type Joints } from './cat-poses';
import { lengthOf, makeCatch } from './catches';
import type { Splashes } from './splash';
import { disposeTree, outline, outlined, painted, toon } from './toon';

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
/** How long someone is proud of a new catch, in seconds. */
export const PROUD = 2.6;
/** Seconds between two little nibbles. */
const NIBBLES = [1.6, 4] as const;

const ROD = { length: 1.15, parts: 3 };
/** Where the rod is held, seen from the chest, in metres: with both paws, or off to the side with one. */
const GRIPS = { both: new THREE.Vector3(-0.02, 0.05, 0.25), one: new THREE.Vector3(-0.25, 0.04, 0.15) };
const PAWS_ON_ROD = { left: new THREE.Vector3(0.02, 0.01, 0.2), right: new THREE.Vector3(-0.04, 0.07, 0.28) };
/** How the catch swings: how fast it falls, and how soon it calms down. */
const SWING = { gravity: 9, calm: 1.1 };
/** From the middle of a catch to where the hook is, for one that's one long. */
const HOOK = 0.46;
const LINE_POINTS = 14;
const LINE_WIDTH = 0.0045;
const BOBBER = 0.055;

/** What it looks like while it fishes, or null for whatever it looked like. */
export function fishingFace(phase: FishingPhase, time: number, caught: Catch | null): [EyesShape, MouthShape] | null {
  switch (phase) {
    case 'cast':
      return ['open', 'grin'];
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

/** What the rest of the cat does while its paws are busy. Changes the pose. */
export function fish(pose: Joints, phase: FishingPhase, time: number, standing: boolean) {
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
const string = new THREE.MeshBasicMaterial({ color: '#f4efe4' });

const shapes = (() => {
  const part = ROD.length / ROD.parts;
  /** Lying along z, from `from` to `to` metres. */
  const stick = (from: number, to: number, thick: number, thin: number, color: string) =>
    painted(
      new THREE.CylinderGeometry(thin, thick, to - from, 9).rotateX(Math.PI / 2).translate(0, 0, (from + to) / 2),
      color,
    );
  const rod = Array.from({ length: ROD.parts }, (_, i) => {
    const thickness = (along: number) => 0.016 - 0.0032 * along;
    const parts = [stick(0, part, thickness(i), thickness(i + 1), i % 2 ? '#c98b55' : '#b67643')];
    if (i === 0) {
      parts.push(stick(-0.14, 0.09, 0.024, 0.022, '#e7cfa4'));
      // The reel, below its paws
      parts.push(
        painted(
          new THREE.CylinderGeometry(0.035, 0.035, 0.04, 14).rotateZ(Math.PI / 2).translate(0, -0.05, 0.12),
          '#e2574c',
        ),
      );
    } else parts.push(stick(-0.008, 0.012, 0.018 - i * 0.002, 0.018 - i * 0.002, '#e2574c'));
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

/** A thin string through some points, as round as anyone can tell. */
class String {
  private places = new Float32Array(LINE_POINTS * 3 * 3);
  private geometry = new THREE.BufferGeometry();
  readonly mesh = new THREE.Mesh(this.geometry, string);

  constructor() {
    this.geometry.setAttribute('position', new THREE.BufferAttribute(this.places, 3).setUsage(THREE.DynamicDrawUsage));
    const sides: number[] = [];
    for (let i = 0; i < LINE_POINTS - 1; i++) {
      for (let side = 0; side < 3; side++) {
        const [a, b] = [i * 3 + side, i * 3 + ((side + 1) % 3)];
        sides.push(a, b, a + 3, b, b + 3, a + 3);
      }
    }
    this.geometry.setIndex(sides);
    this.mesh.frustumCulled = false;
  }

  /** From one spot to another, hanging down `sag` metres in the middle, but not into the water. */
  hang(from: THREE.Vector3, to: THREE.Vector3, sag: number) {
    const across = Math.atan2(to.x - from.x, to.z - from.z);
    for (let i = 0; i < LINE_POINTS; i++) {
      const part = i / (LINE_POINTS - 1);
      const low = Math.min(from.y, Math.max(to.y, 0.01));
      const y = Math.max(low, THREE.MathUtils.lerp(from.y, to.y, part) - sag * 4 * part * (1 - part));
      for (let side = 0; side < 3; side++) {
        const turn = (side / 3) * Math.PI * 2;
        const out = Math.cos(turn) * LINE_WIDTH;
        this.places.set(
          [
            THREE.MathUtils.lerp(from.x, to.x, part) + Math.cos(across) * out,
            y + Math.sin(turn) * LINE_WIDTH,
            THREE.MathUtils.lerp(from.z, to.z, part) - Math.sin(across) * out,
          ],
          (i * 3 + side) * 3,
        );
      }
    }
    this.geometry.getAttribute('position').needsUpdate = true;
  }

  dispose() {
    this.geometry.dispose();
  }
}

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
  private rod = new THREE.Group();
  private parts: THREE.Group[] = [];
  private tip = new THREE.Object3D();
  private line = new String();
  private bobber = outlined(shapes.bobber, wood, outline);
  private prize: THREE.Mesh | null = null;
  /** On their way back into the sea. */
  private thrown: { mesh: THREE.Mesh; from: THREE.Vector3; to: THREE.Vector3; time: number }[] = [];
  private nextNibble = 0;
  private nibble = 1;
  private from = new THREE.Vector3();
  /** Where the hook hangs, and how fast it moves. */
  private hook = new THREE.Vector3();
  private speed = new THREE.Vector3();
  private held = { up: 0, over: 0, bend: 0 };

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
    this.start(already ? 'wait' : 'cast');
  }

  bite(splashes: Splashes) {
    if (this.phase !== 'wait' && this.phase !== 'cast') return;
    this.start('bite');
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
    this.time = PROUD;
    this.hook.set(0, -Infinity, 0);
  }

  /** Throws back what it caught, to a spot in the sea. */
  release({ x, z }: Point) {
    const { prize } = this;
    if (!prize) return;
    this.spot.set(x, 0, z);
    this.thrown.push({ mesh: prize, from: prize.position.clone(), to: this.spot.clone(), time: 0 });
    this.prize = this.caught = null;
    prize.visible = true;
    this.start('toss');
  }

  private addPrize(caught: Catch) {
    this.prize = makeCatch(caught);
    this.root.add(this.prize);
  }

  /** Puts everything away. */
  stop() {
    if (this.prize) this.forget(this.prize);
    this.prize = null;
    this.caught = null;
    this.phase = null;
    this.cat.fishing = null;
  }

  private start(phase: FishingPhase) {
    this.phase = phase;
    this.time = 0;
    this.nibble = 1;
    this.nextNibble = NIBBLES[0] + Math.random() * (NIBBLES[1] - NIBBLES[0]);
    this.from.copy(this.bobber.position);
  }

  /** After the cat has moved. It's `stowed` while there's no paw left for the rod. */
  update(seconds: number, splashes: Splashes, stowed: boolean) {
    this.fallBack(seconds, splashes);
    this.time += seconds;
    const { phase } = this;
    if (phase && this.time > SECONDS[phase]) this.finish(phase, splashes);
    this.show(seconds, splashes, stowed);
  }

  private finish(phase: FishingPhase, splashes: Splashes) {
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

  private show(seconds: number, splashes: Splashes, stowed: boolean) {
    const { phase, time, cat, rod, line, bobber, prize, spot, held } = this;
    const visible = phase !== null && !stowed;
    rod.visible = visible;
    line.mesh.visible = visible && phase !== 'toss';
    bobber.visible = (visible && this.isFishing) || phase === 'reel';
    if (prize) prize.visible = visible;
    cat.fishing = null;
    if (!phase || !visible) return;

    const one = phase === 'carry' || phase === 'toss' || (phase === 'pull' && time > SECONDS.pull / 2);
    // Everything moves on from where it was, or starts there
    const ease = phase === 'cast' && time < 0.1 ? 1 : 1 - Math.exp(-(phase === 'pull' || one ? 12 : 30) * seconds);
    rod.position.lerp(one ? GRIPS.one : GRIPS.both, ease);
    cat.fishing = { phase, time, caught: this.caught, paws: one ? { right: rod.position } : PAWS_ON_ROD };
    const target = rodAt(phase, time);
    for (const key of ['up', 'over', 'bend'] as const) held[key] += (target[key] - held[key]) * ease;
    rod.rotation.set(-held.up, 0, held.over);
    for (const [i, part] of this.parts.entries()) part.rotation.x = i * held.bend;
    cat.chest.updateWorldMatrix(true, true);
    const tip = this.tip.getWorldPosition(new THREE.Vector3());

    if (phase === 'cast') {
      const part = THREE.MathUtils.clamp((time - THROW.from) / (THROW.to - THROW.from), 0, 1);
      if (part === 0) this.from.copy(tip).setY(tip.y - 0.16);
      const wasFlying = bobber.position.y > 0.02;
      bobber.position.copy(fly(this.from, spot, part, ARC.cast));
      if (part === 1 && wasFlying) {
        splashes.ring(spot.x, spot.z, 0.4);
        splashes.spray(spot.x, 0, spot.z, 5, 1.2);
      }
      line.hang(tip, bobber.position, part * 0.15);
    } else if (phase === 'wait') {
      this.nibble += seconds;
      if (time > this.nextNibble) {
        this.nextNibble = time + NIBBLES[0] + Math.random() * (NIBBLES[1] - NIBBLES[0]);
        this.nibble = 0;
        splashes.ring(spot.x, spot.z, 0.28);
      }
      const dip = during(0, 0.3, this.nibble) * 0.035;
      bobber.position.set(spot.x, sin(time * 2.3) * 0.008 - dip, spot.z);
      bobber.rotation.set(sin(time * 1.7) * 0.12, 0, sin(time * 1.3) * 0.12);
      line.hang(tip, bobber.position, 0.3);
    } else if (phase === 'bite') {
      const [dx, dz] = [sin(time * 13) * 0.09, sin(time * 17) * 0.09];
      bobber.position.set(spot.x + dx, -0.07 - Math.abs(sin(time * 9)) * 0.06, spot.z + dz);
      if (Math.random() < seconds * 9) {
        splashes.ring(spot.x + dx, spot.z + dz, 0.35);
        splashes.spray(spot.x + dx, 0, spot.z + dz, 3, 1.5);
      }
      line.hang(tip, bobber.position, 0);
    } else if (phase === 'reel') {
      const back = tip.clone().setY(tip.y - 0.16);
      // Nothing on it, so it comes flying
      if (!this.caught) bobber.position.copy(fly(this.from, back, smooth(0.05, SECONDS.reel, time), 0.5));
      line.hang(tip, bobber.position, 0);
    } else if (prize && this.caught) {
      const length = lengthOf(this.caught);
      // Long ones hang on a shorter line, or they'd touch the ground
      const reach = Math.max(0.16, 0.62 - length * 0.6);
      if (phase === 'pull') {
        const end = tip.clone().setY(tip.y - reach);
        this.hook.copy(fly(spot, end, smooth(0, SECONDS.pull, time), ARC.pull));
        this.speed.set(0, 0, 0);
      } else this.swing(tip, reach, seconds);
      this.hang(prize, tip, length);
      line.hang(tip, this.hook, 0);
    }
  }

  /** Lets the hook swing below the tip of the rod. */
  private swing(tip: THREE.Vector3, reach: number, seconds: number) {
    const { hook, speed } = this;
    if (hook.distanceTo(tip) > 3) hook.copy(tip).setY(tip.y - reach);
    const before = hook.clone();
    speed.y -= SWING.gravity * seconds;
    speed.multiplyScalar(Math.exp(-SWING.calm * seconds));
    hook.addScaledVector(speed, seconds).sub(tip).setLength(reach).add(tip);
    if (seconds > 0) speed.copy(hook).sub(before).divideScalar(seconds);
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
    if (!star && caught?.kind !== 'boot') {
      // It wriggles a lot at first, and now and then later on
      const lively = this.phase === 'pull' ? 1 : Math.max(Math.exp(-time * 0.9), smooth(0.8, 1, sin(time * 0.7)) * 0.6);
      prize.rotateZ(sin(time * 24) * 0.2 * lively);
    }
    const middle = new THREE.Vector3(star ? 0 : HOOK, star ? HOOK : 0, 0).multiplyScalar(length);
    prize.position.copy(this.hook).sub(middle.applyQuaternion(prize.quaternion));
  }

  private fallBack(seconds: number, splashes: Splashes) {
    this.thrown = this.thrown.filter((one) => {
      one.time += seconds;
      const part = Math.min(1, one.time / TOSS_SECONDS);
      one.mesh.position.copy(fly(one.from, one.to, part, ARC.toss));
      one.mesh.rotateZ(seconds * 9);
      if (part < 1) return true;
      splashes.plop(one.to.x, one.to.z, 0.55);
      this.forget(one.mesh);
      return false;
    });
  }

  private forget(mesh: THREE.Mesh) {
    mesh.removeFromParent();
    disposeTree(mesh);
  }

  dispose() {
    for (const { mesh } of this.thrown) this.forget(mesh);
    if (this.prize) this.forget(this.prize);
    this.line.dispose();
    this.rod.removeFromParent();
    this.root.removeFromParent();
  }
}
