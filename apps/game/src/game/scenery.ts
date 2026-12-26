import * as THREE from 'three';

import { castWith } from './casters';
import { allowScenery, disposeWithin, pixelAt, shapeWithin } from './detail';
import { isLine, OUTLINE_WIDTH } from './toon';

/** How far off a shape may be, in metres, from the finest to the coarsest. */
const ERRORS = [0, 0.005, 0.015, 0.04] as const;
/** The same for shadows, which are never finer than that. */
const SHADOW_ERROR = 0.015;
/** The lines around things are gone once they are thinner than this share of a pixel. */
const THINNEST = 0.35;
/** How much closer the camera has to come again for more details, for nothing to go back and forth. */
const LINGERS = 0.9;

interface Thing {
  /** `cast` is what its shadow is made of. */
  shapes: { mesh: THREE.Mesh; full: THREE.BufferGeometry; cast: THREE.BufferGeometry }[];
  lines: THREE.Object3D[];
  around: THREE.Sphere;
  error: number;
  isDone: boolean;
}

/** The coarsest of them that nobody can tell from the real shape where a pixel covers this many metres. */
export const errorFor = (pixel: number) => ERRORS.findLast((error) => error <= pixel) ?? 0;

/**
 * What was made by hand and stands still, such as tents and shelters: fine enough for a close look, but with only as
 * many triangles as there are pixels to show them on. Small screens need far fewer.
 */
export class Scenery {
  private things: Thing[] = [];

  /** Has to be where it stays, with everything that belongs to it. */
  add(root: THREE.Object3D) {
    root.updateWorldMatrix(true, true);
    const thing: Thing = {
      shapes: [],
      lines: [],
      around: new THREE.Box3().setFromObject(root).getBoundingSphere(new THREE.Sphere()),
      error: 0,
      isDone: false,
    };
    root.traverse((part) => {
      if (!(part instanceof THREE.Mesh) || part instanceof THREE.InstancedMesh) return;
      const mesh: THREE.Mesh = part;
      // Hard edges keep all of their corners, but the line around them has the same shape without any
      const line = mesh.children.find((child) => child instanceof THREE.Mesh && isLine(child));
      const hasEdges = !mesh.geometry.index && line instanceof THREE.Mesh;
      const cast = hasEdges ? (line.geometry as THREE.BufferGeometry) : mesh.geometry;
      thing.shapes.push({ mesh, full: mesh.geometry, cast });
      if (isLine(mesh)) thing.lines.push(mesh);
    });
    if (thing.shapes.length) this.things.push(thing);
  }

  look(camera: THREE.Vector3) {
    allowScenery();
    for (const thing of this.things) {
      const covered = pixelAt(Math.max(0, thing.around.distanceToPoint(camera)));
      const isThin = covered * THINNEST > OUTLINE_WIDTH;
      for (const line of thing.lines) line.visible = !isThin;
      const coarser = errorFor(covered);
      const error = coarser < thing.error ? errorFor(covered / LINGERS) : coarser;
      if (error === thing.error && thing.isDone) continue;
      thing.error = error;
      thing.isDone = true;
      for (const { mesh, full, cast } of thing.shapes) {
        const shape = shapeWithin(full, error, 'picture');
        if (shape) mesh.geometry = shape;
        const shadow = shapeWithin(cast, Math.max(error, SHADOW_ERROR), 'shadow');
        if (shadow && mesh.castShadow) castWith(mesh, shadow);
        if (!shape || !shadow) thing.isDone = false;
      }
    }
  }

  /** Gives everything its own shape back, for whoever made it to dispose of that. */
  dispose() {
    for (const { shapes } of this.things) {
      for (const { mesh, full, cast } of shapes) {
        mesh.geometry = full;
        disposeWithin(full);
        disposeWithin(cast);
      }
    }
    this.things = [];
  }
}
