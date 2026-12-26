import * as THREE from 'three';

import type { Pose } from '@campfire/shared';

import { SINKING, splashing } from './cat-poses';
import { isLeftOut } from './chosen';
import { tinted } from './daylight';
import { land } from './here';
import { makeWakeMaterial, Wake } from './wake';
import type { Soaked } from './wet';

const RINGS = 28;
const DROPS = 320;
/** How long a ring takes to fade, in seconds. */
const RING_LIFE = 1.3;
const GRAVITY = 9;
/** How fast bubbles rise, in m/s, and how long they last on the water, in seconds. */
const BUBBLE = { speed: 0.9, lasts: 0.35 };
/** Drops a second from wet fur, how many more when it's shaken, and from how far up, in metres. */
const DROPS_FROM: Record<Soaked, { drips: number; flung: number; top: number }> = {
  feet: { drips: 4, flung: 45, top: 0.14 },
  belly: { drips: 9, flung: 95, top: 0.5 },
  all: { drips: 14, flung: 130, top: 1.1 },
};
/** Just above the sea, for rings to lie on it. */
const SURFACE = 0.015;
/** How often someone who stands in the water makes a ring, in seconds. */
const EVERY = 1.5;
/** How many of them someone makes a second who walks through a hot spring. */
const RIPPLES = 5;
/** How fast someone has to come down to make a splash, in m/s. */
const HARD = 1.5;

/**
 * What a puddle does under one foot, and under all of someone who jumps into it: how many drops, how fast they fly up and to
 * the sides in m/s, how big they are, and how wide the ring gets, in metres.
 */
const CROWN = {
  foot: { drops: 5, up: 0.9, out: 0.7, big: 0.016, ring: 0.22 },
  jump: { drops: 95, up: 3.6, out: 2.5, big: 0.038, ring: 1 },
};

/** Whether there's water at a spot. */
const isWet = (x: number, z: number) => land.terrainHeight(x, z) < -0.04;

/** Rings and trails on the water, and drops in the air. */
export class Splashes {
  readonly root = new THREE.Group();
  private ringShape = new THREE.RingGeometry(0.86, 1, 28).rotateX(-Math.PI / 2);
  private rings = Array.from({ length: RINGS }, () => {
    const material = tinted(new THREE.MeshBasicMaterial({ color: '#f7fffb', transparent: true, depthWrite: false }));
    const mesh = new THREE.Mesh(this.ringShape, material);
    mesh.visible = false;
    // After the sea, which it lies on
    mesh.renderOrder = 1;
    return { mesh, age: RING_LIFE, size: 1 };
  });
  private drops = new THREE.InstancedMesh(
    new THREE.SphereGeometry(1, 7, 5),
    tinted(new THREE.MeshBasicMaterial({ color: '#dff6f4' })),
    DROPS,
  );
  private flying = Array.from({ length: DROPS }, () => ({
    at: new THREE.Vector3(),
    speed: new THREE.Vector3(),
    size: 0,
    /** For a bubble, how long it stays on the water before it bursts, in seconds. */
    bubble: 0,
  }));
  private nextRing = 0;
  private nextDrop = 0;
  /** Parts of a drop that are still to leave someone's fur. */
  private toFling = 0;
  private helper = new THREE.Object3D();
  /** Everyone who was seen in or over the water a moment ago. */
  private seen = new Map<string, { y: number; wet: boolean; warm: boolean; next: number }>();
  private wakeMaterial = makeWakeMaterial();
  /** The trail everyone in the water makes. */
  private wakes = new Map<string, Wake>();
  /** Trails that nobody makes any longer. */
  private oldWakes = new Set<Wake>();

  /** Hears when something falls into the water. */
  onPlop: (at: Pick<Pose, 'x' | 'y' | 'z'>, size: number) => void = () => {};
  /** Someone jumps or falls into water that is so deep, up to 1 for the hardest. */
  onJumpIn: (at: Pick<Pose, 'x' | 'y' | 'z'>, depth: number, strength: number) => void = () => {};

  constructor() {
    this.drops.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.drops.frustumCulled = false;
    // Never seen, but it has the graphics card ready for the first trail
    const { mesh } = new Wake(this.wakeMaterial, SURFACE);
    mesh.visible = false;
    this.root.add(this.drops, mesh, ...this.rings.map((ring) => ring.mesh));
  }

  /** A ring that grows to `size` metres, on the sea or on water that's higher up. */
  ring(x: number, z: number, size: number, y = 0) {
    const ring = this.rings[this.nextRing++ % RINGS];
    if (!ring) return;
    Object.assign(ring, { age: 0, size });
    ring.mesh.position.set(x, y + SURFACE, z);
  }

  /** One to throw into the air, or null if it's left out. */
  private newDrop() {
    return isLeftOut() ? null : (this.flying[this.nextDrop++ % DROPS] ?? null);
  }

