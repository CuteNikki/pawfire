import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { HUB_PLAYERS } from '@campfire/shared';

import { castShadows } from './casters';
import type { Cat } from './cat';

/** From how many metres away on a cat's shadow is only this, and in a crowd. */
const FROM = { usual: 16, crowded: 7 };

const ball = (at: readonly [number, number, number], size: readonly [number, number, number]) =>
  new THREE.SphereGeometry(1, 10, 7).scale(...size).translate(...at);
/** Seen from its joints, in metres. */
const SHAPES = {
  head: () =>
    mergeGeometries([
      ball([0, 0.03, 0], [0.39, 0.31, 0.3]),
      ...[-1, 1].map((side) =>
        new THREE.ConeGeometry(0.12, 0.3, 6).rotateZ(-side * 0.3).translate(side * 0.25, 0.4, 0),
      ),
    ]),
  hips: () => ball([0, 0.05, 0], [0.19, 0.26, 0.17]),
} as const;
type Joint = keyof typeof SHAPES;

/**
 * The shadows of all cats that aren't close, as a head and a body each. Theirs would have to be drawn part by part for
 * every side of every light, and these are drawn all at once.
 */
export class FarShadows {
  readonly root = new THREE.Group();
  private meshes: Record<Joint, THREE.InstancedMesh>;

  constructor() {
    // Only the lights see them
    const unseen = new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false });
    const make = (joint: Joint) => {
      const mesh = new THREE.InstancedMesh(SHAPES[joint](), unseen, HUB_PLAYERS);
      mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      // They are wherever their cats are
      mesh.frustumCulled = false;
      castShadows(mesh);
      this.root.add(mesh);
      return mesh;
    };
    this.meshes = { head: make('head'), hips: make('hips') };
  }

  /** Whether a cat this far away from the camera has one of these. */
  static isFor(distance: number, crowded: boolean) {
    return distance > (crowded ? FROM.crowded : FROM.usual);
  }

  /** For all cats without a shadow of their own. */
  update(cats: Iterable<Cat>) {
    let count = 0;
    for (const cat of cats) {
      const { root } = cat;
      if (!root.visible || !root.shadowless || count === HUB_PLAYERS) continue;
      for (const joint of Object.keys(this.meshes) as Joint[]) this.meshes[joint].setMatrixAt(count, cat.joint(joint));
      count++;
    }
    for (const mesh of Object.values(this.meshes)) {
      mesh.count = count;
      mesh.visible = count > 0;
      mesh.instanceMatrix.needsUpdate = true;
    }
  }

  dispose() {
    for (const mesh of Object.values(this.meshes)) {
      mesh.geometry.dispose();
      mesh.dispose();
    }
    (this.meshes.head.material as THREE.Material).dispose();
  }
}
