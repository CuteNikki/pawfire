import * as THREE from 'three';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

/** Light falls on toon materials in these steps, from shadow to sun. */
const steps = new THREE.DataTexture(new Uint8Array([130, 205, 255]), 3, 1, THREE.RedFormat);
steps.needsUpdate = true;

export function toon(parameters: THREE.MeshToonMaterialParameters) {
  return new THREE.MeshToonMaterial({ gradientMap: steps, ...parameters });
}

const INK = '#2b2030';
const OUTLINE_WIDTH = 0.011;

const outlineMaterial = new THREE.MeshBasicMaterial({ color: INK, side: THREE.BackSide });
outlineMaterial.onBeforeCompile = (shader) => {
  shader.vertexShader = shader.vertexShader.replace(
    '#include <begin_vertex>',
    `vec3 transformed = position + normal * ${OUTLINE_WIDTH};`,
  );
};

/**
 * A mesh with a drawn line around it: the same shape again, a little bigger and inside out, so only its
 * rim shows. Scale the geometry rather than the mesh, or the line's width scales too.
 */
export function outlined(geometry: THREE.BufferGeometry, material: THREE.Material) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.castShadow = true;
  mesh.receiveShadow = true;

  // Shared corners get one normal between them, or the line would break open there
  const hull = geometry.clone();
  for (const name of Object.keys(hull.attributes)) if (name !== 'position') hull.deleteAttribute(name);
  const smooth = mergeVertices(hull, 1e-4);
  smooth.computeVertexNormals();
  mesh.add(new THREE.Mesh(smooth, outlineMaterial));
  return mesh;
}

/** Paints every corner of a geometry in one color, for merging shapes of different colors into one mesh. */
export function painted(geometry: THREE.BufferGeometry, color: THREE.ColorRepresentation) {
  const { r, g, b } = new THREE.Color(color);
  const { count } = geometry.getAttribute('position');
  const colors = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) colors.set([r, g, b], i * 3);
  return geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
}

/** A texture drawn on a canvas. */
export function drawn(width: number, height: number, draw: (context: CanvasRenderingContext2D) => void) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d');
  if (context) draw(context);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 4;
  return texture;
}

/** Frees everything below an object on the graphics card. */
export function disposeTree(root: THREE.Object3D) {
  root.traverse((object) => {
    if (object instanceof THREE.Mesh || object instanceof THREE.Points) object.geometry.dispose();
  });
}
