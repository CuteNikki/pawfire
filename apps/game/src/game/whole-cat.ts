import * as THREE from 'three';

import { castShadows, castWith } from './casters';
import { EGG, PAINTS, type CatPaint } from './cat-paint';
import { detailedShape, shareAt } from './detail';
import { fabricColor, type Fabric } from './fabric';
import { REACH } from './figure';
import { EDGE, jointOutline, RIM_LIGHT, SOFTER, softToon } from './toon';

/** What a character is made of. The numbers are the ones the shader knows. */
const PIECES = { body: 0, arm: 1, head: 2, neckwear: 3, bell: 4, hat: 5, clothes: 6, sleeve: 7, glasses: 8 } as const;
type Piece = keyof typeof PIECES;

/** One part of a character, as it's drawn up close. */
export interface WholePart {
  piece: Piece;
  shape: THREE.BufferGeometry;
  /** Which joint of the whole each joint of its skin is, or a single one for all of it, or one by where a corner is. */
  joints: readonly number[] | number | ((x: number, y: number, z: number) => number);
}

/** From this level of detail on, a character is drawn as a whole. */
export const WHOLE_FROM = 2;
/** No more than one is put together within so many ms, as each takes a moment. */
const EVERY = 12;
let lastAt = -Infinity;

/** How many numbers each corner has of everything. `own` is whatever only its piece knows. */
const SIZES = { position: 3, normal: 3, own: 4, piece: 1, fold: 1, skinIndex: 4, skinWeight: 4 } as const;

/** What a piece knows about a corner, for its paint. */
const OWN: Record<Piece, readonly (readonly [name: string, at: number])[]> = {
  body: [['side', 0]],
  arm: [['side', 0]],
  head: [['zones', 0]],
  neckwear: [],
  bell: [],
  hat: [
    ['color', 0],
    ['dye', 3],
  ],
  clothes: [
    ['color', 0],
    ['dye', 3],
  ],
  sleeve: [
    ['color', 0],
    ['dye', 3],
  ],
  glasses: [
    ['color', 0],
    ['dye', 3],
  ],
};

/** Makes one shape of all parts, with only the corners that are left at this level. Null while some of them aren't ready. */
export function joinParts(parts: readonly WholePart[], level: number) {
  const shapes: THREE.BufferGeometry[] = [];
  for (const { shape } of parts) {
    const simpler = detailedShape(shape, level);
    if (!simpler) return null;
    shapes.push(simpler);
  }
  // Which corner of the whole each corner of a part is
  const corners = shapes.map((shape) => new Int32Array(shape.getAttribute('position').count).fill(-1));
  const lengths = shapes.map((shape) => shape.index?.count ?? shape.getAttribute('position').count);
  const index = new Uint32Array(lengths.reduce((sum, length) => sum + length, 0));
  let [count, filled] = [0, 0];
  shapes.forEach((shape, i) => {
    const [from, to] = [shape.index?.array, corners[i]];
    for (let at = 0; to && at < (lengths[i] ?? 0); at++) {
      const corner = from ? (from[at] ?? 0) : at;
      if (to[corner] === -1) to[corner] = count++;
      index[filled++] = to[corner] ?? 0;
    }
  });

  const arrays = {
    position: new Float32Array(count * SIZES.position),
    normal: new Float32Array(count * SIZES.normal),
    own: new Float32Array(count * SIZES.own),
    piece: new Float32Array(count),
    fold: new Float32Array(count),
    skinIndex: new Uint8Array(count * SIZES.skinIndex),
    skinWeight: new Float32Array(count * SIZES.skinWeight),
  };
  parts.forEach(({ piece, joints }, i) => {
    const [shape, to] = [shapes[i], corners[i]];
    if (!shape || !to) return;
    /** Has all numbers of an attribute go along to where their corners are now. */
    const copy = (name: string, array: Float32Array, size: number, offset = 0) => {
      if (!shape.hasAttribute(name)) return;
      const { array: from, itemSize } = shape.getAttribute(name);
      for (let corner = 0; corner < to.length; corner++) {
        const at = to[corner] ?? -1;
        if (at < 0) continue;
        for (let k = 0; k < itemSize; k++) array[at * size + offset + k] = from[corner * itemSize + k] ?? 0;
      }
    };
    copy('position', arrays.position, SIZES.position);
    copy('normal', arrays.normal, SIZES.normal);
    copy('fold', arrays.fold, SIZES.fold);
    for (const [name, at] of OWN[piece]) copy(name, arrays.own, SIZES.own, at);
    if (typeof joints === 'object') copy('skinWeight', arrays.skinWeight, SIZES.skinWeight);
    const bent = typeof joints === 'object' ? shape.getAttribute('skinIndex').array : null;
    const { array: spots } = shape.getAttribute('position');
    for (let corner = 0; corner < to.length; corner++) {
      const at = to[corner] ?? -1;
      if (at < 0) continue;
      arrays.piece[at] = PIECES[piece];
      if (typeof joints === 'object') {
        for (let k = 0; k < 4; k++) arrays.skinIndex[at * 4 + k] = joints[bent?.[corner * 4 + k] ?? 0] ?? 0;
        continue;
      }
      const [x = 0, y = 0, z = 0] = [spots[corner * 3], spots[corner * 3 + 1], spots[corner * 3 + 2]];
      arrays.skinIndex[at * 4] = typeof joints === 'number' ? joints : joints(x, y, z);
      arrays.skinWeight[at * 4] = 1;
    }
  });

  const whole = new THREE.BufferGeometry();
  for (const name of Object.keys(arrays) as (keyof typeof arrays)[]) {
    whole.setAttribute(name, new THREE.BufferAttribute(arrays[name], SIZES[name]));
  }
  return whole.setIndex(new THREE.BufferAttribute(count > 65535 ? index : new Uint16Array(index), 1));
}

