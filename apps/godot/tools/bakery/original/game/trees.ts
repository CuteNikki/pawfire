import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, type PropKind } from '@campfire/shared';

import { Crowd } from './crowd';
import { SUN_ONLY } from './fire-light';
import { land } from './here';
import { painted } from './painted';
import { clump, FAR_OFF } from './plants';
import { place, sameFromBehind, seeThrough, sway, type Air } from './scatter';
import { BLOSSOM, FALL_LEAVES, seasonal, shedding, type Tints } from './seasons';
import { snowCapped, snowy } from './settled';
import { toon } from './toon';

export const BARK = '#7a5238';

/** How wide the squares are that they are drawn in, in metres. */
const SQUARE = 40;

/** The props of one kind, as copies of one shape, each a little tinted. */
export function standing(
  kind: PropKind,
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  tint: string,
  { shape = 0, ...more }: { shape?: number; shadows?: THREE.Material; caster?: THREE.BufferGeometry } = {},
) {
  const props = land.props.filter((prop) => prop.kind === kind && prop.shape === shape);
  const [matrices, colors] = [new Float32Array(props.length * 16), new Float32Array(props.length * 3)];
  const matrix = new THREE.Matrix4();
  const [white, tinted] = [new THREE.Color('#fff'), new THREE.Color(tint)];
  props.forEach((prop, i) => {
    place(matrix, prop, prop.rotation, prop.scale);
    matrix.toArray(matrices, i * 16);
    white
      .clone()
      .lerp(tinted, (i * 0.37) % 1)
      .toArray(colors, i * 3);
  });
  return new Crowd(geometry, material, matrices, colors, props.length, {
    square: SQUARE,
    castShadow: true,
    coarser: true,
    layer: SUN_ONLY,
    ...more,
  });
}

/** How many corners the edge of a pine's layer has. */
export const PINE_CORNERS = 14;

/** A pine's layers of branches, from the lowest up: how wide and high they are, and where their middle is. */
export const PINE_LAYERS = ['#3f7d55', '#4b8f5b', '#5ca262', '#74b56b'].map((color, i) => ({
  radius: 1.75 - i * 0.38,
  height: 2.1 - i * 0.16,
  middle: 2.2 + i * 1.05,
  turned: i * 0.7,
  color,
}));
type PineLayer = (typeof PINE_LAYERS)[number];

/** Every other branch hangs lower and further out. */
export const isLongBranch = (corner: number) => corner % 2 === 1;

/** The spot at a corner of a layer's edge, seen from the foot of the pine. */
export function pineCorner({ radius, height, middle, turned }: PineLayer, corner: number) {
  const long = isLongBranch(corner);
  const turn = (corner / PINE_CORNERS) * Math.PI * 2 + turned;
  const out = radius * (long ? 1.12 : 0.82);
  const y = middle - height / 2 - (long ? 0.18 : -0.08);
  return new THREE.Vector3(Math.sin(turn) * out, y, Math.cos(turn) * out);
}

/** Four layers of branches, lighter towards the top, around a trunk. */
export function pineShape() {
  const layers = PINE_LAYERS.map((layer) => {
    const cone = new THREE.ConeGeometry(layer.radius, layer.height, PINE_CORNERS, 1, true);
    cone.rotateY(layer.turned).translate(0, layer.middle, 0);
    const position = cone.getAttribute('position');
    const cap = Array.from({ length: position.count }, (_, v) => Number(position.getY(v) > layer.middle));
    cone.setAttribute('cap', new THREE.Float32BufferAttribute(cap, 1));
    // The corners of the edge come after those at the top, and the first one once more at the end
    for (let corner = 0; corner <= PINE_CORNERS; corner++)
      position.setXYZ(PINE_CORNERS + 1 + corner, ...pineCorner(layer, corner % PINE_CORNERS).toArray());
    cone.computeVertexNormals();
    return painted(cone, layer.color);
  });
  const trunk = painted(new THREE.CylinderGeometry(0.2, 0.32, 1.8, 9).translate(0, 0.6, 0), BARK);
  trunk.setAttribute('cap', new THREE.Float32BufferAttribute(trunk.getAttribute('position').count, 1));
  return mergeGeometries([...layers, trunk]);
}

export function makePines(air: Air) {
  const material = toon({ vertexColors: true, side: THREE.DoubleSide });
  return standing('pine', pineShape(), snowCapped(seeThrough(sway(material, air, 0.0018), air)), '#d5e6c4');
}

/** The balls of leaves a crown is made of: where, and how big. */
type Crown = readonly { at: THREE.Vector3; size: number }[];
const ball = (x: number, y: number, z: number, size: number) => ({ at: new THREE.Vector3(x, y, z), size });

/** A tree with a round crown, which loses its leaves in winter. */
interface Leafy {
  crown: Crown;
  /** Where the branches come out of the trunk, and how thick the thickest of them is, in metres. */
  fork: THREE.Vector3;
  thick: number;
  trunk: readonly THREE.BufferGeometry[];
  bark: string;
  greens: [dark: string, light: string];
  tints: Tints;
  /** The color some of them are tinted with, up to all of it. */
  tint: string;
  leaves?: Parameters<typeof clump>[4];
}

