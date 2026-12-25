import * as THREE from 'three';

import { castShadows } from './casters';
import { changeShader } from './scatter';

/** How wide the squares are that copies are sorted into, in metres. */
const SQUARE = 28;
/** Copies start to shrink at this share of how far away they can be seen. */
const FADES = 0.8;

interface Options {
  /** Further away than this they aren't drawn, in metres. */
  far?: number;
  square?: number;
  castShadow?: boolean;
  /** For their shadows, if those change with the season. */
  shadows?: THREE.Material;
  /** Which lights shine on them. */
  layer?: number;
}

/** Copies get smaller towards `far` metres from the camera, for nobody to see where they end. */
const fading = (material: THREE.Material, far: number) =>
  changeShader(material, `fading-${far}`, (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <project_vertex>',
      `transformed *= 1.0 - smoothstep(${(far * FADES).toFixed(1)}, ${far.toFixed(1)}, distance(instanceMatrix[3].xz, cameraPosition.xz));
      #include <project_vertex>`,
    );
  });

/**
 * Many copies of one shape. They are sorted into squares, for the graphics card to only see those that are in the
 * picture and close enough.
 */
export class Crowd {
  readonly root = new THREE.Group();
  private far: number;
  private squares: { mesh: THREE.InstancedMesh; copies: readonly number[]; middle: THREE.Vector3; reach: number }[] =
    [];

  constructor(
    geometry: THREE.BufferGeometry,
    material: THREE.Material,
    /** The matrix and the color of each copy, one after the other. */
    matrices: Float32Array,
    colors: Float32Array,
    private count: number,
    { far = Infinity, square = SQUARE, castShadow = false, shadows, layer = 0 }: Options = {},
  ) {
    this.far = far;
    if (far < Infinity) fading(material, far);
    geometry.computeBoundingSphere();
    const { center, radius } = geometry.boundingSphere ?? new THREE.Sphere();
    const size = center.length() + radius;

    const sorted = new Map<string, number[]>();
    for (let i = 0; i < count; i++) {
      const [x = 0, z = 0] = [matrices[i * 16 + 12], matrices[i * 16 + 14]];
      const key = `${Math.floor(x / square)} ${Math.floor(z / square)}`;
      const there = sorted.get(key);
      if (there) there.push(i);
      else sorted.set(key, [i]);
    }
    for (const copies of sorted.values()) {
      const mesh = new THREE.InstancedMesh(geometry, material, copies.length);
      const tints = new Float32Array(copies.length * 3);
      const box = new THREE.Box3();
      const spot = new THREE.Vector3();
      let largest = 0;
      copies.forEach((copy, i) => {
        const matrix = matrices.subarray(copy * 16, copy * 16 + 16);
        mesh.instanceMatrix.set(matrix, i * 16);
        tints.set(colors.subarray(copy * 3, copy * 3 + 3), i * 3);
        box.expandByPoint(spot.set(matrix[12] ?? 0, matrix[13] ?? 0, matrix[14] ?? 0));
        largest = Math.max(largest, Math.hypot(matrix[4] ?? 0, matrix[5] ?? 0, matrix[6] ?? 0));
      });
      mesh.instanceColor = new THREE.InstancedBufferAttribute(tints, 3);
      mesh.boundingSphere = box.getBoundingSphere(new THREE.Sphere());
      mesh.boundingSphere.radius += size * largest;
      mesh.receiveShadow = true;
      if (shadows) mesh.customDepthMaterial = shadows;
      if (castShadow) castShadows(mesh);
      mesh.layers.set(layer);
      this.root.add(mesh);
      const { center: middle, radius: reach } = mesh.boundingSphere;
      this.squares.push({ mesh, copies, middle, reach });
    }
  }

  /** Shows only this share of them, from 0 to 1: those that came first. */
  setShare(share: number) {
    const last = Math.round(this.count * share);
    for (const { mesh, copies } of this.squares) {
      const hidden = copies.findIndex((copy) => copy >= last);
      mesh.count = hidden < 0 ? copies.length : hidden;
    }
  }

  /** Leaves out those that are too far away from the camera. */
  look({ x, z }: THREE.Vector3) {
    for (const { mesh, middle, reach } of this.squares)
      mesh.visible = mesh.count > 0 && Math.hypot(middle.x - x, middle.z - z) - reach < this.far;
  }
}
