import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, PROPS, type PropKind } from '@campfire/shared';

import { SUN_ONLY } from './fire-light';
import { clump } from './plants';
import { place, sameFromBehind, seeThrough, sway, type Air } from './scatter';
import { BLOSSOM, FALL_LEAVES, seasonal, shedding } from './seasons';
import { snowCapped, snowy } from './settled';
import { painted, toon } from './toon';

export const BARK = '#7a5238';

/** The props of one kind, as copies of one shape, each a little tinted. */
export function standing(
  kind: PropKind,
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  tint: string,
  shape = 0,
) {
  const props = PROPS.filter((prop) => prop.kind === kind && prop.shape === shape);
  const mesh = new THREE.InstancedMesh(geometry, material, props.length);
  const matrix = new THREE.Matrix4();
  props.forEach((prop, i) => {
    place(matrix, prop, prop.rotation, prop.scale);
    mesh.setMatrixAt(i, matrix);
    mesh.setColorAt(i, new THREE.Color('#fff').lerp(new THREE.Color(tint), (i * 0.37) % 1));
  });
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  mesh.layers.set(SUN_ONLY);
  mesh.computeBoundingSphere();
  return mesh;
}

/** Four layers of branches, lighter towards the top, around a trunk. */
export function pineShape() {
  const layers = [0, 1, 2, 3].map((i) => {
    const cone = new THREE.ConeGeometry(1.75 - i * 0.38, 2.1 - i * 0.16, 14, 1, true);
    const position = cone.getAttribute('position');
    const cap = Array.from({ length: position.count }, (_, v) => Number(position.getY(v) > 0));
    cone.setAttribute('cap', new THREE.Float32BufferAttribute(cap, 1));
    // Every other branch hangs lower and further out
    for (let v = 0; v < position.count; v++) {
      if (position.getY(v) > 0) continue;
      const long = v % 2 === 0;
      position.setXYZ(
        v,
        position.getX(v) * (long ? 1.12 : 0.82),
        position.getY(v) - (long ? 0.18 : -0.08),
        position.getZ(v) * (long ? 1.12 : 0.82),
      );
    }
    cone.computeVertexNormals();
    return painted(
      cone.rotateY(i * 0.7).translate(0, 2.2 + i * 1.05, 0),
      ['#3f7d55', '#4b8f5b', '#5ca262', '#74b56b'][i] ?? '',
    );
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
  const oaks = standing(
    'oak',
    mergeGeometries([...crown, ...wood]),
    snowy(sameFromBehind(seeThrough(leafy, air)), 0.3),
    '#e6f0b8',
  );
  // Bare branches cast the shadow of bare branches
  oaks.customDepthMaterial = shedding(new THREE.MeshDepthMaterial());
  return oaks;
}