  /** Drops flying off a spot, up to `speed` metres a second. */
  spray(x: number, y: number, z: number, count: number, speed: number) {
    for (let i = 0; i < count; i++) {
      const drop = this.newDrop();
      if (!drop) continue;
      const turn = Math.random() * Math.PI * 2;
      const out = Math.random() * speed * 0.6;
      drop.at.set(x + Math.cos(turn) * 0.1, y, z + Math.sin(turn) * 0.1);
      drop.speed.set(Math.cos(turn) * out, speed * (0.4 + Math.random() * 0.6), Math.sin(turn) * out);
      drop.size = 0.014 + Math.random() * 0.018;
      drop.bubble = 0;
    }
  }

  /** Someone in deep water, for `time` seconds: paws beating it up, and bubbles once they're going under. */
  struggle(x: number, y: number, z: number, time: number, seconds: number) {
    const strength = splashing(time);
    if (Math.random() < seconds * 16 * strength) {
      const turn = Math.random() * Math.PI * 2;
      const [px, pz] = [x + Math.cos(turn) * 0.38, z + Math.sin(turn) * 0.38];
      this.spray(px, SURFACE, pz, 4, 1.9);
      this.ring(px, pz, 0.35);
    }
    if (time < SINKING.down || Math.random() > seconds * 14) return;
    const drop = this.newDrop();
    if (!drop) return;
    drop.at.set(x + (Math.random() - 0.5) * 0.35, Math.min(-0.05, y + 0.8), z + (Math.random() - 0.5) * 0.35);
    drop.size = 0.022 + Math.random() * 0.03;
    drop.bubble = BUBBLE.lasts * (0.5 + Math.random());
  }

  /** Water leaving someone's fur: it drips down, and flies off to all sides when they shake themselves, up to 1. */
  fling(x: number, y: number, z: number, soaked: Soaked, shaking: number, seconds: number) {
    const { drips, flung, top } = DROPS_FROM[soaked];
    this.toFling += seconds * (drips + shaking * flung);
    for (; this.toFling >= 1; this.toFling--) {
      const drop = this.newDrop();
      if (!drop) continue;
      const turn = Math.random() * Math.PI * 2;
      const [dx, dz] = [Math.cos(turn), Math.sin(turn)];
      const speed = shaking * (1.2 + Math.random() * 1.8);
      // The head is wider than the rest
      const up = top * (0.14 + Math.random() * 0.86);
      const from = up > 0.6 ? 0.3 : 0.2;
      drop.at.set(x + dx * from, y + up, z + dz * from);
      // Off along the way it turns
      drop.speed.set((dx - dz * 0.6) * speed, shaking * (0.4 + Math.random() * 1.2), (dz + dx * 0.6) * speed);
      drop.size = 0.012 + Math.random() * 0.014;
      drop.bubble = 0;
    }
  }

  /** How high the water is at a spot: that of a hot spring, or the sea. */
  private waterAt(x: number, z: number) {
    const y = land.terrainHeight(x, z);
    const spring = land.inSpring({ x, y, z });
    return spring > 0 ? y + spring : 0;
  }

  /** Something falls into the water, as big as `size`, where 1 is a cat. */
  plop(x: number, z: number, size: number) {
    this.onPlop({ x, y: this.waterAt(x, z), z }, size);
    this.rise(x, z, size);
  }

  /** The water makes room for what falls into it. */
  private rise(x: number, z: number, size: number) {
    const y = this.waterAt(x, z);
    this.ring(x, z, 1.3 * size, y);
    this.ring(x, z, 0.75 * size, y);
    this.spray(x, y + SURFACE, z, Math.round(22 * size), 1.2 + 2.2 * size);
  }

  /** A foot comes down in a puddle, or all of someone, up to 1 for the hardest. */
  puddle({ x, y, z }: Pick<Pose, 'x' | 'y' | 'z'>, strength: number) {
    const { foot, jump } = CROWN;
    const [drops, up, out, big, ring] = (['drops', 'up', 'out', 'big', 'ring'] as const).map((what) =>
      THREE.MathUtils.lerp(foot[what], jump[what], strength),
    ) as [number, number, number, number, number];
    this.ring(x, z, ring, y);
    if (strength > 0.5) this.ring(x, z, ring * 0.55, y);
    // Most of it is pushed away to the sides, and a little goes straight up
    for (let i = 0; i < drops; i++) {
      const drop = this.newDrop();
      if (!drop) continue;
      const turn = Math.random() * Math.PI * 2;
      const [dx, dz] = [Math.cos(turn), Math.sin(turn)];
      const wide = 0.35 + 0.65 * Math.random();
      drop.at.set(x + dx * 0.16, y + SURFACE, z + dz * 0.16);
      drop.speed.set(dx * out * wide, up * (0.35 + 0.65 * Math.random()) * (1.25 - 0.5 * wide), dz * out * wide);
      drop.size = big * (0.4 + 0.6 * Math.random());
      drop.bubble = 0;
    }
  }

