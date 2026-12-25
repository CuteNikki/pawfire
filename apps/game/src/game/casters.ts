import * as THREE from 'three';

/** What shadows are drawn with: for the sun, and for fires and lamps. */
const makeCaster = () => ({ sun: new THREE.MeshDepthMaterial(), fire: new THREE.MeshDistanceMaterial() });
const CASTERS = { joints: makeCaster(), copies: makeCaster(), stretching: makeCaster() };

/**
 * Has a mesh cast shadows with a material that only its own kind uses. Three.js draws all of them with a single one,
 * and works out what that has to be able to do again for every mesh that isn't like the one before.
 */
export function castShadows(mesh: THREE.Mesh) {
  const kind =
    mesh instanceof THREE.SkinnedMesh
      ? 'joints'
      : mesh instanceof THREE.InstancedMesh
        ? 'copies'
        : mesh.geometry.morphAttributes.position
          ? 'stretching'
          : null;
  mesh.castShadow = true;
  if (!kind) return;
  const { sun, fire } = CASTERS[kind];
  mesh.customDepthMaterial ??= sun;
  mesh.customDistanceMaterial ??= fire;
}
