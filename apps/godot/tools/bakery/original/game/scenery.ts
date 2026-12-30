import type * as THREE from 'three';

/** Something that moves and sees to its own details. */
export interface Looking {
  look(camera: THREE.Vector3): void;
}