/** What the player picked a color for, by what it is. */
type Fabrics = Record<'hat' | 'glasses' | 'clothes', Fabric>;

/** Everything that colors a character, in one material: each piece has the same paint as it has up close. */
function wholePaint(paint: CatPaint, { hat, glasses, clothes }: Fabrics, head: number) {
  const material = softToon({});
  const fabric = (place: 'hat' | 'body' | 'sleeve', from: keyof Fabrics) => `vec3 dyeColor = ${from}Dye;
    vec3 markColor = ${from}Mark;
    float print = ${from}Print;
    ${fabricColor(place)}`;
  const colors: Record<Piece, string> = {
    body: PAINTS.body.color,
    arm: PAINTS.arm.color,
    head: PAINTS.head.color,
    neckwear: `diffuseColor.rgb = clothColor;\n${PAINTS.cloth.color}`,
    bell: `diffuseColor.rgb = bellColor;\n${PAINTS.bell.color}`,
    hat: fabric('hat', 'hat'),
    clothes: fabric('body', 'clothes'),
    sleeve: fabric('sleeve', 'clothes'),
    glasses: fabric('hat', 'glasses'),
  };
  material.onBeforeCompile = (shader) => {
    Object.assign(shader.uniforms, paint.uniforms, {
      clothColor: { value: paint.cloth.color },
      bellColor: { value: paint.bell.color },
      hatDye: hat.uniforms.dyeColor,
      hatMark: hat.uniforms.markColor,
      hatPrint: hat.uniforms.print,
      glassesDye: glasses.uniforms.dyeColor,
      glassesMark: glasses.uniforms.markColor,
      glassesPrint: glasses.uniforms.print,
      clothesDye: clothes.uniforms.dyeColor,
      clothesMark: clothes.uniforms.markColor,
      clothesPrint: clothes.uniforms.print,
    });
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        `#include <common>
        attribute vec4 own;
        attribute float piece;
        varying vec4 owned;
        varying vec3 spot;
        varying vec3 egg;
        flat varying float pieceOf;`,
      )
      .replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
        owned = own;
        spot = position;
        pieceOf = piece;
        // Turned with the head, but not with its ears
        egg = normalMatrix * (mat3(bindMatrixInverse) * (mat3(getBoneMatrix(${head.toFixed(1)})) * ${EGG}));`,
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        varying vec4 owned;
        varying vec3 spot;
        varying vec3 egg;
        flat varying float pieceOf;
        #define ear owned.xyz
        #define aside owned.x
        #define ownColor owned.rgb
        #define dyed owned.w
        uniform vec3 clothColor;
        uniform vec3 bellColor;
        uniform vec3 hatDye;
        uniform vec3 hatMark;
        uniform float hatPrint;
        uniform vec3 glassesDye;
        uniform vec3 glassesMark;
        uniform float glassesPrint;
        uniform vec3 clothesDye;
        uniform vec3 clothesMark;
        uniform float clothesPrint;
        ${[...new Set(Object.values(PAINTS).map(({ needs }) => needs))].join('\n')}`,
      )
      .replace(
        '#include <color_fragment>',
        `int piece = int(pieceOf + 0.5);
        ${(Object.keys(PIECES) as Piece[]).map((name) => `if (piece == ${PIECES[name]}) {\n${colors[name]}\n}`).join(' else ')}`,
      )
      .replace('#include <normal_fragment_maps>', `if (piece == ${PIECES.head}) normal = normalize(egg);`)
      .replace(
        '#include <opaque_fragment>',
        `if (piece == ${PIECES.bell}) {
          #include <opaque_fragment>
        } else {
          if (piece != ${PIECES.head}) {
            ${RIM_LIGHT}
          }
          ${SOFTER}
        }`,
      );
  };
  material.customProgramCacheKey = () => 'cat-whole';
  return material;
}

