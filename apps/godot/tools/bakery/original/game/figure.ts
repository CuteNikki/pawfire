import * as THREE from 'three';

import type { Field } from './sculpt';

/** A part of someone: a shape as seen from what moves it, and how far it gets from there at most, in metres. */
export interface Limb {
  on: THREE.Object3D;
  field: Field;
  reach: number;
}

/** How far a character gets from halfway between its hips and its head in any pose, in metres: up to the tips of long ears. */
export const REACH = 1.1;
/** How far to both sides to look for which way is out of a shape, in metres. */
const NUDGE = 0.004;
/** From how many sides to look how far a shape gets, and how much to add for what's between them and for squashing. */
const SIDES = { count: 80, more: 1.15 };

/** How far a shape gets from where it's seen from, in metres, if that's less than one. */
export function reachOf(field: Field) {
  let most = 0;
  for (let i = 0; i < SIDES.count; i++) {
    const y = 1 - ((i + 0.5) / SIDES.count) * 2;
    const [flat, turn] = [Math.sqrt(1 - y * y), i * Math.PI * (3 - Math.sqrt(5))];
    most = Math.max(most, 1 - field(Math.sin(turn) * flat, y, Math.cos(turn) * flat));
  }
  return most * SIDES.more;
}

const local = new THREE.Vector3();
const closest = new THREE.Vector3();

/** Someone's shape in the pose they have, for what has to stay out of it. */
export class Figure {
  private limbs: (Limb & { back: THREE.Matrix4; at: THREE.Vector3 })[];
  private middle = new THREE.Vector3();
  /** What isn't known yet about the pose they have now. */
  private isNew = { middle: true, limbs: true };

  constructor(
    private hips: THREE.Object3D,
    private head: THREE.Object3D,
    limbs: readonly Limb[],
  ) {
    this.limbs = limbs.map((limb) => ({ ...limb, back: new THREE.Matrix4(), at: new THREE.Vector3() }));
  }

  /** Has to be told whenever the pose changes. */
  move() {
    this.isNew.middle = this.isNew.limbs = true;
  }

  /** Only once for each pose, and only for those who have something close to them. */
  private follow() {
    this.isNew.limbs = false;
    for (const { on, back, at } of this.limbs) {
      back.copy(on.matrixWorld).invert();
      at.setFromMatrixPosition(on.matrixWorld);
    }
  }

  /**
   * How far a spot is from them in metres, and below 0 inside. From further away than `within` it's Infinity, which
   * takes no time to find out. `way` becomes the direction that leads straight away from them.
   */
  awayFrom(spot: THREE.Vector3, within: number, way?: THREE.Vector3) {
    if (this.isNew.middle) {
      this.isNew.middle = false;
      const head = local.setFromMatrixPosition(this.head.matrixWorld);
      this.middle.setFromMatrixPosition(this.hips.matrixWorld).lerp(head, 0.5);
    }
    if (this.middle.distanceToSquared(spot) > (REACH + within) ** 2) return Infinity;
    if (this.isNew.limbs) this.follow();
    let [least, nearest]: [number, Limb | null] = [within, null];
    for (const limb of this.limbs) {
      const far = limb.reach + Math.max(0, least);
      if (limb.at.distanceToSquared(spot) > far * far) continue;
      local.copy(spot).applyMatrix4(limb.back);
      const distance = limb.field(local.x, local.y, local.z);
      if (distance >= least) continue;
      [least, nearest] = [distance, limb];
      closest.copy(local);
    }
    if (!nearest) return Infinity;
    if (way) {
      const { on, field } = nearest;
      const { x, y, z } = closest;
      way
        .set(
          field(x + NUDGE, y, z) - field(x - NUDGE, y, z),
          field(x, y + NUDGE, z) - field(x, y - NUDGE, z),
          field(x, y, z + NUDGE) - field(x, y, z - NUDGE),
        )
        .transformDirection(on.matrixWorld);
    }
    return least;
  }
}
