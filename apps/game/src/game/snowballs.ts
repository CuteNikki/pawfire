import * as THREE from 'three';

import {
  aimAt,
  flightAt,
  isLying,
  landingOf,
  SNOWBALL,
  type Hit,
  type Place,
  type Pose,
  type Prop,
  type Throw,
} from '@campfire/shared';

import type { Cat } from './cat';
import { tinted } from './daylight';
import { land } from './here';
import { turn } from './remote-motion';
import { shapes, snow } from './snow';
import { outline, outlined } from './toon';

/** How big someone is for a snowball, in metres: around their middle, and up to the top of them standing and lying. */
const BODY = { wide: 0.34, tall: 1.15, flat: 0.5 };
/** Whom it helps to aim at: this far away in metres, and this far beside where the player looks, in radians and metres. */
const HELP = { far: 24, aside: 0.13, wide: 0.5 };
/** Where on them, in metres above their feet. */
const CHEST = 0.75;
/** How steep it goes when the camera looks at the player as it usually does, and how that changes with it, in radians. */
const STEEP = { usual: 0.2, pitch: 0.3, share: 0.75, min: -0.35, max: 0.95 };
/** The dots that show where it would go, and how far apart they are, in seconds. */
const DOTS = { most: 24, every: 0.06, size: 0.026 };
/** The ring around where it would land, and how much bigger it is around the feet of someone, in metres. */
const RING = 0.17;
const AROUND_FEET = 2.3;
const AIM_COLOR = '#ff9d4d';

/** One that comes closer is heard this long before it's closest, in seconds. That's when its sound is the loudest. */
const COMING = 0.55;
/** Those that don't get this much closer aren't, in metres, and from which side it comes is how it was so long before, in seconds. */
const CLOSER = 1.5;
const BEFORE = 0.15;
/** How exactly it's worked out when one is closest, in seconds. */
const STEP = 0.02;

interface Flying {
  id: string;
  thrown: Throw;
  /** Below 0 until it leaves the paw. */
  time: number;
  end: { time: number; at: Place; hit: Hit };
  /** Whether it was heard coming, or never will be. */
  isHeard: boolean;
  mesh: THREE.Object3D;
}

/** Someone who can be hit. */
interface Target {
  cat: Cat;
  pose: Pose;
}

/** Where a throw begins, for someone who will be there when it leaves their paw. */
export function pawOf({ x, y, z }: Place, yaw: number, { vx, vz }: { vx: number; vz: number }): Place {
  const [sin, cos] = [Math.sin(yaw), Math.cos(yaw)];
  const { ahead, aside, high, windUp } = SNOWBALL;
  return {
    x: x + sin * ahead - cos * aside + vx * windUp,
    y: y + high,
    z: z + cos * ahead + sin * aside + vz * windUp,
  };
}

/**
 * How to throw for where the player looks: at whoever is there, where they will be by then, or else straight on, further
 * the higher the camera looks. `yaw` is the way it looks and `pitch` how far down.
 */
export function aim(
  from: Place,
  yaw: number,
  pitch: number,
  targets: Iterable<Target>,
): { velocity: Place; target: Pose | null } {
  let best: { velocity: Place; target: Pose } | null = null;
  let least = Infinity;
  for (const { cat, pose } of targets) {
    const [dx, dz] = [pose.x - from.x, pose.z - from.z];
    const far = Math.hypot(dx, dz);
    const beside = Math.abs(turn(yaw, Math.atan2(dx, dz)));
    if (far > HELP.far || beside > HELP.aside + HELP.wide / Math.max(far, 0.5) || beside > 1) continue;
    const matters = beside * far + far * 0.15;
    if (matters >= least) continue;
    const high = isLying(cat.currentEmote) ? BODY.flat / 2 : CHEST;
    let time = far / SNOWBALL.speed;
    let velocity: Place | null = null;
    for (let i = 0; i < 2; i++) {
      const ahead = pose.speed * (time + SNOWBALL.windUp);
      const to = { x: pose.x + Math.sin(pose.yaw) * ahead, y: pose.y + high, z: pose.z + Math.cos(pose.yaw) * ahead };
      velocity = aimAt(from, to);
      if (!velocity) break;
      time = Math.hypot(to.x - from.x, to.z - from.z) / Math.hypot(velocity.x, velocity.z);
    }
    if (!velocity) continue;
    best = { velocity, target: pose };
    least = matters;
  }
  if (best) return best;
  const { usual, pitch: middle, share, min, max } = STEEP;
  const up = THREE.MathUtils.clamp(usual + (middle - pitch) * share, min, max);
  const flat = Math.cos(up) * SNOWBALL.speed;
  const velocity = { x: Math.sin(yaw) * flat, y: Math.sin(up) * SNOWBALL.speed, z: Math.cos(yaw) * flat };
  return { velocity, target: null };
}

/** When one is closest to a spot from `since` on, in seconds after it left the paw, and how far away it is then, in metres. */
export function closestTo({ x, y, z }: Place, thrown: Throw, since: number, until: number) {
  let closest = { time: since, away: Infinity };
  for (let time = since; time <= until; time += STEP) {
    const at = flightAt(thrown, time);
    const away = Math.hypot(at.x - x, at.y - y, at.z - z);
    if (away < closest.away) closest = { time, away };
  }
  return closest;
}

/** Whether a ball at a spot touches someone. */
function touches({ x, y, z }: Place, { cat }: Target) {
  const { position } = cat.root;
  const tall = isLying(cat.currentEmote) ? BODY.flat : BODY.tall + cat.taller;
  const up = y - position.y;
  return (
    up > -0.05 &&
    up < tall + SNOWBALL.radius &&
    Math.hypot(x - position.x, z - position.z) < BODY.wide + SNOWBALL.radius
  );
}

