import * as THREE from 'three';

import { tinted } from './daylight';
import type { Vector } from './sculpt';

const COLORS = ['#f2702e', '#ffa53b', '#ffe38a'];
const PROFILE = [
  [0, 0],
  [0.3, 0.12],
  [0.34, 0.3],
  [0.2, 0.62],
  [0.07, 0.9],
  [0, 1.05],
].map(([x = 0, y = 0]) => new THREE.Vector2(x, y));

/** Three flickering flames inside each other, about a metre high. */
export class Flames {
  readonly root = new THREE.Group();
  private flames: THREE.Mesh<THREE.BufferGeometry, THREE.MeshBasicMaterial>[];

  constructor() {
    this.flames = COLORS.map((color, i) => {
      const size = 1 - i * 0.27;
      const geometry = new THREE.LatheGeometry(new THREE.SplineCurve(PROFILE).getPoints(14), 9).scale(size, size, size);
      const flame = new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.82 }));
      // The smaller, brighter flames are inside, so they have to be drawn over the outer one
      flame.renderOrder = i + 1;
      flame.material.depthWrite = false;
      return flame;
    });
    this.root.add(...this.flames);
  }

  update(time: number) {
    this.flames.forEach((flame, i) => {
      const flicker = Math.sin(time * (9 + i * 2.3) + i * 2) * 0.12 + Math.sin(time * (5.3 + i)) * 0.08;
      flame.scale.set(1 - flicker * 0.5, 1 + flicker, 1 - flicker * 0.5);
      flame.rotation.y = time * (0.6 + i * 0.3);
    });
  }

  dispose() {
    this.root.removeFromParent();
    for (const { geometry, material } of this.flames) {
      geometry.dispose();
      material.dispose();
    }
  }
}

/** How long a tail burns, and how long it smokes after that, in seconds. */
export const BURN_SECONDS = 3.4;
/** How long the wagging tail takes to put it out, at the end of that. */
const FADE_SECONDS = 1.3;
const SMOKE_SECONDS = 1.3;
const FLAME_SIZE = 0.42;
/** How much a flame points up, rather than along the tail. */
const UPRIGHT = 0.85;
const PUFFS = 5;

/** What a cat gets from sitting down in a campfire: a little fire on the tip of its tail, and then smoke. */
export class TailFire {
  readonly root = new THREE.Group();
  private flames = new Flames();
  private puffs: THREE.Mesh<THREE.BufferGeometry, THREE.MeshBasicMaterial>[];
  private smoke = new THREE.SphereGeometry(0.05, 8, 6);
  private way = new THREE.Quaternion();
  /** Seconds since it last touched the fire. */
  private age = Infinity;

  constructor() {
    this.puffs = Array.from({ length: PUFFS }, () => {
      const material = tinted(new THREE.MeshBasicMaterial({ color: '#77707c', transparent: true, depthWrite: false }));
      return new THREE.Mesh(this.smoke, material);
    });
    this.root.add(this.flames.root, ...this.puffs);
    this.root.visible = false;
  }

  /** Puts it on a tail, on the bone and at the spot where that one ends. */
  moveTo(bone: THREE.Object3D, spot: Vector) {
    bone.add(this.root);
    this.root.position.set(...spot);
  }

  get burning() {
    return this.age < BURN_SECONDS;
  }

  light() {
    this.age = 0;
  }

  update(time: number, seconds: number) {
    this.age += seconds;
    const smoking = this.age - BURN_SECONDS;
    this.root.visible = smoking < SMOKE_SECONDS;
    if (!this.root.visible) return;
    // Whichever way the tail points, fire and smoke go up
    this.root.quaternion.identity();
    if (this.root.parent) {
      this.root.quaternion.slerp(this.root.parent.getWorldQuaternion(this.way).invert(), UPRIGHT);
    }
    // Smaller bit by bit, flaring up again in between
    const fading = THREE.MathUtils.smoothstep(-smoking, 0, FADE_SECONDS);
    const size = fading * (1 - Math.sin(this.age * 11) * 0.3 * (1 - fading)) * FLAME_SIZE;
    this.flames.root.visible = size > 0;
    this.flames.root.scale.setScalar(Math.max(size, 0.001));
    this.flames.update(time * 1.7);
    this.puffs.forEach((puff, i) => {
      const age = (smoking + 0.2 - i * 0.14) / (SMOKE_SECONDS - 0.4);
      puff.visible = age > 0 && age < 1;
      puff.position.set(Math.sin(i * 2.1 + age * 3) * 0.05, 0.06 + age * 0.55, Math.cos(i * 2.6) * 0.03);
      puff.scale.setScalar(0.7 + age * 1.2);
      puff.material.opacity = 0.75 * (1 - age);
    });
  }

  dispose() {
    this.flames.dispose();
    this.smoke.dispose();
    for (const { material } of this.puffs) material.dispose();
  }
}
