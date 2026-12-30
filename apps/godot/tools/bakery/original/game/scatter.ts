import * as THREE from 'three';

import { between, type Point } from '@campfire/shared';

import { Crowd } from './crowd';
import { land } from './here';
import { PUSHES } from './rustle';

export interface Spot {
  x: number;
  y: number;
  z: number;
}

/** What moves plants, shared by all of their shaders. */
export interface Air {
  /** Seconds, for the wind. */
  time: { value: number };
  /** Spots that push plants aside, and how far. */
  pushes: { value: THREE.Vector4[] };
  /** Where the player is, seen from the camera, in metres: to the left, down and ahead. */
  sight: { value: THREE.Vector3 };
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

export const onGround = (x: number, z: number): Spot => ({ x, y: land.terrainHeight(x, z), z });

export function randomSpot(random: () => number): Spot {
  const { x, z } = land.anywhere(random);
  return onGround(x, z);
}

/** Whether nothing stands within `margin` metres of a spot, and it's `beyond` as many of any camp and off the ways. */
export function isFree({ x, z }: Spot, margin: number, beyond = 1.9) {
  if (land.campDistance(x, z) < beyond || land.isOnPath(x, z, margin)) return false;
  return land.near(x, z).every((prop) => Math.hypot(prop.x - x, prop.z - z) > prop.radius + margin);
}

/** Who grows where, so that nothing grows inside something else. */
export class Room {
  private taken = new Map<number, { x: number; z: number; radius: number }[]>();

  /** Whether nothing is within `radius` metres of a spot. */
  isFree({ x, z }: Spot, radius: number) {
    // Nothing is wider than one of the squares it's kept in
    for (const [dx, dz] of AROUND) {
      const near = this.taken.get(key(x + dx, z + dz));
      if (near?.some((other) => (other.x - x) ** 2 + (other.z - z) ** 2 < (other.radius + radius) ** 2)) return false;
    }
    return true;
  }

  /** Takes a spot, unless it's too close to something. */
  take(spot: Spot, radius: number) {
    if (!this.isFree(spot, radius)) return false;
    this.reserve(spot, radius);
    return true;
  }

  /** Takes it whatever is there. */
  reserve({ x, z }: Point, radius: number) {
    const square = this.taken.get(key(x, z)) ?? [];
    square.push({ x, z, radius });
    this.taken.set(key(x, z), square);
  }
}

const SQUARE = 2;
const key = (x: number, z: number) => Math.floor(x / SQUARE) * 4096 + Math.floor(z / SQUARE);
const AROUND = [-1, 0, 1].flatMap((x) => [-1, 0, 1].map((z) => [x * SQUARE, z * SQUARE] as const));

/** A patch that one kind of plant grows in. */
export interface Bed extends Spot {
  radius: number;
  /** The heaps it's made of, one next to the other, so that no two beds have the same shape. */
  heaps: { x: number; z: number; radius: number }[];
}

/** Wanders off from a spot, leaving heaps of any size behind. */
function makeHeaps(random: () => number, { x, z }: Spot, radius: number) {
  const heaps = [];
  let turn = random() * Math.PI * 2;
  for (let left = Math.floor(between(random, 2, 6)); left > 0; left--) {
    const size = radius * between(random, 0.25, 0.7);
    heaps.push({ x, z, radius: size });
    turn += between(random, -1.3, 1.3);
    x += Math.cos(turn) * size * 1.3;
    z += Math.sin(turn) * size * 1.3;
  }
  return heaps;
}

/** Around 0, mostly within 1 of it, and sometimes far off. */
const spread = (random: () => number) => Math.sqrt(-2 * Math.log(1 - random())) * Math.cos(random() * Math.PI * 2);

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
    const bed = { ...spot, radius, heaps: makeHeaps(random, spot, radius) };
    beds.push(bed);
    taken.push(bed);
  }
  return beds;
}

