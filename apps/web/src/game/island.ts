import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import {
  between,
  CAMPFIRE,
  createRandom,
  DOCK,
  isOnPath,
  pathDistance,
  PROPS,
  terrainHeight,
  WADE_DEPTH,
  WORLD_HALF_SIZE,
  type Prop,
  type PropKind,
} from '@campfire/shared';

import { disposeTree, drawn, outlined, painted, toon } from './toon';

const COLORS = {
  grass: '#7fb75c',
  meadow: '#a3c962',
  sand: '#efd9a4',
  wetSand: '#cfb27c',
  dirt: '#c99a67',
  bark: '#7a5238',
  wood: '#b98352',
  darkWood: '#96653f',
  stone: '#9ba1a8',
  canvas: '#f3e6cb',
};

/** How far the bare ground around the fire reaches. */
const CLEARING = 6.6;

const WORLD_SIZE = WORLD_HALF_SIZE * 2;

/** Everything on the island that stands still or moves by itself. */
export class Island {
  readonly root = new THREE.Group();
  /** Seconds, shared by everything that sways. */
  private time = { value: 0 };
  private flames: THREE.Mesh[] = [];
  private embers: THREE.Points;
  private fireLight = new THREE.PointLight('#ff9a4a', 14, 12, 1.8);

  constructor() {
    this.root.add(makeGround(), this.makeSea(), this.makeGrass(), makeFlowers(), makeDock());
    this.root.add(this.makePines(), makeRocks());

    for (const prop of PROPS) {
      const make = HAND_MADE[prop.kind];
      if (!make) continue;
      const object = make();
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      this.root.add(object);
    }

    this.embers = makeEmbers();
    this.root.add(this.makeFlames(), this.embers);
  }

  update(seconds: number) {
    this.time.value += seconds;
    const time = this.time.value;
    this.flames.forEach((flame, i) => {
      const flicker = Math.sin(time * (9 + i * 2.3) + i * 2) * 0.12 + Math.sin(time * (5.3 + i)) * 0.08;
      flame.scale.set(1 - flicker * 0.5, 1 + flicker, 1 - flicker * 0.5);
      flame.rotation.y = time * (0.6 + i * 0.3);
    });
    this.fireLight.intensity = 14 + Math.sin(time * 11) * 1.6 + Math.sin(time * 7.3) * 1.6;

    const embers = this.embers.geometry.getAttribute('position');
    for (let i = 0; i < embers.count; i++) {
      const age = (time * 0.35 + i / embers.count) % 1;
      const angle = i * 2.4 + time * 0.8;
      embers.setXYZ(i, Math.cos(angle) * 0.35 * age, 0.4 + age * 2.6, Math.sin(angle) * 0.35 * age);
    }
    embers.needsUpdate = true;
  }

  dispose() {
    disposeTree(this.root);
    this.root.traverse((object) => {
      if (!(object instanceof THREE.Mesh || object instanceof THREE.Points)) return;
      for (const material of [object.material].flat() as THREE.Material[]) {
        if ('map' in material && material.map instanceof THREE.Texture) material.map.dispose();
        material.dispose();
      }
      if (object instanceof THREE.InstancedMesh) object.dispose();
    });
  }

