import * as THREE from 'three';

import { CELL } from '@campfire/shared';

import { GROUND_COLORS, GROUND_SHADER, sandLine } from './ground';
import { land } from './here';
import { GRASS_TINTS, grassColor } from './plants';
import { seasonal } from './seasons';
import { weathered } from './settled';

/** How many of the island's squares a piece of ground is wide. */
const CELLS = 48;
const SIDE = CELLS + 1;
/** From this far away on, in metres, it's made of squares that are this many times as wide. */
const COARSE = { from: 44, times: 4 };
/** How far its edges reach down, for no gaps to show between fine and coarse pieces, in metres. */
const SKIRT = 0.7;
/** For spots that nobody walks on, as how far away the bare ground is, in metres. */
const FAR = 20;
/**
 * How much deeper than it is the ground looks for shadows, in metres. Light would get in under whatever is round at the
 * bottom otherwise, as a bright line between it and its shadow. The ground casts none that this could draw on it.
 */
const DEEPER = 0.05;
/** There's no ground where all of it is deeper than this, as nobody sees it through the water. */
const UNSEEN = -3.6;

/** The corners of a piece's edge, all the way around. */
const RIM = [
  ...Array.from({ length: CELLS }, (_, i) => i),
  ...Array.from({ length: CELLS }, (_, i) => i * SIDE + CELLS),
  ...Array.from({ length: CELLS }, (_, i) => CELLS * SIDE + CELLS - i),
  ...Array.from({ length: CELLS }, (_, i) => (CELLS - i) * SIDE),
];

/** The triangles of a piece, with every `step`th of its corners. They are cut like the island's own. */
function triangles(step: number) {
  const corners: number[] = [];
  for (let row = 0; row < CELLS; row += step) {
    for (let column = 0; column < CELLS; column += step) {
      const corner = row * SIDE + column;
      const [right, below] = [corner + step, corner + step * SIDE];
      corners.push(corner, below, right, right, below, below + step);
    }
  }
  for (let i = 0; i < RIM.length; i += step) {
    const [a, b] = [RIM[i] ?? 0, RIM[(i + step) % RIM.length] ?? 0];
    const [downA, downB] = [SIDE * SIDE + i, SIDE * SIDE + ((i + step) % RIM.length)];
    corners.push(a, b, downA, b, downB, downA);
  }
  return new THREE.BufferAttribute(new Uint16Array(corners), 1);
}

/**
 * Shadows keep a distance from what they fall on, so that shapes don't scratch themselves with their own.
 * The ground casts none, and without that distance they start right under whatever stands on it.
 */
function closeShadows() {
  let chunk: string = THREE.ShaderChunk.shadowmap_vertex;
  for (const light of ['directional', 'point']) {
    const distance = `shadowWorldNormal * ${light}LightShadows[ i ].shadowNormalBias`;
    if (!chunk.includes(distance)) throw new Error('This version of Three.js moves shadows in another way');
    chunk = chunk.replace(distance, 'vec3( 0.0 )');
  }
  return chunk;
}

