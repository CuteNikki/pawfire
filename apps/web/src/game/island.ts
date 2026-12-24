import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import {
  beachHeight,
  BED,
  between,
  CAMPFIRE,
  createRandom,
  DOCK,
  pathDistance,
  PROPS,
  ROCK,
  rockTriangles,
  TENT,
  terrainHeight,
  WORLD_HALF_SIZE,
  type Prop,
  type PropKind,
} from '@campfire/shared';

import type { Visitor } from './creatures';
import { Flames } from './fire';
import { Buoys, makeRack } from './floatie';
import { clump, grassColor, Plants } from './plants';
import { Rustle } from './rustle';
import { place, sameFromBehind, seeThrough, sway, type Air } from './scatter';
import { disposeTree, drawn, makeOutline, outlined, painted, toon } from './toon';

const COLORS = {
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
  private rustle = new Rustle();
  private air: Air = { time: { value: 0 }, pushes: this.rustle.pushes, sight: { value: 5 } };
  readonly plants = new Plants(this.air);
  private buoys = new Buoys();
  private flames = new Flames();
  private embers: THREE.Points;
  private fireLight = new THREE.PointLight('#ff9a4a', 14, 12, 1.8);

  constructor() {
    this.root.add(makeGround(), this.makeSea(), makeDock(), makeRocks());
    this.root.add(this.makePines(), this.makeOaks(), this.plants.root, this.buoys.mesh);

    for (const prop of PROPS) {
      const make = HAND_MADE[prop.kind];
      if (!make) continue;
      const object = make(this.air);
      object.position.set(prop.x, prop.y, prop.z);
      object.rotation.y = prop.rotation;
      this.root.add(object);
    }

    this.embers = makeEmbers();
    this.root.add(this.makeFire(), this.embers);
  }

  update(seconds: number, visitors: readonly Visitor[], camera: THREE.Vector3, eyes: THREE.Vector3) {
    this.air.time.value += seconds;
    this.air.sight.value = camera.distanceTo(eyes);
    this.rustle.update(seconds, visitors, eyes);
    const time = this.air.time.value;
    this.flames.update(time);
    this.buoys.update(time);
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
    return standing(
      'pine',
      mergeGeometries([...layers, trunk]),
      seeThrough(sway(material, this.air, 0.0018), this.air),
      '#d5e6c4',
    );
  }

  private makeOaks() {
    const random = createRandom(7);
    const greens: [string, string] = ['#418a50', '#93cc6b'];
    const crown = [
      [0, 3.5, 0, 1.25],
      [0.95, 2.95, 0.25, 0.9],
      [-0.9, 3.05, 0.35, 0.92],
      [0.1, 2.85, 0.95, 0.85],
      [-0.15, 2.95, -0.95, 0.95],
    ].map(([x = 0, y = 0, z = 0, size = 1]) => clump(random, [x, y, z], size, greens));
    const wood = [
      new THREE.CylinderGeometry(0.19, 0.34, 2.6, 9).translate(0, 1.1, 0),
      new THREE.CylinderGeometry(0.07, 0.12, 1.1, 6).rotateZ(-0.8).translate(0.45, 2.3, 0.1),
      new THREE.CylinderGeometry(0.07, 0.12, 1, 6).rotateZ(0.8).translate(-0.42, 2.35, 0.12),
    ].map((part) => {
      const plain = part.toNonIndexed();
      plain.deleteAttribute('uv');
      return painted(plain, '#8a6547');
    });
    const material = toon({ vertexColors: true, side: THREE.DoubleSide });
    return standing(
      'oak',
      mergeGeometries([...crown, ...wood]),
      sameFromBehind(seeThrough(sway(material, this.air, 0.0018), this.air)),
      '#e6f0b8',
    );
  }

  private makeFire() {
    const group = new THREE.Group();
    group.position.set(CAMPFIRE.x, terrainHeight(CAMPFIRE.x, CAMPFIRE.z), CAMPFIRE.z);
    this.flames.root.position.y = 0.14;
    this.fireLight.position.y = 1;
    group.add(this.flames.root, this.fireLight);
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
          vec2 below = -texture2D(ground, spot / ${WORLD_SIZE.toFixed(1)} + 0.5).rg;
          float depth = below.r;
          // Waves don't care about the shallows levelling off
          float beach = below.g;
          float ripple = noise(spot * 0.55 + time * 0.25) + noise(spot * 0.9 - time * 0.2);

          vec3 color = mix(shallow, deep, smoothstep(0.1, 3.4, depth + (ripple - 1.0) * 0.25));
          // Long, thin glints that drift along, too fine to draw far away and too big from up close
          float glint = noise(vec2(spot.x * 0.5 + time * 0.3, spot.y * 2.2 - time * 0.12));
          color = mix(color, foam, smoothstep(0.83, 0.87, glint) * 0.35 * smoothstep(2.0, 9.0, away) * (1.0 - smoothstep(25.0, 110.0, away)));

          // Waves that roll in and fade out on the beach
          float wave = fract(beach * 1.3 + time * 0.16);
          float line = smoothstep(0.86, 0.9, wave + (ripple - 1.0) * 0.12) * (1.0 - smoothstep(0.25, 1.1, beach));
          float edge = 1.0 - smoothstep(0.05, 0.09, beach + (ripple - 1.0) * 0.07);
          float white = max(line * 0.75, edge);
          color = mix(color, foam, white);

          gl_FragColor = vec4(color, max(white, smoothstep(-0.02, 1.4, depth) * 0.35 + 0.57 + smoothstep(1.4, 3.6, depth) * 0.08));
          #include <colorspace_fragment>
          #include <fog_fragment>
        }`,
    });
    material.uniforms.time = this.air.time;
    const sea = new THREE.Mesh(new THREE.PlaneGeometry(900, 900).rotateX(-Math.PI / 2), material);
    return sea;
  }
}

/** How high the ground is around the island, and how high if the beach went on, for the sea to know where it's shallow. */
function makeDepthMap() {
  const size = 256;
  const heights = new Uint16Array(size * size * 2);
  for (let row = 0; row < size; row++) {
    for (let column = 0; column < size; column++) {
      const x = ((column + 0.5) / size - 0.5) * WORLD_SIZE;
      const z = ((row + 0.5) / size - 0.5) * WORLD_SIZE;
      const i = (row * size + column) * 2;
      heights[i] = THREE.DataUtils.toHalfFloat(terrainHeight(x, z));
      heights[i + 1] = THREE.DataUtils.toHalfFloat(beachHeight(x, z));
    }
  }
  const map = new THREE.DataTexture(heights, size, size, THREE.RGFormat, THREE.HalfFloatType);
  map.magFilter = map.minFilter = THREE.LinearFilter;
  map.needsUpdate = true;
  return map;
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

function shapeOf(triangles: readonly number[]) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(triangles, 3));
  geometry.computeVertexNormals();
  return geometry;
}

function makeRocks() {
  return standing('rock', shapeOf(ROCK), toon({ color: COLORS.stone }), '#d8c9b4');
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
    return shapeOf(rockTriangles(i + 20))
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

/** A ridge tent, open at the front (+z), with a bed inside. The cloth clears for whoever is in it. */
function makeTent(air: Air) {
  const group = new THREE.Group();
  const { half, height, depth } = TENT;
  const stripes = 6;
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
  const closest = 0.12;
  const cloth = outlined(mergeGeometries(sides), seeThrough(toon({ vertexColors: true }), air, closest));
  for (const line of cloth.children) {
    if (line instanceof THREE.Mesh) line.material = seeThrough(makeOutline(), air, closest);
  }

  const triangle = new THREE.Shape([
    new THREE.Vector2(-half, 0),
    new THREE.Vector2(half, 0),
    new THREE.Vector2(0, height),
  ]);
  const back = new THREE.Mesh(
    new THREE.ShapeGeometry(triangle),
    seeThrough(toon({ color: COLORS.canvas, side: THREE.DoubleSide }), air, closest),
  );
  back.position.z = -depth + 0.06;

  const [width, length] = [BED.half * 2, BED.front - BED.back];
  const mattress = outlined(new THREE.BoxGeometry(width, BED.height, length), toon({ color: '#d8b48a' }));
  mattress.position.set(0, BED.height / 2, (BED.front + BED.back) / 2);
  // A blanket over the lower half, folded back at the top
  const blanket = outlined(new THREE.BoxGeometry(width + 0.05, BED.height, length * 0.52), toon({ color: '#5f93a8' }));
  blanket.position.set(0, BED.height / 2 + 0.012, BED.front - length * 0.26 + 0.02);
  const fold = outlined(new THREE.BoxGeometry(width + 0.06, 0.03, 0.2), toon({ color: '#8fbccb' }));
  fold.position.set(0, BED.height + 0.02, BED.front - length * 0.52 + 0.1);
  const pillow = outlined(new THREE.SphereGeometry(1, 16, 12).scale(0.42, 0.1, 0.22), toon({ color: COLORS.canvas }));
  pillow.position.set(0, BED.height + 0.05, BED.back + 0.26);

  // Two poles that cross at the top, so that the way in is free
  const slope = Math.hypot(half, height);
  for (const side of [-1, 1]) {
    const pole = outlined(new THREE.CylinderGeometry(0.04, 0.04, slope + 0.35, 8), toon({ color: COLORS.darkWood }));
    pole.rotation.z = side * Math.atan2(half, height);
    pole.position.set(
      (side * half) / 2 - (side * 0.17 * half) / slope,
      height / 2 + (0.17 * height) / slope,
      depth + 0.03,
    );
    group.add(pole);
  }
  group.add(cloth, back, mattress, blanket, fold, pillow);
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

const HAND_MADE: Partial<Record<Prop['kind'], (air: Air) => THREE.Object3D>> = {
  log: makeLog,
  campfire: makeCampfire,
  tent: makeTent,
  sign: makeSign,
  rack: makeRack,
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
export const cameraFloor = (x: number, z: number) => Math.max(terrainHeight(x, z) + 0.45, 0.1);