/** Finds spots in some beds: close together in the middle, and thinning out until there's only one here and there. */
export function spotsIn(random: () => number, beds: readonly Bed[]): () => (Spot & { bed: Bed }) | null {
  const heaps = beds.flatMap((bed) => bed.heaps.map((heap) => ({ ...heap, bed })));
  const widest = Math.max(...heaps.map(({ radius }) => radius));
  return () => {
    for (;;) {
      const heap = heaps[Math.floor(random() * heaps.length)];
      if (!heap) return null;
      // Big heaps hold more
      if (random() > (heap.radius / widest) ** 1.6) continue;
      const reach = heap.radius * (random() < 0.2 ? 1.7 : 0.62);
      const [x, z] = [heap.x + spread(random) * reach, heap.z + spread(random) * reach];
      // With holes in it
      if (random() > patches(x * 7, z * 7) * 1.7) continue;
      return { ...onGround(x, z), bed: heap.bed };
    }
  };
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
  options: ConstructorParameters<typeof Crowd>[5],
) {
  const [matrices, colors] = [new Float32Array(count * 16), new Float32Array(count * 3)];
  const matrix = new THREE.Matrix4();
  const color = new THREE.Color();
  let placed = 0;
  for (let attempt = 0; attempt < count * 20 && placed < count; attempt++) {
    if (!put(matrix, color)) continue;
    matrix.toArray(matrices, placed * 16);
    color.toArray(colors, placed * 3);
    placed++;
  }
  return new Crowd(geometry, material, matrices, colors, placed, options);
}

type Shader = Parameters<THREE.Material['onBeforeCompile']>[0];

/** Changes a material's shader, on top of earlier changes. The name tells different changes apart. */
export function changeShader<Material extends THREE.Material>(
  material: Material,
  name: string,
  change: (shader: Shader) => void,
) {
  const earlier = material.onBeforeCompile;
  const key = Object.hasOwn(material, 'customProgramCacheKey') ? material.customProgramCacheKey() : '';
  material.onBeforeCompile = (shader, renderer) => {
    earlier.call(material, shader, renderer);
    change(shader);
  };
  material.customProgramCacheKey = () => `${key} ${name}`;
  return material;
}

/** Whether a material's shader was changed at all, or by a change whose name begins like that. */
export const isChanged = (material: THREE.Material, name = '') =>
  Object.hasOwn(material, 'customProgramCacheKey') && material.customProgramCacheKey().includes(` ${name}`);

/** Lets a material's corners sway in the wind, more the higher up they are. */
export const sway = <Material extends THREE.Material>(material: Material, air: Air, strength: number) =>
  changeShader(material, `sway-${strength}`, (shader) => {
    shader.uniforms.time = air.time;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nuniform float time;')
      .replace(
        '#include <begin_vertex>',
        `vec3 transformed = position;
        vec2 spot = instanceMatrix[3].xz;
        float wind = sin(time * 1.6 + spot.x * 0.35 + spot.y * 0.25) + 0.4 * sin(time * 3.7 + spot.x);
        transformed.xz += wind * ${strength.toFixed(4)} * position.y * position.y;`,
      );
  });

/** How far away from the camera plants give way at most, in metres. */
const GIVES_WAY = 20;

/**
 * Lets a plant give way to whoever walks through it: it leans aside by at most `reach` metres, and shakes. All
 * of it moves as one, as pushing every corner on its own would stretch its leaves and flowers. `size` is how
 * high and wide it is, in metres.
 */