  /** Lets a material's corners sway in the wind, more the higher up they are. */
  private sway(material: THREE.Material, strength: number) {
    material.onBeforeCompile = (shader) => {
      shader.uniforms.time = this.time;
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

  private makeGrass() {
    const random = createRandom(77);
    const blades = [0, 1, 2, 3, 4].map((i) => {
      const height = 0.2 + (i % 3) * 0.07;
      const blade = new THREE.BufferGeometry();
      blade.setAttribute(
        'position',
        new THREE.Float32BufferAttribute([-0.035, 0, 0, 0.035, 0, 0, 0.02, height, height * 0.35], 3),
      );
      // Lit like the ground they stand on, so they blend into it
      blade.setAttribute('normal', new THREE.Float32BufferAttribute([0, 1, 0, 0, 1, 0, 0, 1, 0], 3));
      return blade.rotateY(i * 1.26).translate(Math.cos(i * 2.1) * 0.07, 0, Math.sin(i * 2.1) * 0.07);
    });
    // Turning the blades turned their normals with them, around the axis they point along, so they still point up
    const geometry = mergeGeometries(blades);
    const material = this.sway(new THREE.MeshLambertMaterial({ side: THREE.DoubleSide }), 0.9);
    const { onBeforeCompile } = material;
    material.onBeforeCompile = (shader, renderer) => {
      onBeforeCompile.call(material, shader, renderer);
      // Seen from behind, a blade would be lit from below
      shader.fragmentShader = shader.fragmentShader.replace(
        '#include <normal_fragment_begin>',
        'vec3 normal = normalize(vNormal);\nvec3 nonPerturbedNormal = normal;',
      );
    };

    return scatter(geometry, material, 15000, (matrix, color) => {
      const spot = randomSpot(random);
      if (spot.y < 1.05 || Math.hypot(spot.x, spot.z) < 7.5 || isOnPath(spot.x, spot.z, 0.2)) return false;
      place(matrix, spot, random() * Math.PI * 2, between(random, 0.8, 1.5));
      color.copy(grassColor(spot.x, spot.z)).multiplyScalar(between(random, 0.9, 1.12));
      return true;
    });
  }

  private makePines() {
    const layers = [0, 1, 2, 3].map((i) => {
      const cone = new THREE.ConeGeometry(1.75 - i * 0.38, 2.1 - i * 0.16, 14, 1, true);
      const position = cone.getAttribute('position');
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
    const trunk = painted(new THREE.CylinderGeometry(0.2, 0.32, 1.8, 9).translate(0, 0.6, 0), COLORS.bark);
    const material = toon({ vertexColors: true, side: THREE.DoubleSide });
    return standing('pine', mergeGeometries([...layers, trunk]), this.sway(material, 0.0018), '#d5e6c4');
  }

  private makeFlames() {
    const group = new THREE.Group();
    group.position.set(CAMPFIRE.x, terrainHeight(CAMPFIRE.x, CAMPFIRE.z), CAMPFIRE.z);
    const colors = ['#f2702e', '#ffa53b', '#ffe38a'];
    colors.forEach((color, i) => {
      const profile = [
        [0, 0],
        [0.3, 0.12],
        [0.34, 0.3],
        [0.2, 0.62],
        [0.07, 0.9],
        [0, 1.05],
      ].map(([x = 0, y = 0]) => new THREE.Vector2(x, y));
      const size = 1 - i * 0.27;
      const geometry = new THREE.LatheGeometry(new THREE.SplineCurve(profile).getPoints(14), 9).scale(size, size, size);
      const flame = new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.82 }));
      flame.position.y = 0.14;
      // The smaller, brighter flames are inside, so they have to be drawn over the outer one
      flame.renderOrder = i + 1;
      flame.material.depthWrite = false;
      this.flames.push(flame);
      group.add(flame);
    });
    this.fireLight.position.y = 1;
    group.add(this.fireLight);
    return group;
  }

  private makeSea() {
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      fog: true,
      uniforms: {
        ...THREE.UniformsUtils.clone(THREE.UniformsLib.fog),
        ground: { value: makeDepthMap() },
        shallow: { value: new THREE.Color('#7fdccb') },
        deep: { value: new THREE.Color('#2f8fae') },
        foam: { value: new THREE.Color('#f7fffb') },
      },
      vertexShader: `
        varying vec2 spot;
        varying float away;
        #include <fog_pars_vertex>
        void main() {
          vec4 world = modelMatrix * vec4(position, 1.0);
          spot = world.xz;
          vec4 mvPosition = viewMatrix * world;
          away = -mvPosition.z;
          gl_Position = projectionMatrix * mvPosition;
          #include <fog_vertex>
        }`,
      fragmentShader: `
        uniform float time;
        uniform sampler2D ground;
        uniform vec3 shallow;
        uniform vec3 deep;
        uniform vec3 foam;
        varying vec2 spot;
        varying float away;
        #include <common>
        #include <fog_pars_fragment>

        float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
        float noise(vec2 p) {
          vec2 cell = floor(p);
          vec2 f = fract(p);
          f = f * f * (3.0 - 2.0 * f);
          return mix(
            mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
            mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
        }

        void main() {
          float depth = -texture2D(ground, spot / ${WORLD_SIZE.toFixed(1)} + 0.5).r;
          float ripple = noise(spot * 0.55 + time * 0.25) + noise(spot * 0.9 - time * 0.2);

          vec3 color = mix(shallow, deep, smoothstep(0.1, 3.4, depth + (ripple - 1.0) * 0.25));
          // Long, thin glints that drift along, too fine to draw far away
          float glint = noise(vec2(spot.x * 0.5 + time * 0.3, spot.y * 2.2 - time * 0.12));
          color = mix(color, foam, smoothstep(0.83, 0.87, glint) * 0.35 * (1.0 - smoothstep(25.0, 110.0, away)));

          // Waves that roll in and fade out on the beach
          float wave = fract(depth * 1.3 + time * 0.16);
          float line = smoothstep(0.86, 0.9, wave + (ripple - 1.0) * 0.12) * (1.0 - smoothstep(0.25, 1.1, depth));
          float edge = 1.0 - smoothstep(0.05, 0.09, depth + (ripple - 1.0) * 0.07);
          float white = max(line * 0.75, edge);
          color = mix(color, foam, white);

          gl_FragColor = vec4(color, max(white, smoothstep(-0.02, 1.4, depth) * 0.35 + 0.57));
          #include <colorspace_fragment>
          #include <fog_fragment>
        }`,
    });
    material.uniforms.time = this.time;
    const sea = new THREE.Mesh(new THREE.PlaneGeometry(900, 900).rotateX(-Math.PI / 2), material);
    return sea;
  }
}

