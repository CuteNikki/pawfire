import * as THREE from 'three';

import { between, isUnderRoof, shelterKind, SHELTERS, surfaceAt, TENT } from '@campfire/shared';

import { Daylight } from './daylight';
import { land } from './here';
import { isInPuddle } from './puddles';
import { NOWHERE } from './settled';

/** Rain and snow only fall in a box around the player, which goes along with them, in metres. */
const BOX = new THREE.Vector3(24, 13, 24);
const DROPS = 5000;
/** The share of the flakes that falls on a calm day. All of them only come in a blizzard. */
const FLAKES = 9000;
const CALM_FLAKES = 0.47;
/** How fast they fall, and how fast the wind takes them along in a storm, in m/s. */
const RAIN = { falls: 13, wind: 5 };
const SNOW = { falls: 1.1, wind: 1.6 };
const BLIZZARD = { falls: 2.6, wind: 9 };
/** The wind turns snow into a blizzard between these, from 0 to 1. */
const BLOWS = { from: 0.3, to: 1 };
/** Which way the wind blows. */
const WIND = new THREE.Vector2(0.86, 0.5);

/** Splashes where drops land: how many at most, how far from the player, in metres, and how long one takes, in seconds. */
const SPLASHES = { count: 220, near: 9, takes: 0.38 };
/** How wide they get on land and on water, in metres. */
const WIDE = { land: [0.06, 0.13], water: [0.12, 0.28] } as const;

/** The most tents and other roofs an island has. */
const ROOFS = 14;
/** Which way roofs fall, as the shader below knows it. */
const FALLS = { sides: 0, front: 1, around: 2 };

/** Moves a drop or flake with the box, and keeps it out from under roofs and out of the sea. */
const FALL = `
  uniform vec3 center;
  uniform vec3 fallen;
  uniform float amount;
  uniform vec4 roofs[${ROOFS}];
  uniform vec4 sizes[${ROOFS}];
  uniform float falls[${ROOFS}];
  attribute vec4 seat;
  const vec3 box = vec3(${BOX.x.toFixed(1)}, ${BOX.y.toFixed(1)}, ${BOX.z.toFixed(1)});
  vec3 fall(vec3 extra) {
    vec3 at = seat.xyz * box + fallen + extra;
    return center + mod(at - center, box) - box * 0.5;
  }
  bool isDry(vec3 at) {
    if (seat.w > amount || at.y < 0.0) return true;
    for (int i = 0; i < ${ROOFS}; i++) {
      vec2 away = at.xz - roofs[i].xz;
      float s = sin(roofs[i].w);
      float c = cos(roofs[i].w);
      vec2 spot = abs(vec2(away.x * c - away.y * s, away.x * s + away.y * c));
      vec2 part = spot / sizes[i].xy;
      float edge = max(part.x, part.y);
      if (falls[i] > 1.5) edge = length(part);
      if (edge > 1.0) continue;
      float down = falls[i] > 1.5 ? edge : falls[i] > 0.5 ? part.y : part.x;
      if (at.y - roofs[i].y < mix(sizes[i].z, sizes[i].w, down)) return true;
    }
    return false;
  }`;

/** Thin at the edges of the box, so nobody sees where it ends. */
const EDGE = `1.0 - smoothstep(0.32, 0.5, length((at - center).xz) / box.x)`;

const roofs = { value: Array.from({ length: ROOFS }, () => new THREE.Vector4()) };
/** Half as wide and as deep as they are, and how high in the middle and at their edges. */
const sizes = { value: Array.from({ length: ROOFS }, () => new THREE.Vector4()) };
const falls = { value: Array.from({ length: ROOFS }, () => 0) };
/** Keeps the rain out from under the roofs of the island that's there now. */
export function findRoofs() {
  const there = land.props.filter(({ kind }) => kind === 'tent' || kind === 'shelter');
  roofs.value.forEach((roof, i) => {
    const { x, y, z, rotation } = there[i] ?? { x: NOWHERE, y: NOWHERE, z: NOWHERE, rotation: 0 };
    roof.set(x, y, z, rotation);
    const shelter = there[i]?.kind === 'shelter' && SHELTERS[shelterKind(there[i].shape)].roof;
    if (shelter) sizes.value[i]?.set(shelter.half, shelter.depth, shelter.ridge, shelter.eaves);
    else sizes.value[i]?.set(TENT.half, TENT.depth, TENT.height, 0);
    falls.value[i] = FALLS[shelter ? shelter.falls : 'sides'];
  });
}
findRoofs();

