import * as THREE from 'three';

import { shadowShape } from './detail';
import { Quiet } from './quiet';
import { hidesOwnShadow } from './toon';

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

/** Simpler shapes for the shadows of some meshes. */
const casts = new WeakMap<THREE.Mesh, THREE.BufferGeometry>();
export const castWith = (mesh: THREE.Mesh, shape: THREE.BufferGeometry) => casts.set(mesh, shape);

function findCasters(part: THREE.Object3D, found: THREE.Mesh[]) {
  if (!part.visible || (part instanceof Quiet && part.shadowless)) return;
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
    const found: THREE.Mesh[] = [];
    findCasters(scene, found);
    flat.children = found;
    // Whatever doesn't show its own shadow can have one of a simpler shape, without any gaps between the two
    const simpler = found
      .filter((mesh) => casts.has(mesh) || hidesOwnShadow(mesh))
      .map((mesh) => ({ mesh, shape: mesh.geometry }));
    for (const { mesh, shape } of simpler) mesh.geometry = casts.get(mesh) ?? shadowShape(shape);
    draw(lights, flat, camera);
    for (const { mesh, shape } of simpler) mesh.geometry = shape;
    flat.children = [];
  };
}