/** Those that are shared by all who look the same, and how many of them there are. */
const made = new Map<string, { shape: THREE.BufferGeometry; users: number }>();
const release = (key: string) => {
  const entry = made.get(key);
  if (!entry || --entry.users > 0) return;
  made.delete(key);
  entry.shape.dispose();
};

/** What one looks like before it's put together, for the graphics card to get ready for it: that goes by what corners have. */
const NOTHING = new THREE.BufferGeometry();
for (const [name, size] of Object.entries(SIZES)) {
  NOTHING.setAttribute(name, new THREE.BufferAttribute(new Float32Array(), size));
}

/**
 * A character from further away, all in one: every part of it would be another thing to draw, for the picture and for every
 * shadow, and there may be a hundred of them.
 */
export class WholeCat {
  readonly root = new THREE.Group();
  private skins: THREE.SkinnedMesh[];
  private material: THREE.Material;
  private skeleton: THREE.Skeleton;
  private key: string | null = null;

  /**
   * `joints` are all there are, each with where it was when its part was made, and `head` is the number of the skull.
   * `middle` is always halfway between its hips and its head, seen from where it stands.
   */
  constructor(
    paint: CatPaint,
    fabrics: Fabrics,
    joints: readonly (readonly [bone: THREE.Bone, rest: THREE.Matrix4])[],
    head: number,
    middle: THREE.Vector3,
  ) {
    this.material = wholePaint(paint, fabrics, head);
    this.skeleton = new THREE.Skeleton(
      joints.map(([bone]) => bone),
      joints.map(([, rest]) => rest),
    );
    this.skins = [this.material, jointOutline].map((material) => {
      const skin = new THREE.SkinnedMesh(NOTHING, material);
      skin.bind(this.skeleton, new THREE.Matrix4());
      skin.receiveShadow = material !== jointOutline;
      if (skin.receiveShadow) castShadows(skin);
      skin.boundingSphere = new THREE.Sphere(middle, REACH);
      skin.userData.ownDetail = true;
      this.root.add(skin);
      return skin;
    });
    this.root.visible = false;
  }

  /** Whether it has a shape to show. */
  get isThere() {
    return this.key !== null;
  }

  /**
   * Shows it with the details of a level. `look` tells apart those that aren't made of the same parts. Whether it has them
   * already: until then it stays what it was, and the parts are still needed if that's nothing.
   */
  show(look: string, parts: () => readonly WholePart[], level: number, lines: boolean) {
    const key = `${look} ${shareAt(level)}`;
    if (key !== this.key) {
      let entry = made.get(key);
      if (!entry) {
        const now = performance.now();
        if (now - lastAt < EVERY) return false;
        const shape = joinParts(parts(), level);
        if (!shape) return false;
        lastAt = now;
        made.set(key, (entry = { shape, users: 0 }));
      }
      entry.users++;
      if (this.key) release(this.key);
      this.key = key;
      for (const skin of this.skins) skin.geometry = entry.shape;
      if (this.skins[0]) castWith(this.skins[0], entry.shape);
    }
    if (this.skins[1]) this.skins[1].layers.mask = Number(lines);
    return true;
  }

  /** Has it not be there until it's made again. */
  forget() {
    if (this.key) release(this.key);
    this.key = null;
    this.root.visible = false;
  }

  dispose() {
    this.root.removeFromParent();
    this.forget();
    this.skeleton.dispose();
    this.material.dispose();
  }
}
