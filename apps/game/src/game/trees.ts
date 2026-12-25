import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, type PropKind } from '@campfire/shared';

import { Crowd } from './crowd';
import { SUN_ONLY } from './fire-light';
import { land } from './here';
import { painted } from './painted';
import { clump } from './plants';
import { place, sameFromBehind, seeThrough, sway, type Air } from './scatter';
import { BLOSSOM, FALL_LEAVES, seasonal, shedding } from './seasons';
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
  { shape = 0, shadows }: { shape?: number; shadows?: THREE.Material } = {},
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
    layer: SUN_ONLY,
    ...(shadows && { shadows }),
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

/** The balls of leaves an oak's crown is made of: where, and how big. */
const CROWN = [
  { at: new THREE.Vector3(0, 3.5, 0), size: 1.25 },
  { at: new THREE.Vector3(0.95, 2.95, 0.25), size: 0.9 },
  { at: new THREE.Vector3(-0.9, 3.05, 0.35), size: 0.92 },
  { at: new THREE.Vector3(0.1, 2.85, 0.95), size: 0.85 },
  { at: new THREE.Vector3(-0.15, 2.95, -0.95), size: 0.95 },
];
/** Half of them are in blossom in spring. */
const OAK_TINTS = {
  spring: { colors: [BLOSSOM, '#a5dc6e'], share: 0.92, light: 1.4 },
  fall: { colors: FALL_LEAVES, share: 0.95, light: 1.05 },
};
/** Where the branches come out of the trunk. */
const FORK = new THREE.Vector3(0, 2.05, 0);

/** From one spot to another, from `thick` to `thin`. */
function branch(from: THREE.Vector3, to: THREE.Vector3, thick: number, thin: number) {
  const way = to.clone().sub(from);
  return new THREE.CylinderGeometry(thin, thick, way.length(), 6)
    .translate(0, way.length() / 2, 0)
    .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), way.normalize()))
    .translate(from.x, from.y, from.z);
}

/** The branches in each ball of leaves, which are all that's left of it in winter. */
function branches(random: () => number) {
  return CROWN.flatMap(({ at, size }) => {
    const out = at.clone().sub(FORK).normalize();
    const start = random() * Math.PI * 2;
    const twigs = [0, 1, 2, 3].map((i) => {
      const turn = start + (i / 4) * Math.PI * 2;
      const aside = new THREE.Vector3(Math.cos(turn), between(random, 0.1, 0.6), Math.sin(turn)).normalize();
      const tip = at.clone().addScaledVector(out.clone().add(aside).normalize(), size * between(random, 0.6, 0.78));
      return branch(FORK.clone().lerp(at, between(random, 0.62, 0.95)), tip, 0.045, 0.012);
    });
    return [
      branch(FORK, at, 0.12, 0.05),
      branch(at, at.clone().addScaledVector(out, size * 0.7), 0.05, 0.012),
      ...twigs,
    ];
  });
}

const rooted = (geometry: THREE.BufferGeometry, root: (corner: number) => THREE.Vector3) => {
  const corners = Array.from({ length: geometry.getAttribute('position').count }, (_, i) => root(i).toArray()).flat();
  return geometry.setAttribute('root', new THREE.Float32BufferAttribute(corners, 3));
};

export function makeOaks(air: Air) {
  const random = createRandom(7);
  const greens: [string, string] = ['#418a50', '#93cc6b'];
  const crown = CROWN.map(({ at, size }) => rooted(clump(random, at.toArray(), size, greens), () => at));
  const wood = [new THREE.CylinderGeometry(0.19, 0.34, 2.6, 9).translate(0, 1.1, 0), ...branches(random)].map(
    (part) => {
      const plain = part.toNonIndexed();
      plain.deleteAttribute('uv');
      const position = plain.getAttribute('position');
      return rooted(painted(plain, '#8a6547'), (i) => new THREE.Vector3().fromBufferAttribute(position, i));
    },
  );
  const material = toon({ vertexColors: true, side: THREE.DoubleSide });
  const leafy = shedding(seasonal(sway(material, air, 0.0018), 'oak', OAK_TINTS));
  // Bare branches cast the shadow of bare branches
  const shadows = shedding(new THREE.MeshDepthMaterial());
  return standing(
    'oak',
    mergeGeometries([...crown, ...wood]),
    snowy(sameFromBehind(seeThrough(leafy, air)), 0.3),
    '#e6f0b8',
    { shadows },
  );
}
