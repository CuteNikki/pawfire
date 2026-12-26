import * as THREE from 'three';

import { castShadows } from './casters';
import type { Field } from './sculpt';
import { thinner } from './toon';

const SIDES = 5;
/** How fast loose ends fall, in m/s^2, and how soon they come to rest. */
const GRAVITY = 9;
const CALM = 1.3;
/** How much the air plays with them as they move, in m/s^2 for every m/s. */
const FLUTTER = 2.6;
/** How often the pieces of a loose end are pulled back to their length in every frame. */
const ROUNDS = 14;
/** In slow frames it moves in steps of this many seconds, or it would stretch. */
const STEP = 1 / 60;
/** What's left of its speed where it lies against something. */
const GRIP = 0.6;
/** How much of the way they go along with what they hang from, rather than being dragged behind. */
const ALONG = 0.6;

/** A thin tube through some points that can move. */
export class Rope {
  readonly mesh: THREE.Mesh;
  private geometry = new THREE.BufferGeometry();
  private places: Float32Array;
  private normals: Float32Array;

  constructor(
    private count: number,
    private radius: number,
    material: THREE.Material,
    withLine = false,
  ) {
    this.places = new Float32Array(count * SIDES * 3);
    this.normals = new Float32Array(count * SIDES * 3);
    for (const [name, values] of [
      ['position', this.places],
      ['normal', this.normals],
    ] as const) {
      this.geometry.setAttribute(name, new THREE.BufferAttribute(values, 3).setUsage(THREE.DynamicDrawUsage));
    }
    const corners: number[] = [];
    for (let i = 0; i < count - 1; i++) {
      for (let side = 0; side < SIDES; side++) {
        const [a, b] = [i * SIDES + side, i * SIDES + ((side + 1) % SIDES)];
        corners.push(a, b, a + SIDES, b, b + SIDES, a + SIDES);
      }
    }
    // Both ends are closed
    for (let side = 1; side < SIDES - 1; side++) {
      const end = (count - 1) * SIDES;
      corners.push(0, side + 1, side, end, end + side, end + side + 1);
    }
    this.geometry.setIndex(corners);
    this.mesh = new THREE.Mesh(this.geometry, material);
    this.mesh.frustumCulled = false;
    if (!withLine) return;
    const line = new THREE.Mesh(this.geometry, thinner(0.8));
    line.frustumCulled = false;
    this.mesh.add(line);
    castShadows(this.mesh);
  }

  follow(points: readonly THREE.Vector3[]) {
    const [way, across, up, out] = Array.from({ length: 4 }, () => new THREE.Vector3()) as [
      THREE.Vector3,
      THREE.Vector3,
      THREE.Vector3,
      THREE.Vector3,
    ];
    // Any direction that isn't along the rope will do, as long as it stays the same
    across.set(1, 0, 0.3);
    points.slice(0, this.count).forEach((point, i) => {
      way.copy(points[i + 1] ?? point).sub(points[i - 1] ?? point);
      if (way.lengthSq() < 1e-10) way.set(0, -1, 0);
      way.normalize();
      across.addScaledVector(way, -across.dot(way));
      if (across.lengthSq() < 1e-4) across.set(way.y, way.z, way.x).addScaledVector(way, -across.dot(way));
      across.normalize();
      up.crossVectors(way, across);
      for (let side = 0; side < SIDES; side++) {
        const turn = (side / SIDES) * Math.PI * 2;
        out.copy(across).multiplyScalar(Math.cos(turn)).addScaledVector(up, Math.sin(turn));
        const at = (i * SIDES + side) * 3;
        out.toArray(this.normals, at);
        out.multiplyScalar(this.radius).add(point).toArray(this.places, at);
      }
    });
    for (const name of ['position', 'normal']) this.geometry.getAttribute(name).needsUpdate = true;
  }

  dispose() {
    this.mesh.removeFromParent();
    this.geometry.dispose();
  }
}