  /** The water around everyone who is in it. */
  follow(cats: ReadonlyMap<string, Pick<Pose, 'x' | 'y' | 'z' | 'speed'>>, seconds: number) {
    for (const id of this.seen.keys()) {
      if (cats.has(id)) continue;
      this.seen.delete(id);
      this.leaveWake(id);
    }
    for (const [id, { x, y, z, speed }] of cats) {
      const wet = y < -0.02 && isWet(x, z);
      const last = this.seen.get(id) ?? { y, wet, warm: false, next: 0 };
      const falls = seconds > 0 ? (last.y - y) / seconds : 0;
      if (wet && !last.wet && falls > HARD) {
        const strength = Math.min(1, falls / 6);
        this.onJumpIn({ x, y: 0, z }, -land.terrainHeight(x, z), strength);
        this.rise(x, z, strength);
      }
      const warm = land.inSpring({ x, y, z });
      if (warm > 0 && !last.warm && falls > HARD) {
        const [top, strength] = [{ x, y: y + warm, z }, Math.min(1, falls / 6)];
        this.onJumpIn(top, land.inSpring({ x, y: land.terrainHeight(x, z), z }), strength);
        this.puddle(top, strength);
      }
      const moving = speed > 0.1;
      // Starting a moment after it stops
      last.next = moving ? 0.3 : last.next - seconds;
      if (warm > 0 && (last.next <= 0 || (moving && Math.random() < seconds * RIPPLES))) {
        this.ring(x, z, moving ? 0.3 : 0.42, y + warm);
        last.next = EVERY;
      }
      if (wet && y > -1) {
        if (last.next <= 0) {
          this.ring(x, z, 0.42);
          last.next = EVERY;
        }
        const wake = this.wakes.get(id) ?? this.startWake(id);
        wake.follow(x, z, moving, seconds);
        wake.update(seconds, { x, z });
      } else this.leaveWake(id);
      this.seen.set(id, Object.assign(last, { y, wet, warm: warm > 0 }));
    }
  }

  private startWake(id: string) {
    const wake = new Wake(this.wakeMaterial, SURFACE);
    this.wakes.set(id, wake);
    this.root.add(wake.mesh);
    return wake;
  }

  /** What's left of a trail fades on its own. */
  private leaveWake(id: string) {
    const wake = this.wakes.get(id);
    if (!wake) return;
    this.wakes.delete(id);
    this.oldWakes.add(wake);
  }

  update(seconds: number) {
    for (const wake of this.oldWakes) {
      wake.update(seconds, null);
      if (!wake.isGone) continue;
      wake.dispose();
      this.oldWakes.delete(wake);
    }
    for (const ring of this.rings) {
      ring.age += seconds;
      const part = ring.age / RING_LIFE;
      ring.mesh.visible = part < 1;
      if (part >= 1) continue;
      ring.mesh.scale.setScalar(ring.size * (0.25 + 0.75 * (1 - (1 - part) ** 2)));
      ring.mesh.material.opacity = 0.75 * (1 - part);
    }
    this.drops.visible = this.flying.some(({ size }) => size > 0);
    if (!this.drops.visible) return;
    this.flying.forEach((drop, i) => {
      if (drop.bubble > 0) {
        if (drop.at.y < SURFACE) drop.at.y = Math.min(SURFACE, drop.at.y + BUBBLE.speed * seconds);
        else drop.bubble -= seconds;
        if (drop.bubble <= 0) {
          this.ring(drop.at.x, drop.at.z, 0.16);
          drop.size = drop.bubble = 0;
        }
      } else if (drop.size > 0) {
        drop.speed.y -= GRAVITY * seconds;
        drop.at.addScaledVector(drop.speed, seconds);
        if (drop.at.y < Math.max(0, land.terrainHeight(drop.at.x, drop.at.z))) drop.size = 0;
      }
      this.helper.position.copy(drop.at);
      this.helper.scale.setScalar(drop.size);
      this.helper.updateMatrix();
      this.drops.setMatrixAt(i, this.helper.matrix);
    });
    this.drops.instanceMatrix.needsUpdate = true;
  }

  dispose() {
    for (const wake of [...this.wakes.values(), ...this.oldWakes]) wake.dispose();
    this.wakeMaterial.dispose();
    this.ringShape.dispose();
    for (const { mesh } of this.rings) mesh.material.dispose();
    this.drops.geometry.dispose();
    (this.drops.material as THREE.Material).dispose();
    this.drops.dispose();
  }
}