/** Half of them are in blossom in spring. */
const OAK: Leafy = {
  crown: [
    ball(0, 3.5, 0, 1.25),
    ball(0.95, 2.95, 0.25, 0.9),
    ball(-0.9, 3.05, 0.35, 0.92),
    ball(0.1, 2.85, 0.95, 0.85),
    ball(-0.15, 2.95, -0.95, 0.95),
  ],
  fork: new THREE.Vector3(0, 2.05, 0),
  thick: 0.12,
  trunk: [new THREE.CylinderGeometry(0.19, 0.34, 2.6, 9).translate(0, 1.1, 0)],
  bark: '#8a6547',
  greens: ['#418a50', '#93cc6b'],
  tints: {
    spring: { colors: [BLOSSOM, '#a5dc6e'], share: 0.92, light: 1.4 },
    fall: { colors: FALL_LEAVES, share: 0.95, light: 1.05 },
  },
  tint: '#e6f0b8',
};

/** From one spot to another, from `thick` to `thin`. */
function branch(from: THREE.Vector3, to: THREE.Vector3, thick: number, thin: number) {
  const way = to.clone().sub(from);
  return new THREE.CylinderGeometry(thin, thick, way.length(), 6)
    .translate(0, way.length() / 2, 0)
    .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), way.normalize()))
    .translate(from.x, from.y, from.z);
}

/** The branches in each ball of leaves, which are all that's left of it in winter. */
function branches(random: () => number, { crown, fork, thick }: Leafy) {
  const thin = thick * 0.1;
  return crown.flatMap(({ at, size }) => {
    const out = at.clone().sub(fork).normalize();
    const start = random() * Math.PI * 2;
    const twigs = [0, 1, 2, 3].map((i) => {
      const turn = start + (i / 4) * Math.PI * 2;
      const aside = new THREE.Vector3(Math.cos(turn), between(random, 0.1, 0.6), Math.sin(turn)).normalize();
      const tip = at.clone().addScaledVector(out.clone().add(aside).normalize(), size * between(random, 0.6, 0.78));
      return branch(fork.clone().lerp(at, between(random, 0.62, 0.95)), tip, thick * 0.38, thin);
    });
    return [
      branch(fork, at, thick, thick * 0.42),
      branch(at, at.clone().addScaledVector(out, size * 0.7), thick * 0.42, thin),
      ...twigs,
    ];
  });
}

const rooted = (geometry: THREE.BufferGeometry, root: (corner: number) => THREE.Vector3) => {
  const corners = Array.from({ length: geometry.getAttribute('position').count }, (_, i) => root(i).toArray()).flat();
  return geometry.setAttribute('root', new THREE.Float32BufferAttribute(corners, 3));
};
/** What the wind and the seasons leave where it is. */
function firm(part: THREE.BufferGeometry, color: string) {
  const plain = part.index ? part.toNonIndexed() : part;
  plain.deleteAttribute('uv');
  const position = plain.getAttribute('position');
  return rooted(painted(plain, color), (i) => new THREE.Vector3().fromBufferAttribute(position, i));
}

function makeLeafy(
  kind: 'oak' | 'birch' | 'oldTree',
  air: Air,
  tree: Leafy,
  more: readonly THREE.BufferGeometry[] = [],
) {
  const random = createRandom(7);
  const { crown, greens, tints, tint, trunk, bark, leaves } = tree;
  const crownOf = (random: () => number, leaves: Leafy['leaves']) =>
    crown.map(({ at, size }) => rooted(clump(random, at.toArray(), size, greens, leaves), () => at));
  const green = crownOf(random, leaves);
  const wood = [...trunk, ...branches(random, tree)].map((part) => firm(part, bark));
  const material = toon({ vertexColors: true, side: THREE.DoubleSide });
  const leafy = shedding(seasonal(sway(material, air, SWAYS[kind]), kind, tints));
  // Bare branches cast the shadow of bare branches
  const shadows = shedding(new THREE.MeshDepthMaterial());
  const shape = mergeGeometries([...green, ...wood, ...more]);
  // Nobody can count the leaves in a shadow
  const caster = mergeGeometries([...crownOf(createRandom(8), FAR_OFF), ...wood]);
  return standing(kind, shape, snowy(sameFromBehind(seeThrough(leafy, air)), 0.3), tint, { shadows, caster });
}
/** How much they give way to the wind. Thick ones hardly do. */
const SWAYS = { oak: 0.0018, birch: 0.0024, oldTree: 0.0004 };

export const makeOaks = (air: Air) => makeLeafy('oak', air, OAK);