/** Copies of a flat square, each with its own place in the box. */
function makeField(count: number, uniforms: Record<string, THREE.IUniform>, vertex: string, fragment: string) {
  const square = new THREE.PlaneGeometry(1, 1);
  const geometry = new THREE.InstancedBufferGeometry();
  geometry.index = square.index;
  geometry.setAttribute('position', square.getAttribute('position'));
  const seats = Float32Array.from({ length: count * 4 }, (_, i) =>
    i % 4 === 3 ? Math.floor(i / 4) / count : Math.random(),
  );
  geometry.setAttribute('seat', new THREE.InstancedBufferAttribute(seats, 4));
  geometry.instanceCount = count;
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    uniforms: {
      center: { value: new THREE.Vector3() },
      fallen: { value: new THREE.Vector3() },
      amount: { value: 0 },
      daylight: Daylight.tint,
      roofs,
      sizes,
      falls,
      ...uniforms,
    },
    vertexShader: `${FALL}\nvarying vec2 corner;\nvarying float shows;\n${vertex}`,
    fragmentShader: `uniform vec3 daylight;\nvarying vec2 corner;\nvarying float shows;\n${fragment}`,
  });
  const mesh = new THREE.Mesh(geometry, material);
  mesh.frustumCulled = false;
  mesh.visible = false;
  return mesh;
}

/** Rain, snow, and the splashes on the ground. */
export class Precipitation {
  readonly root = new THREE.Group();
  /** The share of it that there is on slower computers, from 0 to 1. */
  share = 1;
  private time = { value: 0 };
  private velocity = { value: new THREE.Vector3() };
  /** The same for snow. */
  private blown = { value: new THREE.Vector3() };
  private rain = makeField(
    DROPS,
    { velocity: this.velocity },
    `uniform vec3 velocity;
    void main() {
      vec3 at = fall(vec3(0.0));
      vec3 along = normalize(velocity);
      vec3 look = at - cameraPosition;
      float far = length(look);
      vec3 across = normalize(cross(along, look));
      // Never thinner than a pixel, only fainter
      float wide = max(0.009, far * 0.0011);
      corner = position.xy + 0.5;
      shows = isDry(at) ? 0.0 : (${EDGE}) * min(1.0, 0.009 / wide + 0.25) * smoothstep(0.6, 1.8, far);
      vec3 spot = at + along * position.y * (0.5 + seat.x * 0.35) + across * position.x * wide;
      gl_Position = shows > 0.0 ? projectionMatrix * viewMatrix * vec4(spot, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
    }`,
    `void main() {
      float ends = smoothstep(0.0, 0.5, corner.y) * smoothstep(1.0, 0.8, corner.y);
      gl_FragColor = vec4(mix(vec3(0.8, 0.88, 0.95) * daylight, vec3(0.7), 0.12), shows * ends * 0.62);
      #include <colorspace_fragment>
    }`,
  );
  private snow = makeField(
    FLAKES,
    { time: this.time, velocity: this.blown },
    `uniform float time;
    uniform vec3 velocity;
    void main() {
      // Each one swings on its own way down
      float t = time * (0.5 + seat.x * 0.7) + seat.z * 40.0;
      vec3 at = fall(vec3(sin(t) * 0.45, 0.0, cos(t * 0.8 + seat.y * 9.0) * 0.45));
      vec4 seen = viewMatrix * vec4(at, 1.0);
      float size = 0.035 + seat.y * seat.y * 0.05;
      size = max(size, -seen.z * 0.0024);
      corner = position.xy * 2.0;
      shows = isDry(at) ? 0.0 : (${EDGE}) * smoothstep(0.4, 1.4, -seen.z);
      // Pulled long the faster it goes by
      vec2 way = (viewMatrix * vec4(velocity, 0.0)).xy;
      float speed = length(way);
      vec2 ahead = speed > 0.0 ? way / speed : vec2(0.0, 1.0);
      float longer = 1.0 + max(0.0, speed - 2.0) * 0.4;
      seen.xy += (ahead * position.y * longer + vec2(-ahead.y, ahead.x) * position.x) * size;
      gl_Position = shows > 0.0 ? projectionMatrix * seen : vec4(2.0, 2.0, 2.0, 1.0);
    }`,
    `void main() {
      float round = 1.0 - smoothstep(0.45, 1.0, length(corner));
      gl_FragColor = vec4(mix(daylight, vec3(1.0), 0.14), round * shows * 0.95);
      #include <colorspace_fragment>
    }`,
  );
  private splashes: { x: number; y: number; z: number; wide: number; age: number }[] = [];
  private rings: THREE.InstancedMesh<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private ages = new THREE.InstancedBufferAttribute(new Float32Array(SPLASHES.count), 1);
  private toLand = 0;
  private helper = new THREE.Object3D();

