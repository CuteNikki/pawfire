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

function findCasters(part: THREE.Object3D, found: THREE.Object3D[]) {
  if (!part.visible) return;
  // What it's made of comes along with it
  if (part.castShadow && part instanceof THREE.Mesh) found.push(part);
  else for (const child of part.children) findCasters(child, found);
}

/**
 * Has a renderer look for what casts shadows once per picture. Three.js looks through the whole world again for every
 * side of every light, with all the bones of everyone in it.
 */
export function findCastersOnce({ shadowMap }: THREE.WebGLRenderer) {
  const draw = shadowMap.render.bind(shadowMap);
  const flat = new THREE.Scene();
  shadowMap.render = (lights, scene, camera) => {
    // Not added to it, or they would be gone from where they are
    flat.children = [];
    findCasters(scene, flat.children);
    draw(lights, flat, camera);
    flat.children = [];
  };
}