export const giveWay = <Material extends THREE.Material>(material: Material, air: Air, reach: number, size: number) =>
  changeShader(material, `give-way-${reach}-${size}`, (shader) => {
    shader.uniforms.pushes = air.pushes;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', `#include <common>\nuniform vec4 pushes[${PUSHES}];`)
      .replace(
        '#include <project_vertex>',
        `vec3 root = instanceMatrix[3].xyz;
        vec2 give = vec2(0.0);
        // Nobody sees it from far away
        if (distance(root.xz, cameraPosition.xz) < ${GIVES_WAY.toFixed(1)}) for (int i = 0; i < ${PUSHES}; i++) {
          vec2 away = root.xz - pushes[i].xz;
          float gap = length(away);
          // Not from high above it
          float near = (1.0 - smoothstep(0.1, ${(0.7 + size * 0.5).toFixed(3)}, gap)) * (1.0 - smoothstep(0.5, 1.1, pushes[i].y - root.y));
          // Players push it aside, and what's more or less than that shakes it, each plant in its own direction
          float shake = pushes[i].w > 0.72 ? pushes[i].w - 1.0 : pushes[i].w;
          give += (away / max(gap, 0.12) * pushes[i].w + vec2(cos(root.x * 7.0), sin(root.z * 7.0)) * shake) * near;
        }
        // Its root stays where it is
        float height = (instanceMatrix * vec4(transformed, 1.0)).y - root.y;
        give *= ${reach.toFixed(3)} / max(1.0, length(give)) * max(0.0, height) / ${size.toFixed(3)};
        vec3 lean = vec3(give.x, -0.35 * length(give), give.y);
        // Into the copy's own turn and scale
        transformed += transpose(mat3(instanceMatrix)) * lean / dot(instanceMatrix[1].xyz, instanceMatrix[1].xyz);
        #include <project_vertex>`,
      );
  });

/** How much of a spot is left out for the player to be seen, from 0 to 1, by where both are, seen from the camera. */
export const hiddenAt = (closest: number, wider = 0) => `float hiddenAt(vec3 seen, vec3 sight) {
  float ahead = seen.z;
  // Wide enough for the player and what's around them
  float aside = length(seen.xy / max(ahead, 0.01) - sight.xy / max(sight.z, 0.01));
  float hidden = (1.0 - smoothstep(${(0.2 + wider).toFixed(2)}, ${(0.26 + wider).toFixed(2)}, aside)) * smoothstep(${closest.toFixed(2)}, ${(closest * 2.2).toFixed(2)}, sight.z - ahead);
  return max(hidden, 1.0 - smoothstep(${(1 + wider * 5).toFixed(2)}, ${(1.2 + wider * 5).toFixed(2)}, length(seen)));
}`;

/** What the same material without any holes defines, for where nothing is in the way. */
export const WHOLE = 'WHOLE';

/**
 * Leaves out what's between the camera and the player, so that they can see themselves in the woods, up to
 * `closest` metres in front of them. Drawn lines need to clear a little `wider`, or they are all that's left at the edge.
 */
export const seeThrough = <Material extends THREE.Material>(material: Material, air: Air, closest = 0.5, wider = 0) =>
  changeShader(material, `see-through-${closest}-${wider}`, (shader) => {
    shader.uniforms.sight = air.sight;
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 seen;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nseen = -mvPosition.xyz;');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>\nuniform vec3 sight;\nvarying vec3 seen;\n${hiddenAt(closest, wider)}`,
      )
      .replace(
        '#include <clipping_planes_fragment>',
        `#include <clipping_planes_fragment>
        #ifndef ${WHOLE}
          // With a soft edge of ever fewer dots
          float dots = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
          if (hiddenAt(seen, sight) > dots) discard;
        #endif`,
      );
  });

/** Lights both sides of a material's triangles by the same normal. Leaves seen from behind would be dark. */
export const sameFromBehind = <Material extends THREE.Material>(material: Material) =>
  changeShader(material, 'both-sides', (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <normal_fragment_begin>',
      'vec3 normal = normalize(vNormal);\nvec3 nonPerturbedNormal = normal;',
    );
  });

/** Lit like the ground, whichever way something is turned: shade would make a pebble of a puff of dust. */
export const litFromAbove = (parameters: THREE.MeshLambertMaterialParameters) =>
  changeShader(new THREE.MeshLambertMaterial(parameters), 'from-above', (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <defaultnormal_vertex>',
      'vec3 transformedNormal = normalMatrix * vec3(0.0, 1.0, 0.0);',
    );
  });

/**
 * For thin leaves, lit like the ground they stand on, so they blend into it. They give way by up to `reach` metres at
 * `height`, and taller plants are stiffer.
 */
export function leaves(
  air: Air,
  strength: number,
  [reach, height]: readonly [number, number],
  parameters: THREE.MeshLambertMaterialParameters = {},
) {
  const material = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide, ...parameters });
  return sameFromBehind(giveWay(sway(material, air, strength), air, reach, height));
}
