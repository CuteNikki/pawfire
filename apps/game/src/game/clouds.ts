import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom } from '@campfire/shared';

import { AURORA_MIRROR } from './aurora';
import { Daylight } from './daylight';
import { sharedTime } from './shared-time';

/** Clouds all around: how many, how far away and how high up they float, in metres, and how large they are. */
const BANKS = [
  { count: 9, away: 270, low: 52, high: 92, size: { min: 0.8, max: 1.3 } },
  { count: 7, away: 330, low: 105, high: 165, size: { min: 0.4, max: 0.75 } },
] as const;
/** How many different ones there are. */
const SHAPES = 6;
/** How long, high and deep a puff is for its size. */
const PUFF = { x: 1.08, y: 0.98, z: 0.9 };
/** How quickly they drift around the island, in radians per second. */
const DRIFT = 0.004;

/** Clouds that take their light from the sun, the moon and the sky, and drift by slowly. */
export class Clouds {
  readonly root = new THREE.Group();
  private time = { value: 0 };
  private hidden = { value: 0 };

  constructor({ light, source }: Daylight) {
    const random = createRandom(12);
    const material = makeMaterial(light, source, this.time, this.hidden);
    const shapes = Array.from({ length: SHAPES }, () => makeCloud(random));
    for (const { count, away, low, high, size } of BANKS) {
      const start = random() * Math.PI * 2;
      for (let i = 0; i < count; i++) {
        const cloud = new THREE.Mesh(shapes[this.root.children.length % SHAPES], material);
        const angle = start + ((i + between(random, -0.3, 0.3)) / count) * Math.PI * 2;
        cloud.position.set(Math.cos(angle) * away, between(random, low, high), Math.sin(angle) * away);
        // Its long side towards the island
        cloud.rotation.y = -angle + Math.PI / 2 + between(random, -0.25, 0.25);
        cloud.scale.setScalar(between(random, size.min, size.max));
        this.root.add(cloud);
      }
    }
  }

  /** Whether there are any. */
  shown = true;

  /** How far they fade into the haze, from 0 to 1. */
  set haze(haze: number) {
    this.hidden.value = haze;
    this.root.visible = this.shown && haze < 0.98;
  }

  update() {
    this.time.value = sharedTime.slow;
    this.root.rotation.y = (sharedTime.exact * DRIFT) % (Math.PI * 2);
  }
}

/** Puffs piled up in rows, each shorter than the one below, with smaller ones bulging out all over them. */
function makeCloud(random: () => number) {
  const puffs: { x: number; y: number; z: number; size: number; detail: number }[] = [];
  const add = (x: number, y: number, z: number, size: number, detail: number) => {
    puffs.push({ x, y, z, size, detail });
  };
  const rows = random() < 0.4 ? 2 : 3;
  let [middle, wide, y] = [0, between(random, 22, 34), 2.5];
  for (let row = 0; row < rows; row++) {
    const count = Math.max(2, Math.round(wide / 4));
    for (let i = 0; i < count; i++) {
      const part = (i / (count - 1)) * 2 - 1;
      // Smaller towards the ends
      const size = (12 - row * 1.5) * (1 - 0.55 * part * part) * between(random, 0.85, 1.15);
      const [x, z] = [middle + part * wide, between(random, -3, 3)];
      add(x, y, z, size, 4);
      for (let bulge = 0; bulge < 5; bulge++) {
        const [turn, front] = [between(random, 0.05, 0.95) * Math.PI, between(random, -0.3, 0.8)];
        const out = size * 0.82 * Math.sqrt(1 - front * front);
        const small = size * between(random, 0.3, 0.5);
        add(x + Math.cos(turn) * out, y + Math.sin(turn) * out, z + front * size * 0.75, small, 3);
      }
    }
    // The next one stands somewhere on this one
    middle += between(random, -0.25, 0.25) * wide;
    wide *= between(random, 0.45, 0.62);
    y += between(random, 6.5, 8.5);
  }
  const cloud = mergeGeometries(
    puffs.map((puff) => {
      const { x, y, z, size, detail } = puff;
      const others = puffs.filter(
        (other) => other !== puff && Math.hypot(other.x - x, other.y - y, other.z - z) < other.size + size,
      );
      const ball = new THREE.IcosahedronGeometry(size, detail).scale(PUFF.x, PUFF.y, PUFF.z).translate(x, y, z);
      return withoutHidden(ball, others);
    }),
  );
  // Nearly flat below, as they all start at the same height in the air
  const places = cloud.getAttribute('position');
  for (let i = 0; i < places.count; i++) {
    const height = places.getY(i);
    if (height < 0) places.setY(i, height * 0.22);
  }
  return cloud;
}

