import * as THREE from 'three';

import { between, isOnPath, PROPS, terrainHeight } from '@campfire/shared';

export interface Spot {
  x: number;
  y: number;
  z: number;
}

/** Seconds, shared by everything that sways. */
export interface Clock {
  value: number;
}

const helper = new THREE.Object3D();

/** Puts a copy at a spot, turned and scaled. */
export function place(matrix: THREE.Matrix4, spot: Spot, rotation: number, scale: number) {
  helper.position.set(spot.x, spot.y, spot.z);
  helper.rotation.set(0, rotation, 0);
  helper.scale.setScalar(scale);
  helper.updateMatrix();
  matrix.copy(helper.matrix);
}

export function randomSpot(random: () => number): Spot {
  const x = between(random, -48, 48);
  const z = between(random, -48, 48);
  return { x, y: terrainHeight(x, z), z };
}

/** Whether nothing stands within `margin` metres of a spot, and it's away from the camp and the path. */
export function isFree({ x, z }: Spot, margin: number, camp = 8.5) {
  if (Math.hypot(x, z) < camp || isOnPath(x, z, margin)) return false;
  return PROPS.every((prop) => Math.hypot(prop.x - x, prop.z - z) > prop.radius + margin);
}

/** A patch that one kind of plant grows in. */
export interface Bed extends Spot {
  radius: number;
}

/** Picks places for beds, apart from each other and from the `taken` ones, to which it adds them. */
export function makeBeds(
  random: () => number,
  count: number,
  [min, max]: readonly [number, number],
  fits: (spot: Spot) => boolean,
  taken: Bed[] = [],
) {
  const beds: Bed[] = [];
  for (let attempt = 0; attempt < count * 200 && beds.length < count; attempt++) {
    const spot = randomSpot(random);
    const radius = between(random, min, max);
    if (!fits(spot)) continue;
    if (taken.some((bed) => Math.hypot(bed.x - spot.x, bed.z - spot.z) < (bed.radius + radius) * 0.9)) continue;
    const bed = { ...spot, radius };
    beds.push(bed);
    taken.push(bed);
  }
  return beds;
}

/** A spot in one of the beds: close together in the middle, thinning out towards a ragged edge. */
export function spotIn(random: () => number, beds: readonly Bed[]): Spot & { bed: Bed } {
  const widest = Math.max(...beds.map(({ radius }) => radius));
  let bed: Bed | undefined;
  // Big beds hold more
  while (!bed || random() > (bed.radius / widest) ** 2) {
    bed = beds[Math.floor(random() * beds.length)] ?? { x: 0, y: 0, z: 0, radius: widest };
  }
  const turn = random() * Math.PI * 2;
  const edge = 0.78 + 0.2 * Math.sin(turn * 2 + bed.x) + 0.14 * Math.sin(turn * 5 + bed.z);
  const away = bed.radius * edge * random() ** 0.62;
  const [x, z] = [bed.x + Math.cos(turn) * away, bed.z + Math.sin(turn) * away];
  return { x, y: terrainHeight(x, z), z, bed };
}

/** Between 0 and 1, in soft patches a few metres wide. */
export function patches(x: number, z: number) {
  return (Math.sin(x * 0.21 + Math.sin(z * 0.17) * 1.7) + Math.sin(z * 0.26 + Math.sin(x * 0.13) * 2.1)) / 4 + 0.5;
}

/** Many copies of one shape. `put` sets one copy's place and color, or returns false to try another spot. */
export function scatter(
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  count: number,
  put: (matrix: THREE.Matrix4, color: THREE.Color) => boolean,
) {
  const mesh = new THREE.InstancedMesh(geometry, material, count);
  const matrix = new THREE.Matrix4();
  const color = new THREE.Color();
  let placed = 0;
  for (let attempt = 0; attempt < count * 12 && placed < count; attempt++) {
    if (!put(matrix, color)) continue;
    mesh.setMatrixAt(placed, matrix);
    mesh.setColorAt(placed, color);
    placed++;
  }
  mesh.count = placed;
  mesh.receiveShadow = true;
  mesh.computeBoundingSphere();
  return mesh;
}

/** Lets a material's corners sway in the wind, more the higher up they are. */
export function sway<Material extends THREE.Material>(material: Material, time: Clock, strength: number) {
  material.onBeforeCompile = (shader) => {
    shader.uniforms.time = time;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nuniform float time;')
      .replace(
        '#include <begin_vertex>',
        `vec3 transformed = position;
        vec2 spot = instanceMatrix[3].xz;
        float wind = sin(time * 1.6 + spot.x * 0.35 + spot.y * 0.25) + 0.4 * sin(time * 3.7 + spot.x);
        transformed.xz += wind * ${strength.toFixed(4)} * position.y * position.y;`,
      );
  };
  material.customProgramCacheKey = () => `sway-${strength}`;
  return material;
}

/** Lights both sides of a material's triangles by the same normal. Leaves seen from behind would be dark. */
export function sameFromBehind<Material extends THREE.Material>(material: Material) {
  const { onBeforeCompile } = material;
  const key = material.customProgramCacheKey();
  material.onBeforeCompile = (shader, renderer) => {
    onBeforeCompile.call(material, shader, renderer);
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <normal_fragment_begin>',
      'vec3 normal = normalize(vNormal);\nvec3 nonPerturbedNormal = normal;',
    );
  };
  material.customProgramCacheKey = () => `${key}-both`;
  return material;
}

/** For thin leaves, lit like the ground they stand on, so they blend into it. */
export const leaves = (time: Clock, strength: number, parameters: THREE.MeshLambertMaterialParameters = {}) =>
  sameFromBehind(sway(new THREE.MeshLambertMaterial({ side: THREE.DoubleSide, ...parameters }), time, strength));
