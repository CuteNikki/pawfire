import * as THREE from 'three';

import { shadowShape } from './detail';
import { hidesOwnShadow } from './toon';

/** What shadows are drawn with: for the sun, and for fires and lamps. */
const makeCaster = () => ({ sun: new THREE.MeshDepthMaterial(), fire: new THREE.MeshDistanceMaterial() });
const CASTERS = {
  joints: makeCaster(),
  copies: makeCaster(),
  tinted: makeCaster(),
  stretching: makeCaster(),
  rest: makeCaster(),
};

/**
 * Has a mesh cast shadows with a material that only its own kind uses. Three.js draws all of them with a single one,
 * and works out what that has to be able to do again for every mesh that isn't like the one before. When the lights
 * have changed since then, that even takes a new shader, which the whole game waits for.
 */
export function castShadows(mesh: THREE.Mesh) {
  const kind =
    mesh instanceof THREE.SkinnedMesh
      ? 'joints'
      : mesh instanceof THREE.InstancedMesh
        ? mesh.instanceColor
          ? 'tinted'
          : 'copies'
        : mesh.geometry.morphAttributes.position
          ? 'stretching'
          : 'rest';
  mesh.castShadow = true;
  const { sun, fire } = CASTERS[kind];
  mesh.customDepthMaterial ??= sun;
  mesh.customDistanceMaterial ??= fire;
}

/** Simpler shapes for the shadows of some meshes. */
const casts = new WeakMap<THREE.Mesh, THREE.BufferGeometry>();
export const castWith = (mesh: THREE.Mesh, shape: THREE.BufferGeometry) => casts.set(mesh, shape);

/** What the shadow of a mesh is drawn with, if that's not what it looks like itself. */
export function castShapeOf(mesh: THREE.Mesh) {
  // Whatever doesn't show its own shadow can have one of a simpler shape, without any gaps between the two
  return casts.get(mesh) ?? (hidesOwnShadow(mesh) ? shadowShape(mesh.geometry) : null);
}
