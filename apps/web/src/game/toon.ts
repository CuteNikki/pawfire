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

function makeOutline(parameters?: THREE.MeshBasicMaterialParameters) {
  const material = new THREE.MeshBasicMaterial({ color: INK, side: THREE.BackSide, ...parameters });
  material.onBeforeCompile = (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <begin_vertex>',
      `vec3 transformed = position + normal * ${OUTLINE_WIDTH};`,
    );
  };
  return material;
}

/** The usual line. */
export const outline = makeOutline();
/** For soft shapes: a little further away than it is, so the line stays out of their folds. */
export const softOutline = makeOutline({ polygonOffset: true, polygonOffsetFactor: 1.5, polygonOffsetUnits: 4 });

/**
 * A mesh with a drawn line around it: the same shape again, a little bigger and inside out, so only its
 * rim shows. Scale the geometry rather than the mesh, or the line's width scales too. Shapes with hard edges
 * get them smoothed for the line. Round shapes don't need that: give those the `line` to draw with.
 */
export function outlined(geometry: THREE.BufferGeometry, material: THREE.Material, line?: THREE.Material) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.castShadow = true;
  mesh.receiveShadow = true;

  if (line) {
    mesh.add(new THREE.Mesh(geometry, line));
    return mesh;
  }
  // Shared corners get one normal between them, or the line would break open there
  const hull = geometry.clone();
  for (const name of Object.keys(hull.attributes)) if (name !== 'position') hull.deleteAttribute(name);
  const smooth = mergeVertices(hull, 1e-4);
  smooth.computeVertexNormals();
  mesh.add(new THREE.Mesh(smooth, outline));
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
