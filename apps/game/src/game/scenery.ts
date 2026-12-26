import * as THREE from 'three';

import { castWith } from './casters';
import { allowScenery, disposeWithin, nextError, pixelAt, SHADOW_ERROR, shapeWithin } from './detail';
import { joinCorners } from './join-corners';
import { isLine, OUTLINE_WIDTH } from './toon';

/** The lines around things are gone once they are thinner than this share of a pixel. */
const THINNEST = 0.35;
interface Shape {
  mesh: THREE.Mesh;
  full: THREE.BufferGeometry;
  /** What its shadow is made of. */
  cast: THREE.BufferGeometry;
}

interface Thing {
  shapes: Shape[];
  lines: THREE.Object3D[];
  /** How much a pixel covers where it's the closest to the camera, in metres. For copies, that's before they are made bigger or smaller. */
  covered: (camera: THREE.Vector3) => number;
  error: number;
  isDone: boolean;
}

/** Something that moves and sees to its own details. */
export interface Looking {
  look(camera: THREE.Vector3): void;
}

/**
 * What was made by hand, such as tents and shelters: fine enough for a close look, but with only as many triangles as
 * there are pixels to show them on. Small screens need far fewer.
 */
export class Scenery {
  private things: Thing[] = [];

  /** Has to be where it stays, with everything that belongs to it. */
  add(root: THREE.Object3D) {
    root.updateWorldMatrix(true, true);
    const around = new THREE.Box3().setFromObject(root).getBoundingSphere(new THREE.Sphere());
    const meshes: THREE.Mesh[] = [];
    root.traverse((part) => {
      if (part instanceof THREE.Mesh && !(part instanceof THREE.InstancedMesh)) meshes.push(part);
    });
    this.addThing(meshes, (camera) => pixelAt(Math.max(0, around.distanceToPoint(camera))));
  }

  /** For something with parts that go wherever they want, or many copies that do. */
  addMoving(root: THREE.Object3D) {
    root.traverse((part) => {
      // The lines around something go along with it
      if (!(part instanceof THREE.Mesh) || isLine(part)) return;
      const mesh: THREE.Mesh = part;
      const lines = mesh.children.filter((child) => child instanceof THREE.Mesh && isLine(child)) as THREE.Mesh[];
      if (!mesh.geometry.boundingSphere) mesh.geometry.computeBoundingSphere();
      const { center, radius } = mesh.geometry.boundingSphere ?? new THREE.Sphere();
      const [matrix, spot] = [new THREE.Matrix4(), new THREE.Vector3()];
      const coveredBy = (where: THREE.Matrix4, camera: THREE.Vector3) => {
        const scale = where.getMaxScaleOnAxis();
        // Too small to be there at all
        if (scale < 1e-3) return Infinity;
        const away = spot.copy(center).applyMatrix4(where).distanceTo(camera) - radius * scale;
        return pixelAt(Math.max(0, away)) / scale;
      };
      const covered = (camera: THREE.Vector3) => {
        if (!(mesh instanceof THREE.InstancedMesh)) return coveredBy(mesh.matrixWorld, camera);
        let least = Infinity;
        for (let i = 0; i < mesh.count; i++) {
          mesh.getMatrixAt(i, matrix);
          least = Math.min(least, coveredBy(matrix.premultiply(mesh.matrixWorld), camera));
        }
        return least;
      };
      this.addThing([mesh, ...lines], covered);
    });
  }

  private addThing(meshes: readonly THREE.Mesh[], covered: Thing['covered']) {
    // Those with shaders of their own are there for what each corner does
    const shapes = meshes
      .filter(({ material }) => !(material instanceof THREE.ShaderMaterial))
      .map((mesh): Shape => {
        // Hard edges keep all of their corners, but the line around them has the same shape without any
        const line = mesh.children.find((child) => child instanceof THREE.Mesh && isLine(child));
        const hasEdges = !mesh.geometry.index && line instanceof THREE.Mesh;
        const joined = joinCorners(mesh.geometry);
        if (joined) {
          mesh.geometry.dispose();
          mesh.geometry = joined;
        }
        const full = mesh.geometry;
        return { mesh, full, cast: hasEdges ? (line.geometry as THREE.BufferGeometry) : full };
      });
    if (shapes.length) this.things.push({ shapes, lines: meshes.filter(isLine), covered, error: 0, isDone: false });
  }

  look(camera: THREE.Vector3) {
    allowScenery();
    for (const thing of this.things) {
      const covered = thing.covered(camera);
      const isThin = covered * THINNEST > OUTLINE_WIDTH;
      for (const line of thing.lines) line.visible = !isThin;
      const error = nextError(covered, thing.error);
      if (error === thing.error && thing.isDone) continue;
      thing.error = error;
      thing.isDone = true;
      for (const { mesh, full, cast } of thing.shapes) {
        const shape = shapeWithin(full, error, 'picture');
        if (shape) mesh.geometry = shape;
        const shadow = mesh.castShadow ? shapeWithin(cast, Math.max(error, SHADOW_ERROR), 'shadow') : cast;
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