/** How a catch swings: how much of what the rod does gets to it, how the air holds it back, and how soon it's calm. */
const SWING = { follows: 0.45, drag: 0.5, calm: 1.9 };
/** The line gives a little: how hard it pulls back, how soon that's over, and how much of a jump gets to it. */
const SPRING = { pull: 170, calm: 5, follows: 0.3 };
/** How much a jerk on the line makes it swing, and how fast it gets over that. */
const JERK = { swing: 0.16, calm: 1.6 };
/** How far to the side it gets at most, as a share of the line, and how much longer or shorter that gets. */
const WIDEST = 0.62;
const GIVES = 0.35;

/** Closer and closer to `most`, but never there. */
const atMost = (value: number, most: number) => (value * most) / Math.hypot(most, value);

/** Something heavy on a line. However wildly the other end moves, it stays below that. */
export class Pendulum {
  /** From 0 to 1, how much it was just shaken. */
  shaken = 0;
  /** How far it is off to the side, how fast that changes, and the same for the end it hangs from. */
  private side = new THREE.Vector2();
  private speed = new THREE.Vector2();
  private top: THREE.Vector3 | null = null;
  private topSpeed = new THREE.Vector3();
  /** How much longer the line is, and how fast that changes. */
  private longer = 0;
  private stretching = 0;

  /** Hangs still, wherever it is next. */
  reset() {
    this.top = null;
  }

  /** Where it is, about `length` metres below `from`. */
  update(from: THREE.Vector3, length: number, seconds: number) {
    const { side, speed } = this;
    if (!this.top) {
      for (const each of [side, speed]) each.set(0, 0);
      this.topSpeed.set(0, 0, 0);
      this.longer = this.stretching = this.shaken = 0;
    } else if (seconds > 0) {
      this.move(from.clone().sub(this.top).divideScalar(seconds), length, seconds);
    }
    this.top = from.clone();
    // Harder and harder to push, the further it is
    const line = length + atMost(this.longer, length * GIVES);
    const shown = side.clone().setLength(atMost(side.length(), line * WIDEST));
    return new THREE.Vector3(from.x + shown.x, from.y - Math.sqrt(line ** 2 - shown.lengthSq()), from.z + shown.y);
  }

  private move(now: THREE.Vector3, length: number, seconds: number) {
    const { side, speed, topSpeed } = this;
    const change = now.clone().sub(topSpeed);
    topSpeed.copy(now);
    speed.x -= change.x * SWING.follows + now.x * SWING.drag * seconds;
    speed.y -= change.z * SWING.follows + now.z * SWING.drag * seconds;
    // Pulled up by a jump, or caught by the line after a landing: more of the way it was going already
    const jerk = Math.max(0, change.y);
    const way = speed.lengthSq() > 1e-4 ? speed.clone().normalize() : new THREE.Vector2(0.6, 0.8);
    speed.addScaledVector(way, jerk * JERK.swing);
    this.shaken = Math.min(1, (this.shaken + jerk * 0.25) * Math.exp(-JERK.calm * seconds));

    this.stretching += change.y * SPRING.follows;
    // In small steps, or slow frames would wind the spring up
    const steps = Math.max(1, Math.ceil(seconds * 120));
    const step = seconds / steps;
    for (let i = 0; i < steps; i++) {
      speed.addScaledVector(side, (-GRAVITY / length) * step).multiplyScalar(Math.exp(-SWING.calm * step));
      side.addScaledVector(speed, step);
      this.stretching = (this.stretching - this.longer * SPRING.pull * step) * Math.exp(-SPRING.calm * step);
      this.longer += this.stretching * step;
    }
  }
}

/** What a loose end hangs from: where on it, seen from the thing itself, and what it can't go through. */
interface Hold {
  at: THREE.Vector3;
  /** In metres. */
  length: number;
  thickness: number;
  solid: Field;
}

/** The end of a shoelace: it hangs down from something that moves, and swings. */
export class LooseEnd {
  private static readonly POINTS = 10;
  private points = Array.from({ length: LooseEnd.POINTS }, () => new THREE.Vector3());
  private speeds = Array.from({ length: LooseEnd.POINTS }, () => new THREE.Vector3());
  private rope: Rope;
  private started = false;
  private time = Math.random() * 10;