/** How high the ground is around the island, for the sea to know where it's shallow. */
function makeDepthMap() {
  const size = 256;
  const heights = new Uint16Array(size * size);
  for (let row = 0; row < size; row++) {
    for (let column = 0; column < size; column++) {
      const x = ((column + 0.5) / size - 0.5) * WORLD_SIZE;
      const z = ((row + 0.5) / size - 0.5) * WORLD_SIZE;
      heights[row * size + column] = THREE.DataUtils.toHalfFloat(terrainHeight(x, z));
    }
  }
  const map = new THREE.DataTexture(heights, size, size, THREE.RedFormat, THREE.HalfFloatType);
  map.magFilter = map.minFilter = THREE.LinearFilter;
  map.needsUpdate = true;
  return map;
}

const grass = new THREE.Color(COLORS.grass);
const meadow = new THREE.Color(COLORS.meadow);

function patches(x: number, z: number) {
  return (Math.sin(x * 0.21 + Math.sin(z * 0.17) * 1.7) + Math.sin(z * 0.26 + Math.sin(x * 0.13) * 2.1)) / 4 + 0.5;
}

function grassColor(x: number, z: number) {
  return new THREE.Color().lerpColors(grass, meadow, patches(x, z));
}

/**
 * Shadows keep a distance from what they fall on, so that shapes don't scratch themselves with their own.
 * The ground casts none, and without that distance they start right under whatever stands on it.
 */
function closeShadows() {
  const distance = 'shadowWorldNormal * directionalLightShadows[ i ].shadowNormalBias';
  const chunk = THREE.ShaderChunk.shadowmap_vertex;
  if (!chunk.includes(distance)) throw new Error('This version of Three.js moves shadows in another way');
  return chunk.replace(distance, 'vec3( 0.0 )');
}

