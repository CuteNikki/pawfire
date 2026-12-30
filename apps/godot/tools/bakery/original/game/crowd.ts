import * as THREE from 'three';

import { castShadows, castWith } from './casters';
import { disposeWithin, nextError, pixelAt, seenFrom, SHADOW_ERROR, shapeWithin } from './detail';
import { joinCorners } from './join-corners';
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
  /** What casts their shadows, if that's something with fewer triangles. */
  caster?: THREE.BufferGeometry;
  /** Which lights shine on them. */
  layer?: number;
  /** What they look like from `from` metres away on, with fewer triangles. */
  simple?: { geometry: THREE.BufferGeometry; from: number };
  /** Has them get simpler and simpler with the distance, by themselves. */
  coarser?: boolean;
  /** They get fewer with the distance: the first ones are gone at this share of `far`. */
  thins?: number;
}

/** Any number from 0 to 1 for a copy, which its shader finds out as well. */
const rankAt = (x: number, z: number) => {
  const turns = x * RANK.x + z * RANK.z;
  return turns - Math.floor(turns);
};
const RANK = { x: 1.618, z: 7.236 };

/** How many of these numbers, from the lowest up, are below a limit. */
function countBelow(ranks: Float32Array, limit: number) {
  let [low, high] = [0, ranks.length];
  while (low < high) {
    const middle = (low + high) >> 1;
    if ((ranks[middle] ?? 1) < limit) low = middle + 1;
    else high = middle;
  }
  return low;
}

/** Copies get smaller towards `far` metres from the camera, or earlier if they thin out, for nobody to see where they end. */
const fading = (material: THREE.Material, far: number, thins: number) =>
  changeShader(material, `fading-${far}-${thins}`, (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <project_vertex>',
      `float ends = ${far.toFixed(1)} * mix(1.0, ${thins.toFixed(3)}, fract(dot(instanceMatrix[3].xz, vec2(${RANK.x}, ${RANK.z}))));
      transformed *= 1.0 - smoothstep(ends * ${FADES.toFixed(2)}, ends, distance(instanceMatrix[3].xyz, cameraPosition));
      #include <project_vertex>`,
    );
  });

/**
 * Many copies of one shape. They are sorted into squares, for the graphics card to only see those that are in the
 * picture and close enough.
 */
export class Crowd {
  readonly root = new THREE.Group();
  private geometry: THREE.BufferGeometry;
  private far: number;
  private squares: {
    mesh: THREE.InstancedMesh;
    copies: readonly number[];
    /** In the order they go away in, for those that thin out. */
    ranks: Float32Array | null;
    shown: number;
    middle: THREE.Vector3;
    reach: number;
    /** The size of the largest copy, and how far off its shape is, in metres. */
    largest: number;
    error: number;
  }[] = [];
  private simple: Options['simple'];
  private caster: Options['caster'];
  private thins: number;
  private coarser: boolean;

  constructor(
    geometry: THREE.BufferGeometry,
    material: THREE.Material,
    /** The matrix and the color of each copy, one after the other. */
    matrices: Float32Array,
    colors: Float32Array,
    private count: number,
    {
      far = Infinity,
      square = SQUARE,
      castShadow = false,
      shadows,
      caster,
      layer = 0,
      simple,
      thins = 1,
      coarser = false,
    }: Options = {},
  ) {
    this.far = far;
    this.simple = simple;
    this.caster = caster;
    this.thins = thins;
    this.coarser = coarser;
    this.geometry = geometry;
    if (coarser) geometry = this.geometry = joinCorners(geometry) ?? geometry;
    if (far < Infinity) fading(material, far, thins);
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
    const rankOf = (copy: number) => rankAt(matrices[copy * 16 + 12] ?? 0, matrices[copy * 16 + 14] ?? 0);
    for (const copies of sorted.values()) {
      if (thins < 1) copies.sort((a, b) => rankOf(a) - rankOf(b));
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
      if (caster) castWith(mesh, caster);
      mesh.layers.set(layer);
      this.root.add(mesh);
      const { center: middle, radius: reach } = mesh.boundingSphere;
      const ranks = thins < 1 ? Float32Array.from(copies, rankOf) : null;
      this.squares.push({ mesh, copies, ranks, shown: copies.length, middle, reach, largest, error: 0 });
    }
  }

  /** Shows only this share of them, from 0 to 1. */
  setShare(share: number) {
    const last = Math.round(this.count * share);
    for (const square of this.squares) {
      const { mesh, copies, ranks } = square;
      const hidden = ranks ? countBelow(ranks, share) : copies.findIndex((copy) => copy >= last);
      mesh.count = square.shown = hidden < 0 || share === 1 ? copies.length : hidden;
    }
  }

  /** Leaves out those that are too far away from the camera, and takes simpler ones from some way off. */
  look(camera: THREE.Vector3) {
    const { far, simple, thins, geometry } = this;
    for (const square of this.squares) {
      const { mesh, ranks, shown, middle, reach } = square;
      // Those far below someone who flies are far away, too
      const away = middle.distanceTo(camera) - reach;
      mesh.visible = shown > 0 && away < far;
      if (!mesh.visible) continue;
      if (simple) mesh.geometry = seenFrom(away) > simple.from ? simple.geometry : geometry;
      if (this.coarser) this.coarsen(square, pixelAt(Math.max(0, away)) / square.largest);
      if (ranks) mesh.count = Math.min(shown, countBelow(ranks, (1 - away / far) / (1 - thins)));
    }
  }

  private coarsen(square: (typeof this.squares)[number], pixel: number) {
    const { mesh } = square;
    square.error = nextError(pixel, square.error);
    const shape = shapeWithin(this.geometry, square.error, 'picture');
    if (shape) mesh.geometry = shape;
    if (this.caster) return;
    const shadow = shapeWithin(this.geometry, Math.max(square.error, SHADOW_ERROR), 'shadow');
    if (shadow && mesh.castShadow) castWith(mesh, shadow);
  }

  dispose() {
    disposeWithin(this.geometry);
    this.geometry.dispose();
    this.simple?.geometry.dispose();
    this.caster?.dispose();
  }
}