  constructor() {
    const ring = new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2);
    ring.setAttribute('age', this.ages.setUsage(THREE.DynamicDrawUsage));
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      uniforms: { daylight: Daylight.tint },
      vertexShader: `
        attribute float age;
        varying vec2 corner;
        varying float part;
        void main() {
          corner = position.xz;
          part = age;
          gl_Position = projectionMatrix * viewMatrix * instanceMatrix * vec4(position, 1.0);
        }`,
      fragmentShader: `
        uniform vec3 daylight;
        varying vec2 corner;
        varying float part;
        void main() {
          float away = length(corner);
          float edge = 0.25 + part * 0.7;
          float ring = smoothstep(edge - 0.22, edge - 0.08, away) * (1.0 - smoothstep(edge - 0.02, edge + 0.05, away));
          gl_FragColor = vec4(mix(daylight, vec3(1.0), 0.15), ring * (1.0 - part) * 0.9);
          #include <colorspace_fragment>
        }`,
    });
    this.rings = new THREE.InstancedMesh(ring, material, SPLASHES.count);
    this.rings.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.rings.frustumCulled = false;
    this.rings.count = 0;
    this.root.add(this.rain, this.snow, this.rings);
  }

  /** `rain`, `snow` and `wind` go from 0 to 1. `eyes` is where the player looks at. */
  update(seconds: number, { rain, snow, wind }: { rain: number; snow: number; wind: number }, eyes: THREE.Vector3) {
    this.time.value += seconds;
    const speed = (way: { falls: number; wind: number }) =>
      new THREE.Vector3(WIND.x * way.wind * wind, -way.falls, WIND.y * way.wind * wind);
    this.velocity.value.copy(speed(RAIN));
    const blows = THREE.MathUtils.smoothstep(wind, BLOWS.from, BLOWS.to);
    const { lerp } = THREE.MathUtils;
    const flakes = { falls: lerp(SNOW.falls, BLIZZARD.falls, blows), wind: lerp(SNOW.wind, BLIZZARD.wind, blows) };
    this.blown.value.copy(speed(flakes));
    for (const [field, amount, way] of [
      [this.rain, rain, speed(RAIN)],
      [this.snow, snow * lerp(CALM_FLAKES, 1, blows), this.blown.value],
    ] as const) {
      const { uniforms } = field.material;
      field.visible = amount > 0.02;
      uniforms.amount!.value = amount * this.share;
      (uniforms.center!.value as THREE.Vector3).copy(eyes).setY(eyes.y + BOX.y * 0.25);
      const fallen = uniforms.fallen!.value as THREE.Vector3;
      fallen.addScaledVector(way, seconds);
      // The box repeats, so this goes on without a jump
      fallen.set(fallen.x % BOX.x, fallen.y % BOX.y, fallen.z % BOX.z);
    }
    this.splash(seconds, rain * this.share, eyes);
  }

  private splash(seconds: number, amount: number, eyes: THREE.Vector3) {
    const { helper, rings, ages } = this;
    this.splashes = this.splashes.filter((splash) => (splash.age += seconds / SPLASHES.takes) < 1);
    this.toLand += amount * (SPLASHES.count / SPLASHES.takes) * 0.9 * seconds;
    for (; this.toLand >= 1; this.toLand--) {
      if (this.splashes.length >= SPLASHES.count) continue;
      const [turn, away] = [Math.random() * Math.PI * 2, Math.sqrt(Math.random()) * SPLASHES.near];
      const [x, z] = [eyes.x + Math.cos(turn) * away, eyes.z + Math.sin(turn) * away];
      if (isUnderRoof(land, x, z)) continue;
      const height = surfaceAt(land, x, z, eyes.y + BOX.y, 0).height;
      const [least, most] = height < 0 || isInPuddle(x, z) ? WIDE.water : WIDE.land;
      this.splashes.push({ x, y: Math.max(0, height) + 0.02, z, wide: between(Math.random, least, most), age: 0 });
    }
    this.splashes.forEach(({ x, y, z, wide, age }, i) => {
      helper.position.set(x, y, z);
      helper.scale.setScalar(wide);
      helper.updateMatrix();
      rings.setMatrixAt(i, helper.matrix);
      ages.setX(i, age);
    });
    rings.count = this.splashes.length;
    rings.visible = rings.count > 0;
    rings.instanceMatrix.needsUpdate = ages.needsUpdate = true;
  }

  dispose() {
    for (const mesh of [this.rain, this.snow, this.rings]) {
      mesh.geometry.dispose();
      mesh.material.dispose();
    }
    this.rings.dispose();
  }
}
