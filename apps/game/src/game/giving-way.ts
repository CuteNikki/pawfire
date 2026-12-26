import * as THREE from 'three';

import { isChanged, WHOLE } from './scatter';
import { isLineMaterial, outlineLike } from './toon';

/** What's this close to the camera may give way to it, in metres, or this far aside for each metre on the way to the player. */
const AROUND = { camera: 1.6, aside: 0.45 };
/** How far something may be from where it was made, as the wind moves it, in metres. */
const SWAYS = 0.5;

interface Thing {
  mesh: THREE.Mesh;
  /** With holes for the player to be seen, and without. */
  clear: THREE.Material;
  whole: THREE.Material;
  sphere: THREE.Sphere;
}

/** The same material for where nobody is behind it. */
function wholeLike(clear: THREE.Material) {
  const whole = isLineMaterial(clear) ? outlineLike(clear) : clear.clone();
  whole.onBeforeCompile = clear.onBeforeCompile;
  whole.customProgramCacheKey = clear.customProgramCacheKey;
  whole.defines = { ...clear.defines, [WHOLE]: '' };
  return whole;
}

function sphereOf(mesh: THREE.Mesh) {
  // That of copies goes around all of them
  const bounded = mesh instanceof THREE.InstancedMesh ? mesh : mesh.geometry;
  if (!bounded.boundingSphere) bounded.computeBoundingSphere();
  const around = bounded.boundingSphere;
  const sphere = (around ?? new THREE.Sphere()).clone().applyMatrix4(mesh.matrixWorld);
  sphere.radius += SWAYS;
  return sphere;
}

/** Whether something may be between the camera and the player, or right in front of the camera. */
export function isInTheWay({ center, radius }: THREE.Sphere, camera: THREE.Vector3, eyes: THREE.Vector3) {
  const [x, y, z] = [eyes.x - camera.x, eyes.y - camera.y, eyes.z - camera.z];
  const length = Math.hypot(x, y, z) || 1;
  const [dx, dy, dz] = [center.x - camera.x, center.y - camera.y, center.z - camera.z];
  const along = Math.min(length, Math.max(0, (dx * x + dy * y + dz * z) / length));
  const part = along / length;
  const away = Math.hypot(dx - x * part, dy - y * part, dz - z * part);
  return away < radius + Math.max(AROUND.camera, along * AROUND.aside);
}

/**
 * Has only what may be in the way made of materials with holes for the player. Whatever can have holes has to be worked
 * out for every pixel, also behind something else, while the graphics chips of phones skip what's hidden otherwise.
 */
export class GivingWay {
  private things: Thing[] = [];

  /** Everything in `root` that gives way to the player, and stays where it is. */
  constructor(root: THREE.Object3D) {
    root.updateWorldMatrix(true, true);
    const wholes = new Map<THREE.Material, THREE.Material>();
    root.traverse((part) => {
      if (!(part instanceof THREE.Mesh) || Array.isArray(part.material)) return;
      const mesh: THREE.Mesh = part;
      const clear: THREE.Material = part.material;
      if (!isChanged(clear, 'see-through')) return;
      const whole = wholes.get(clear) ?? wholeLike(clear);
      wholes.set(clear, whole);
      this.things.push({ mesh, clear, whole, sphere: sphereOf(mesh) });
    });
  }

  look(camera: THREE.Vector3, eyes: THREE.Vector3) {
    for (const { mesh, clear, whole, sphere } of this.things)
      mesh.material = isInTheWay(sphere, camera, eyes) ? clear : whole;
  }

  /** For the graphics card to get ready for both of them. */
  setAll(kind: 'clear' | 'whole') {
    for (const thing of this.things) thing.mesh.material = thing[kind];
  }

  dispose() {
    this.setAll('clear');
    for (const whole of new Set(this.things.map(({ whole }) => whole))) whole.dispose();
  }
}
