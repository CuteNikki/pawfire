import * as THREE from 'three';

/** A group that nothing is worked out for while it's hidden. Three.js would, for every part of it in every frame. */
export class Quiet extends THREE.Group {
  override updateMatrixWorld(force?: boolean) {
    if (this.visible) super.updateMatrixWorld(force);
  }
}