  constructor(
    private hold: Hold,
    material: THREE.Material,
  ) {
    this.rope = new Rope(LooseEnd.POINTS, hold.thickness, material, true);
  }

  get mesh() {
    return this.rope.mesh;
  }

  /** After `from`, which it hangs from, has moved. */
  update(from: THREE.Object3D, seconds: number) {
    const { points, speeds, hold } = this;
    from.updateWorldMatrix(true, false);
    const top = from.localToWorld(hold.at.clone());
    const piece = hold.length / (LooseEnd.POINTS - 1);
    // New, or suddenly somewhere else
    if (!this.started || (points[0]?.distanceTo(top) ?? 0) > 1.5) {
      points.forEach((point, i) => point.copy(top).setY(top.y - i * piece));
      for (const speed of speeds) speed.set(0, 0, 0);
      this.started = true;
    }
    const start = points[0]?.clone() ?? top;
    const steps = Math.min(6, Math.max(1, Math.ceil(seconds / STEP - 0.01)));
    for (let i = 1; i <= steps; i++) this.move(from, start.clone().lerp(top, i / steps), seconds / steps);
    this.rope.follow(points);
  }

  private move(from: THREE.Object3D, top: THREE.Vector3, seconds: number) {
    const { points, speeds, hold } = this;
    const piece = hold.length / (LooseEnd.POINTS - 1);
    // The air only moves it as long as what it hangs from moves
    const moving = seconds > 0 ? Math.min((points[0]?.distanceTo(top) ?? 0) / seconds, 3) : 0;
    const along = top
      .clone()
      .sub(points[0] ?? top)
      .multiplyScalar(ALONG);
    for (const [i, point] of points.entries()) if (i > 0) point.add(along);
    const before = points.map((point) => point.clone());
    const slower = Math.exp(-CALM * seconds);
    this.time += seconds;
    points.forEach((point, i) => {
      const speed = speeds[i];
      if (!speed) return;
      speed.y -= GRAVITY * seconds;
      // Waves that run down to the end
      const wave = this.time * 11 - i * 1.1;
      const push = moving * FLUTTER * seconds;
      speed.x += Math.sin(wave) * push;
      speed.y += Math.sin(wave * 0.8 + 2) * push;
      speed.z += Math.cos(wave * 1.1) * push;
      point.addScaledVector(speed.multiplyScalar(slower), seconds);
    });
    for (let round = 0; round < ROUNDS; round++) {
      points[0]?.copy(top);
      for (let i = 1; i < points.length; i++) {
        const [a, b] = [points[i - 1], points[i]];
        if (!a || !b) continue;
        const way = b.clone().sub(a);
        const off = 1 - piece / Math.max(way.length(), 1e-6);
        // The first one doesn't give way
        a.addScaledVector(way, i === 1 ? 0 : off / 2);
        b.addScaledVector(way, i === 1 ? -off : -off / 2);
      }
    }
    const touching = points.map((point, i) => i > 1 && this.pushOut(point, from));
    if (seconds > 0) {
      points.forEach((point, i) => {
        const old = before[i];
        if (!old) return;
        const speed = speeds[i]?.copy(point).sub(old).divideScalar(seconds);
        if (touching[i]) speed?.multiplyScalar(GRIP);
      });
    }
  }

  /** Off the surface of what it hangs from. Returns whether it was in the way. */
  private pushOut(point: THREE.Vector3, from: THREE.Object3D) {
    const { solid, thickness } = this.hold;
    const { x, y, z } = from.worldToLocal(point.clone());
    const inside = thickness - solid(x, y, z);
    if (inside <= 0) return false;
    const e = 0.004;
    const way = new THREE.Vector3(
      solid(x + e, y, z) - solid(x - e, y, z),
      solid(x, y + e, z) - solid(x, y - e, z),
      solid(x, y, z + e) - solid(x, y, z - e),
    );
    if (way.lengthSq() < 1e-12) return false;
    point.addScaledVector(way.normalize().transformDirection(from.matrixWorld), Math.min(inside, 0.05));
    return true;
  }

  dispose() {
    this.rope.dispose();
  }
}