/** All snowballs in the air, and where the player's next one would go. */
export class Snowballs {
  readonly root = new THREE.Group();
  private flying: Flying[] = [];
  private paint = tinted(new THREE.MeshBasicMaterial({ color: AIM_COLOR, transparent: true, opacity: 0.9 }));
  private dots = new THREE.InstancedMesh(new THREE.SphereGeometry(DOTS.size, 8, 6), this.paint, DOTS.most);
  private ring = new THREE.Mesh(new THREE.TorusGeometry(RING, 0.014, 6, 32).rotateX(-Math.PI / 2), this.paint);
  private helper = new THREE.Matrix4();

  /** One of the player's own hit someone. */
  onHit: (to: string) => void = () => {};
  /** One ended somewhere else, going that way. */
  onLand: (at: Place, hit: Hit, way: THREE.Vector3) => void = () => {};
  /** One left a paw. */
  onThrow: (at: Place) => void = () => {};
  /** Someone else's comes `from` somewhere and gets close to the player. The first `skip` seconds of that are over. */
  onComing: (closest: Place, from: Place, skip: number) => void = () => {};

  constructor() {
    this.dots.frustumCulled = false;
    this.dots.count = 0;
    this.dots.visible = this.ring.visible = false;
    this.root.add(this.dots, this.ring);
  }

  /** `others` are more things on the island that it can hit. */
  add(id: string, thrown: Throw, others: readonly Prop[]) {
    const mesh = outlined(shapes().ball, snow, outline);
    mesh.visible = false;
    this.root.add(mesh);
    const end = landingOf(land, thrown, others);
    this.flying.push({ id, thrown, time: -SNOWBALL.windUp, end, isHeard: false, mesh });
  }

  /** One of theirs hit someone, so it doesn't fly on. Returns the way it went. */
  end(id: string) {
    const ball = this.flying.find((one) => one.id === id);
    if (!ball) return null;
    this.remove(ball);
    return this.wayOf(ball);
  }

  private wayOf({ thrown: { velocity }, time }: Flying) {
    return new THREE.Vector3(velocity.x, velocity.y - SNOWBALL.gravity * Math.max(0, time), velocity.z);
  }

  private remove(ball: Flying) {
    ball.mesh.removeFromParent();
    this.flying = this.flying.filter((one) => one !== ball);
  }

  private listenFor(ball: Flying, ears: Place) {
    const { thrown, end, time } = ball;
    const since = Math.max(0, time);
    const closest = closestTo(ears, thrown, since, end.time);
    if (closest.time - time > COMING) return;
    ball.isHeard = true;
    const now = flightAt(thrown, since);
    if (Math.hypot(now.x - ears.x, now.y - ears.y, now.z - ears.z) - closest.away < CLOSER) return;
    const from = flightAt(thrown, Math.max(0, closest.time - BEFORE));
    this.onComing(flightAt(thrown, closest.time), from, COMING - (closest.time - time));
  }

  clear() {
    for (const ball of this.flying) this.remove(ball);
    this.preview(null, []);
  }

  /** `mine` is the player's id, who sees best whom they hit. */
  update(seconds: number, mine: string, targets: ReadonlyMap<string, Target>) {
    for (const ball of this.flying) {
      const before = ball.time;
      ball.time += seconds;
      const me = targets.get(mine);
      if (me && ball.id !== mine && !ball.isHeard) this.listenFor(ball, me.cat.root.position);
      if (ball.time < 0) continue;
      if (before < 0) this.onThrow(ball.thrown.from);
      const until = Math.min(ball.time, ball.end.time);
      if (ball.id === mine) {
        // Every few centimetres, however long the frame was
        for (let time = Math.max(0, before); time <= until; time += 0.006) {
          const at = flightAt(ball.thrown, time);
          const hit = [...targets].find(([id, target]) => id !== mine && touches(at, target));
          if (!hit) continue;
          this.onHit(hit[0]);
          break;
        }
        if (!this.flying.includes(ball)) continue;
      }
      if (ball.time >= ball.end.time) {
        this.remove(ball);
        this.onLand(ball.end.at, ball.end.hit, this.wayOf(ball));
        continue;
      }
      const { x, y, z } = flightAt(ball.thrown, ball.time);
      ball.mesh.visible = true;
      ball.mesh.position.set(x, y, z);
      ball.mesh.rotation.set(ball.time * 9, 0, ball.time * 6);
    }
  }

  /** Shows where one would go that's thrown like this, and who is there. */
  preview(aimed: { thrown: Throw; target: Pose | null } | null, others: readonly Prop[]) {
    this.dots.visible = this.ring.visible = aimed !== null;
    if (!aimed) return;
    const { thrown, target } = aimed;
    const end = landingOf(land, thrown, others);
    let count = 0;
    for (let time = DOTS.every; time < end.time && count < DOTS.most; time += DOTS.every) {
      const { x, y, z } = flightAt(thrown, time);
      // Smaller and smaller on the way
      const size = 1 - (count / DOTS.most) * 0.5;
      this.dots.setMatrixAt(count++, this.helper.makeScale(size, size, size).setPosition(x, y, z));
    }
    this.dots.count = count;
    this.dots.instanceMatrix.needsUpdate = true;
    const { x, y, z } = target ?? end.at;
    this.ring.visible = target !== null || end.hit === 'solid';
    this.ring.position.set(x, y + 0.03, z);
    this.ring.scale.setScalar(target ? AROUND_FEET : 1);
  }

  dispose() {
    this.clear();
    for (const mesh of [this.dots, this.ring]) mesh.geometry.dispose();
    this.dots.dispose();
    this.paint.dispose();
  }
}