/** The ground's kinds are told apart on the graphics card, so their edges stay sharp from up close. */
function makeMaterial(bare: THREE.DataTexture) {
  const material = new THREE.MeshLambertMaterial({ vertexColors: true });
  material.defines = { ...material.defines, OWN_SHADOW_METRES: (-DEEPER).toFixed(2) };
  material.onBeforeCompile = (shader) => {
    for (const name of ['sand', 'wetSand', 'dirt'] as const)
      shader.uniforms[name] = { value: new THREE.Color(GROUND_COLORS[name]) };
    shader.uniforms.bare = { value: bare };
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        `#include <common>
        attribute float sand;
        varying float sandy;
        varying vec3 spot;`,
      )
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nsandy = sand;\nspot = position;')
      .replace('#include <shadowmap_vertex>', closeShadows());
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        uniform vec3 sand;
        uniform vec3 wetSand;
        uniform vec3 dirt;
        uniform sampler2D bare;
        varying float sandy;
        varying vec3 spot;
        // 1 where value is above the edge, softened by a pixel
        float above(float edge, float value) {
          float soft = fwidth(value);
          return smoothstep(edge - soft, edge + soft, value);
        }`,
      )
      .replace(
        '#include <color_fragment>',
        `// The island is in the middle of its picture. Islands share this program, so none of their sizes can be in here.
        float edge = texture2D(bare, spot.xz / (vec2(textureSize(bare, 0)) * ${CELL.toFixed(2)}) + 0.5).r;
        ${GROUND_SHADER}`,
      );
  };
  return weathered(seasonal(material, 'ground', GRASS_TINTS));
}

/** With nothing bare anywhere yet. */
function makePicture() {
  const side = (land.half * 2) / CELL + 1;
  const data = new Uint16Array(side * side).fill(THREE.DataUtils.toHalfFloat(FAR));
  const picture = new THREE.DataTexture(data, side, side, THREE.RedFormat, THREE.HalfFloatType);
  picture.minFilter = picture.magFilter = THREE.LinearFilter;
  return picture;
}

interface Piece {
  mesh: THREE.Mesh;
  /** The same corners, with all of the triangles and with few of them. */
  fine: THREE.BufferGeometry;
  coarse: THREE.BufferGeometry;
  middle: THREE.Vector3;
}

/** The ground of the island, in pieces: those far away and those out of sight don't take much. */
export class Terrain {
  readonly root = new THREE.Group();
  private pieces: Piece[] = [];
  /**
   * How far every corner of the island's squares is from the bare ground. It's a picture, as ways are narrower than
   * the squares of coarse pieces.
   */
  private bare = makePicture();
  private material = makeMaterial(this.bare);

  constructor() {
    const [fine, coarse] = [triangles(1), triangles(COARSE.times)];
    const size = CELLS * CELL;
    for (let x = -land.half; x < land.half; x += size) {
      for (let z = -land.half; z < land.half; z += size) {
        const piece = this.makePiece(x, z, fine, coarse);
        if (!piece) continue;
        this.pieces.push(piece);
        this.root.add(piece.mesh);
      }
    }
    this.bare.needsUpdate = true;
  }

  private makePiece(startX: number, startZ: number, fine: THREE.BufferAttribute, coarse: THREE.BufferAttribute) {
    const count = SIDE * SIDE + RIM.length;
    const places = new Float32Array(count * 3);
    const normals = new Float32Array(count * 3);
    const greens = new Float32Array(count * 3);
    const sands = new Float32Array(count);
    const { data, width } = this.bare.image as { data: Uint16Array; width: number };
    const height = (x: number, z: number) => land.terrainHeight(x, z);
    let [lowest, highest] = [Infinity, -Infinity];
    // First only a few of them, as most of the sea has no ground to see
    for (let row = 0; row <= CELLS && highest < UNSEEN; row += 4)
      for (let column = 0; column <= CELLS; column += 4)
        highest = Math.max(highest, height(startX + column * CELL, startZ + row * CELL));
    if (highest < UNSEEN) return null;

    const normal = new THREE.Vector3();
    for (let row = 0; row < SIDE; row++) {
      for (let column = 0; column < SIDE; column++) {
        const i = row * SIDE + column;
        const [x, z] = [startX + column * CELL, startZ + row * CELL];
        const y = height(x, z);
        places.set([x, y, z], i * 3);
        normal.set(height(x - CELL, z) - height(x + CELL, z), CELL * 2, height(x, z - CELL) - height(x, z + CELL));
        normal.normalize().toArray(normals, i * 3);
        lowest = Math.min(lowest, y);
        highest = Math.max(highest, y);
        // Under water it's all the same
        if (y < -0.3) greens.fill(1, i * 3, i * 3 + 3);
        else {
          grassColor(x, z).toArray(greens, i * 3);
          sands[i] = sandLine(x, z);
          const [across, down] = [(x + land.half) / CELL, (z + land.half) / CELL];
          if (across < width && down < width)
            data[down * width + across] = THREE.DataUtils.toHalfFloat(land.bareDistance(x, z));
        }
      }
    }
    RIM.forEach((corner, k) => {
      const i = SIDE * SIDE + k;
      for (const [values, items] of [
        [places, 3],
        [normals, 3],
        [greens, 3],
        [sands, 1],
      ] as const)
        values.copyWithin(i * items, corner * items, (corner + 1) * items);
      places[i * 3 + 1] = (places[i * 3 + 1] ?? 0) - SKIRT;
    });

    const [x, z] = [startX + (CELLS * CELL) / 2, startZ + (CELLS * CELL) / 2];
    const middle = new THREE.Vector3(x, (lowest + highest) / 2, z);
    const bounds = new THREE.Sphere(middle, Math.hypot(CELLS * CELL * Math.SQRT1_2, (highest - lowest) / 2 + SKIRT));
    const shared = Object.entries({
      position: new THREE.BufferAttribute(places, 3),
      normal: new THREE.BufferAttribute(normals, 3),
      color: new THREE.BufferAttribute(greens, 3),
      sand: new THREE.BufferAttribute(sands, 1),
    });
    const [all, few] = [fine, coarse].map((index) => {
      const geometry = new THREE.BufferGeometry();
      for (const [name, attribute] of shared) geometry.setAttribute(name, attribute);
      geometry.setIndex(index);
      geometry.boundingSphere = bounds;
      return geometry;
    }) as [THREE.BufferGeometry, THREE.BufferGeometry];
    const mesh = new THREE.Mesh(all, this.material);
    mesh.receiveShadow = true;
    return { mesh, fine: all, coarse: few, middle };
  }

  /** Takes more care of what's close to the camera. */
  look({ x, z }: THREE.Vector3) {
    for (const { mesh, fine, coarse, middle } of this.pieces)
      mesh.geometry = Math.hypot(middle.x - x, middle.z - z) < COARSE.from ? fine : coarse;
  }

  dispose() {
    for (const { fine, coarse } of this.pieces) {
      fine.dispose();
      coarse.dispose();
    }
    this.material.dispose();
    this.bare.dispose();
  }
}
