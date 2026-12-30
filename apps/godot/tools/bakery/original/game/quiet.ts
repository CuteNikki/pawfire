import * as THREE from 'three';

/** A group that nothing is worked out for while it's hidden or at rest. Three.js would, for every part of it in every frame. */
export class Quiet extends THREE.Group {
  /** Whether nothing about it has changed since the last picture. */
  rests = false;
  /** Whether something else casts its shadow. */
  shadowless = false;

  override updateMatrixWorld(force?: boolean) {
    if (this.visible && !this.rests) super.updateMatrixWorld(force);
  }
}
