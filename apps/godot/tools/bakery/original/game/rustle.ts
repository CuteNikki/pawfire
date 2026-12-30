import * as THREE from 'three';

import type { Visitor } from './creatures';

/** How many spots push plants aside at once: the ones closest to the player. */
export const PUSHES = 10;
/** A plant that was brushed against swings for this many seconds. */
const SWING_SECONDS = 1.4;
/** Metres between two of those spots. */
const SPACING = 0.5;

/** Where plants give way: around everyone's feet, and for a moment behind them. */
export class Rustle {
  /** For the shaders: a spot, and how far to push away from it. */
  readonly pushes = { value: Array.from({ length: PUSHES }, () => new THREE.Vector4()) };
  private trail: { x: number; y: number; z: number; age: number }[] = [];
  private last = new WeakMap<Visitor, { x: number; z: number }>();
  private time = 0;

  update(seconds: number, visitors: readonly Visitor[], { x, z }: { x: number; z: number }) {
    this.time += seconds;
    for (const step of this.trail) step.age += seconds;
    this.trail = this.trail.filter(({ age }) => age < SWING_SECONDS);

    for (const visitor of visitors) {
      const last = this.last.get(visitor);
      if (last && Math.hypot(last.x - visitor.x, last.z - visitor.z) < SPACING) continue;
      this.last.set(visitor, { x: visitor.x, z: visitor.z });
      if (last) this.trail.push({ ...last, y: visitor.y, age: 0 });
    }

    const at = (spot: { x: number; y: number; z: number }, push: number) => ({
      x: spot.x,
      y: spot.y,
      z: spot.z,
      push,
      distance: Math.hypot(spot.x - x, spot.z - z),
    });
    const pushes = [
      // Whoever walks shakes them too
      ...visitors.map((visitor) => at(visitor, 1 + (visitor.still < 0.1 ? Math.sin(this.time * 24) * 0.25 : 0))),
      ...this.trail.map((step) => at(step, Math.sin(step.age * 15) * Math.exp(-step.age * 3) * 0.7)),
    ];
    pushes.sort((a, b) => a.distance - b.distance);
    this.pushes.value.forEach((value, i) => {
      const spot = pushes[i];
      if (spot) value.set(spot.x, spot.y, spot.z, spot.push);
      else value.set(0, 0, 0, 0);
    });
  }
}