/** White and slim, with leaves like gold in fall. */
const BIRCH: Leafy = {
  crown: [
    ball(0.05, 4.75, 0.02, 0.62),
    ball(0.34, 4.05, 0.16, 0.66),
    ball(-0.36, 3.85, 0.1, 0.68),
    ball(0.06, 3.5, -0.42, 0.66),
    ball(0.1, 3.05, 0.42, 0.56),
    ball(-0.32, 2.75, -0.3, 0.46),
  ],
  fork: new THREE.Vector3(0, 2.2, 0),
  thick: 0.06,
  trunk: [
    new THREE.CylinderGeometry(0.035, 0.085, 2.1, 8).translate(0, 3.3, 0),
    new THREE.CylinderGeometry(0.085, 0.15, 2.7, 8).translate(0, 0.95, 0),
  ],
  bark: '#f1ebe0',
  greens: ['#6aa04a', '#b9d968'],
  tints: {
    spring: { colors: ['#b8e678'], share: 0.7, light: 1.12 },
    fall: { colors: ['#f7c63f', '#ffd95e', '#f3b235'], share: 0.96, light: 1.12 },
  },
  tint: '#f1f3ea',
  leaves: { count: 34, wider: 1.05, detail: 1 },
};
/** How thick a birch's trunk is, so high up, in metres. */
const birchAt = (height: number) => 0.15 - (Math.min(height, 2.3) / 2.3) * 0.065;

export function makeBirches(air: Air) {
  const random = createRandom(19);
  // The dark marks on their bark
  const marks = Array.from({ length: 15 }, (_, i) => {
    const height = 0.1 + i * 0.15 + between(random, -0.04, 0.04);
    const wide = between(random, 0.05, 0.14);
    const mark = new THREE.BoxGeometry(wide, between(random, 0.02, 0.045), 0.03);
    return firm(mark.translate(0, height, birchAt(height) - 0.008).rotateY(i * 2.4 + random()), '#4d454b');
  });
  return makeLeafy('birch', air, BIRCH, marks);
}

/** Its trunk from the roots up: how far out and how high, in metres. */
const OLD_TRUNK = [
  [1.45, -0.4],
  [1.12, 0.1],
  [0.92, 0.55],
  [0.8, 1.3],
  [0.74, 2.2],
  [0.82, 3],
  [0.62, 3.6],
] as const;
function oldTrunk() {
  const corners = 18;
  const trunk = new THREE.LatheGeometry(
    OLD_TRUNK.map(([out, up]) => new THREE.Vector2(out, up)),
    corners,
  );
  const position = trunk.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    // Roots go out to all sides, and further up it's only a little uneven
    const turn = Math.atan2(z, x);
    const low = THREE.MathUtils.smoothstep(1.1 - y, 0, 1.2);
    const wide = 1 + Math.sin(turn * 5 + 0.7) * (0.05 + low * 0.16) + Math.sin(turn * 3 + y * 0.8) * 0.05;
    position.setXYZ(i, x * wide + Math.sin(y * 1.1) * 0.12, y, z * wide);
  }
  trunk.computeVertexNormals();
  return trunk;
}

/** One of a kind, and all of it in blossom in spring. */
const OLD: Leafy = {
  crown: [
    ball(0.1, 7.2, 0, 2.3),
    ball(2.3, 5.9, 0.7, 1.9),
    ball(-2.2, 6.1, 1.1, 1.95),
    ball(0.6, 5.7, 2.5, 1.8),
    ball(-0.4, 6, -2.4, 1.95),
    ball(2, 5.7, -1.9, 1.6),
    ball(-2.7, 5.5, -1.1, 1.55),
    ball(3.5, 5, -0.4, 1.2),
    ball(-1.7, 5, 2.7, 1.25),
  ],
  fork: new THREE.Vector3(0, 3.3, 0),
  thick: 0.42,
  trunk: [oldTrunk()],
  bark: '#80603f',
  greens: ['#3f8a4c', '#a3d271'],
  tints: {
    spring: { colors: [BLOSSOM], share: 0.94, light: 1.42 },
    fall: { colors: ['#f0933b'], share: 0.95, light: 1.08 },
  },
  tint: '#ffffff',
  leaves: { count: 110, wider: 0.72, detail: 2 },
};

/** The lanterns in the old tree, each on a branch: which one, how far along it, and how long its string is, in metres. */
const HANGING = [
  [1, 0.8, 2],
  [2, 0.85, 1.9],
  [3, 0.9, 2.1],
  [4, 0.85, 2.3],
  [5, 0.95, 1.6],
  [6, 0.9, 1.9],
  [7, 0.85, 1.3],
  [8, 0.95, 1.5],
] as const;
/** Where they hang, seen from its foot, and how long their strings are. */
export const LANTERNS = HANGING.flatMap(([which, along, long]) => {
  const crown = OLD.crown[which];
  if (!crown) return [];
  const { x, y, z } = OLD.fork.clone().lerp(crown.at, along);
  return [[x, y - long, z, long] as const];
});

export const makeOldTrees = (air: Air) => makeLeafy('oldTree', air, OLD);