/** Leaves out the triangles inside other puffs, which is most of them. */
function withoutHidden(
  ball: THREE.BufferGeometry,
  others: readonly { x: number; y: number; z: number; size: number }[],
) {
  const [places, normals] = [ball.getAttribute('position').array, ball.getAttribute('normal').array];
  const kept: { places: number[]; normals: number[] } = { places: [], normals: [] };
  const middle = (at: number) => ((places[at] ?? 0) + (places[at + 3] ?? 0) + (places[at + 6] ?? 0)) / 3;
  for (let at = 0; at < places.length; at += 9) {
    const [x, y, z] = [middle(at), middle(at + 1), middle(at + 2)];
    // Well inside, as they billow
    const isHidden = others.some(
      (other) =>
        Math.hypot((x - other.x) / PUFF.x, (y - other.y) / PUFF.y, (z - other.z) / PUFF.z) < other.size * 0.8 - 0.5,
    );
    if (isHidden) continue;
    for (let i = at; i < at + 9; i++) {
      kept.places.push(places[i] ?? 0);
      kept.normals.push(normals[i] ?? 0);
    }
  }
  const left = new THREE.BufferGeometry();
  left.setAttribute('position', new THREE.Float32BufferAttribute(kept.places, 3));
  left.setAttribute('normal', new THREE.Float32BufferAttribute(kept.normals, 3));
  return left;
}

function makeMaterial(
  light: Daylight['light'],
  source: THREE.Vector3,
  time: { value: number },
  haze: { value: number },
) {
  return new THREE.ShaderMaterial({
    transparent: true,
    uniforms: {
      time,
      haze,
      top: { value: light.top },
      middle: { value: light.middle },
      horizon: { value: light.horizon },
      glow: { value: light.sun },
      daylight: Daylight.tint,
      source: { value: source },
      auroraStrength: AURORA_MIRROR.uniforms.auroraStrength,
    },
    vertexShader: `
      uniform float time;
      varying vec3 facing;
      varying vec3 away;
      varying float up;
      void main() {
        // They billow, very slowly
        float swell = sin(time * 0.22 + position.x * 0.21 + position.z * 0.3) + sin(time * 0.16 - position.x * 0.13 + position.y * 0.4);
        vec3 at = position + normal * swell * 0.35;
        // Rounder as a whole than each of the puffs, for the light to run across all of it
        facing = mat3(modelMatrix) * normalize(normal + normalize(position * vec3(0.35, 1.0, 1.0) + vec3(0.0, 2.0, 0.0)) * 0.6);
        up = position.y;
        vec4 world = modelMatrix * vec4(at, 1.0);
        away = world.xyz - cameraPosition;
        gl_Position = projectionMatrix * viewMatrix * world;
      }`,
    fragmentShader: `
      uniform vec3 top;
      uniform vec3 middle;
      uniform vec3 horizon;
      uniform vec3 glow;
      uniform vec3 daylight;
      uniform vec3 source;
      uniform float auroraStrength;
      uniform float haze;
      varying vec3 facing;
      varying vec3 away;
      varying float up;
      void main() {
        vec3 normal = normalize(facing);
        vec3 look = normalize(away);
        vec3 behind = mix(horizon, middle, smoothstep(0.0, 0.22, look.y));
        behind = mix(behind, top, smoothstep(0.15, 0.75, look.y));

        // From above and from where the sun or the moon is, in two soft steps
        float lit = dot(normal, source) * 0.6 + normal.y * 0.4;
        float bright = smoothstep(-0.12, 0.12, lit) * 0.6 + smoothstep(0.38, 0.62, lit) * 0.4;
        vec3 light = mix(vec3(1.0, 0.985, 0.95), glow, 0.3) * mix(daylight, vec3(1.0), 0.1 + daylight.g * 0.35);
        vec3 shade = mix(mix(middle, top, 0.45), light, 0.36);
        vec3 color = mix(shade, light, bright);
        // Thin edges glow in front of the sun
        float edge = pow(1.0 - abs(dot(normal, look)), 2.0);
        color += glow * daylight * edge * pow(max(dot(look, source), 0.0), 4.0) * 0.9;
        color += vec3(0.05, 0.42, 0.22) * auroraStrength * smoothstep(-0.2, 0.9, normal.y) * 0.45;

        // Their undersides melt into the sky
        color = mix(behind, color, 0.35 + 0.65 * smoothstep(-2.5, 9.0, up));
        gl_FragColor = vec4(color, 1.0 - haze);
        #include <colorspace_fragment>
      }`,
  });
}