/** The ground's kinds are told apart on the graphics card, so their edges stay sharp from up close. */
function makeGround() {
  // Small enough squares for it to stay within a centimetre of the height players walk at
  const segments = 300;
  const geometry = new THREE.PlaneGeometry(WORLD_SIZE, WORLD_SIZE, segments, segments).rotateX(-Math.PI / 2);
  const position = geometry.getAttribute('position');
  const trodden = new Float32Array(position.count);
  const greens = new Float32Array(position.count * 3);
  for (let i = 0; i < position.count; i++) {
    const [x, z] = [position.getX(i), position.getZ(i)];
    position.setY(i, terrainHeight(x, z));
    trodden[i] = Math.min(pathDistance(x, z), Math.hypot(x, z) - CLEARING);
    grassColor(x, z).toArray(greens, i * 3);
  }
  geometry.setAttribute('trodden', new THREE.BufferAttribute(trodden, 1));
  geometry.setAttribute('color', new THREE.BufferAttribute(greens, 3));
  geometry.computeVertexNormals();

  const material = new THREE.MeshLambertMaterial({ vertexColors: true });
  material.onBeforeCompile = (shader) => {
    for (const name of ['sand', 'wetSand', 'dirt'] as const)
      shader.uniforms[name] = { value: new THREE.Color(COLORS[name]) };
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        '#include <common>\nattribute float trodden;\nvarying float edge;\nvarying vec3 spot;',
      )
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nedge = trodden;\nspot = position;')
      .replace('#include <shadowmap_vertex>', closeShadows());
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        uniform vec3 sand;
        uniform vec3 wetSand;
        uniform vec3 dirt;
        varying float edge;
        varying vec3 spot;
        // 1 where value is above the edge, softened by a pixel
        float above(float edge, float value) {
          float soft = fwidth(value);
          return smoothstep(edge - soft, edge + soft, value);
        }`,
      )
      .replace(
        '#include <color_fragment>',
        `vec2 p = spot.xz;
        float ragged = sin(p.x * 2.3 + p.y * 1.1) * 0.1 + sin(p.y * 3.1 - p.x * 1.7) * 0.1
          + sin(p.x * 9.0 + sin(p.y * 7.0) * 1.5) * 0.035 + sin(p.y * 11.0 + sin(p.x * 8.0) * 1.5) * 0.035;
        vec3 ground = mix(dirt, vColor.rgb, above(0.0, edge + ragged * 1.6));
        ground = mix(sand, ground, above(0.92, spot.y + ragged * 0.6));
        ground = mix(wetSand, ground, above(0.12, spot.y + ragged * 0.15));
        diffuseColor.rgb *= ground;`,
      );
  };
  const ground = new THREE.Mesh(geometry, material);
  ground.receiveShadow = true;
  return ground;
}

interface Spot {
  x: number;
  y: number;
  z: number;
}

function randomSpot(random: () => number): Spot {
  const x = between(random, -48, 48);
  const z = between(random, -48, 48);
  return { x, y: terrainHeight(x, z), z };
}

const helper = new THREE.Object3D();

function place(matrix: THREE.Matrix4, spot: Spot, rotation: number, scale: number) {
  helper.position.set(spot.x, spot.y, spot.z);
  helper.rotation.set(0, rotation, 0);
  helper.scale.setScalar(scale);
  helper.updateMatrix();
  matrix.copy(helper.matrix);
}

/** Many copies of one shape. `put` sets one copy's place and color, or returns false to try another spot. */
function scatter(
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  count: number,
  put: (matrix: THREE.Matrix4, color: THREE.Color) => boolean,
) {
  const mesh = new THREE.InstancedMesh(geometry, material, count);
  const matrix = new THREE.Matrix4();
  const color = new THREE.Color();
  let placed = 0;
  for (let attempt = 0; attempt < count * 6 && placed < count; attempt++) {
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

/** The props of one kind, as copies of one shape, each a little tinted. */
function standing(kind: PropKind, geometry: THREE.BufferGeometry, material: THREE.Material, tint: string) {
  const props = PROPS.filter((prop) => prop.kind === kind);
  const mesh = new THREE.InstancedMesh(geometry, material, props.length);
  const matrix = new THREE.Matrix4();
  props.forEach((prop, i) => {
    place(matrix, prop, prop.rotation, prop.scale);
    mesh.setMatrixAt(i, matrix);
    mesh.setColorAt(i, new THREE.Color('#fff').lerp(new THREE.Color(tint), (i * 0.37) % 1));
  });
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  mesh.computeBoundingSphere();
  return mesh;
}

function rock(seed: number, detail = 1) {
  const random = createRandom(seed);
  const geometry = new THREE.IcosahedronGeometry(1, detail);
  const position = geometry.getAttribute('position');
  // Corners come several times, once per face, and have to move together
  const moved = new Map<string, number>();
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    const key = [x, y, z].map((value) => value.toFixed(3)).join();
    const push = moved.get(key) ?? between(random, 0.8, 1.12);
    moved.set(key, push);
    position.setXYZ(i, x * push, y * push, z * push);
  }
  geometry.computeVertexNormals();
  return geometry;
}

function makeRocks() {
  const geometry = rock(3).scale(0.95, 0.72, 0.85).translate(0, 0.25, 0);
  return standing('rock', geometry, toon({ color: COLORS.stone }), '#d8c9b4');
}

function makeFlowers() {
  const random = createRandom(31);
  const petals = [0, 1, 2, 3, 4].map((i) =>
    new THREE.SphereGeometry(0.05, 6, 4)
      .scale(1, 0.4, 0.7)
      .translate(0.055, 0.24, 0)
      .rotateY((i / 5) * Math.PI * 2),
  );
  const bloom = mergeGeometries(petals.map((petal) => painted(petal, '#fff')));
  const heart = painted(new THREE.SphereGeometry(0.035, 6, 5).translate(0, 0.255, 0), '#ffd766');
  const stem = painted(new THREE.CylinderGeometry(0.012, 0.012, 0.24, 5).translate(0, 0.12, 0), '#6aa84f');
  const geometry = mergeGeometries([bloom, heart, stem]);
  const colors = ['#ffffff', '#ffc4d0', '#ffd98a', '#c9c2ff'];
  return scatter(geometry, toon({ vertexColors: true }), 420, (matrix, color) => {
    const spot = randomSpot(random);
    // Only in the lighter patches of grass, so they grow together
    if (spot.y < 1.1 || patches(spot.x, spot.z) < 0.62) return false;
    if (Math.hypot(spot.x, spot.z) < 7.5 || isOnPath(spot.x, spot.z, 0.3)) return false;
    place(matrix, spot, random() * Math.PI * 2, between(random, 0.8, 1.35));
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    return true;
  });
}

function makeDock() {
  const group = new THREE.Group();
  const width = DOCK.maxX - DOCK.minX;
  const length = DOCK.maxZ - DOCK.minZ;
  const plankLength = 0.5;
  const random = createRandom(8);
  const planks = Array.from({ length: Math.round(length / plankLength) }, (_, i) =>
    painted(
      new THREE.BoxGeometry(width + between(random, 0, 0.16), 0.1, plankLength - 0.05)
        .rotateY(between(random, -0.012, 0.012))
        .translate(between(random, -0.04, 0.04), DOCK.top - 0.05, DOCK.minZ + (i + 0.5) * plankLength),
      new THREE.Color(COLORS.wood).multiplyScalar(between(random, 0.88, 1.1)),
    ),
  );
  const beams = [-0.9, 0.9].map((x) =>
    painted(
      new THREE.BoxGeometry(0.16, 0.18, length).translate(x, DOCK.top - 0.19, DOCK.minZ + length / 2),
      COLORS.darkWood,
    ),
  );
  const posts: THREE.BufferGeometry[] = [];
  for (let z = DOCK.minZ + 2; z <= DOCK.maxZ; z += 4.4) {
    for (const x of [DOCK.minX - 0.08, DOCK.maxX + 0.08]) {
      posts.push(painted(new THREE.CylinderGeometry(0.13, 0.15, 5, 9).translate(x, DOCK.top - 2.1, z), COLORS.bark));
    }
  }
  const mesh = outlined(mergeGeometries([...planks, ...beams, ...posts]), toon({ vertexColors: true }));
  group.add(mesh);
  return group;
}

function makeLog() {
  const group = new THREE.Group();
  const bark = outlined(
    new THREE.CylinderGeometry(0.27, 0.29, 1.9, 14).rotateZ(Math.PI / 2),
    toon({ color: COLORS.bark }),
  );
  for (const side of [-1, 1]) {
    const end = new THREE.Mesh(new THREE.CircleGeometry(0.23, 14), toon({ color: '#e3bd8c' }));
    end.position.x = side * 0.956;
    end.rotation.y = (side * Math.PI) / 2;
    bark.add(end);
  }
  bark.position.y = 0.24;
  group.add(bark);
  return group;
}

function makeCampfire() {
  const group = new THREE.Group();
  const stones = Array.from({ length: 10 }, (_, i) => {
    const angle = (i / 10) * Math.PI * 2;
    return rock(i + 20, 1)
      .scale(0.17, 0.14, 0.15)
      .translate(Math.cos(angle) * 0.68, 0.08, Math.sin(angle) * 0.68);
  });
  group.add(outlined(mergeGeometries(stones), toon({ color: COLORS.stone })));
  const wood = Array.from({ length: 5 }, (_, i) =>
    new THREE.CylinderGeometry(0.06, 0.075, 0.8, 8)
      .translate(0, 0.32, 0)
      .rotateX(0.75)
      .translate(0, 0, -0.32)
      .rotateY((i / 5) * Math.PI * 2),
  );
  group.add(outlined(mergeGeometries(wood), toon({ color: COLORS.bark })));
  return group;
}

/** A ridge tent, open at the front (+z). */
function makeTent() {
  const group = new THREE.Group();
  const [half, height, depth] = [1.35, 1.75, 1.45];
  const stripes = 5;
  const sides: THREE.BufferGeometry[] = [];
  for (const side of [-1, 1]) {
    for (let i = 0; i < stripes; i++) {
      const stripeDepth = (depth * 2) / stripes;
      const slope = Math.hypot(half, height);
      const cloth = new THREE.BoxGeometry(slope + 0.06, 0.05, stripeDepth)
        .rotateZ(side * -Math.atan2(height, half))
        .translate((side * half) / 2, height / 2, -depth + (i + 0.5) * stripeDepth);
      sides.push(painted(cloth, i % 2 ? COLORS.canvas : '#d9775a'));
    }
  }
  group.add(outlined(mergeGeometries(sides), toon({ vertexColors: true })));

  const triangle = new THREE.Shape([
    new THREE.Vector2(-half, 0),
    new THREE.Vector2(half, 0),
    new THREE.Vector2(0, height),
  ]);
  const back = new THREE.Mesh(
    new THREE.ShapeGeometry(triangle),
    toon({ color: COLORS.canvas, side: THREE.DoubleSide }),
  );
  back.position.z = -depth + 0.06;
  const bed = outlined(new THREE.BoxGeometry(1.1, 0.16, 2), toon({ color: '#5f93a8' }));
  bed.position.y = 0.08;
  const pillow = outlined(new THREE.SphereGeometry(1, 16, 12).scale(0.4, 0.12, 0.24), toon({ color: COLORS.canvas }));
  pillow.position.set(0, 0.24, -0.65);
  const pole = outlined(new THREE.CylinderGeometry(0.04, 0.04, height + 0.3, 8), toon({ color: COLORS.darkWood }));
  pole.position.set(0, (height + 0.3) / 2, depth - 0.12);
  group.add(back, bed, pillow, pole);
  return group;
}

function makeSign() {
  const group = new THREE.Group();
  const post = outlined(new THREE.CylinderGeometry(0.07, 0.08, 1.5, 8), toon({ color: COLORS.darkWood }));
  post.position.y = 0.6;
  const board = outlined(new THREE.BoxGeometry(1.15, 0.52, 0.09), toon({ color: COLORS.wood }));
  board.position.set(0, 1.12, -0.09);
  const text = new THREE.Mesh(
    new THREE.PlaneGeometry(1.05, 0.44),
    toon({
      transparent: true,
      map: drawn(420, 176, (context) => {
        context.fillStyle = '#4a2f20';
        context.font = '600 112px "Fredoka Variable", sans-serif';
        context.textBaseline = 'middle';
        context.fillText('Dock', 32, 94);
        // An arrow straight ahead
        context.beginPath();
        context.moveTo(346, 36);
        context.lineTo(390, 88);
        context.lineTo(360, 88);
        context.lineTo(360, 142);
        context.lineTo(332, 142);
        context.lineTo(332, 88);
        context.lineTo(302, 88);
        context.fill();
      }),
    }),
  );
  // Read from the camp, on the side facing it
  text.position.z = -0.047;
  text.rotation.y = Math.PI;
  board.add(text);
  group.add(post, board);
  return group;
}

const HAND_MADE: Partial<Record<Prop['kind'], () => THREE.Object3D>> = {
  log: makeLog,
  campfire: makeCampfire,
  tent: makeTent,
  sign: makeSign,
};

function makeEmbers() {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(new Float32Array(18 * 3), 3));
  const embers = new THREE.Points(geometry, new THREE.PointsMaterial({ color: '#ffb45a', size: 0.045 }));
  embers.position.set(CAMPFIRE.x, terrainHeight(CAMPFIRE.x, CAMPFIRE.z), CAMPFIRE.z);
  // They move every frame, past the bounds they started with
  embers.frustumCulled = false;
  return embers;
}

/** Where the camera may not go below. */
export const cameraFloor = (x: number, z: number) => Math.max(terrainHeight(x, z), -WADE_DEPTH) + 0.45;
