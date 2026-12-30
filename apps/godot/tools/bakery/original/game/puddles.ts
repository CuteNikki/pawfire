import * as THREE from 'three';

import { between, createRandom, isUnderRoof } from '@campfire/shared';

import { Daylight } from './daylight';
import { land } from './here';
import { SETTLED } from './settled';
import { STICK_COLOR } from './wood';

/** How many an island has at most, how far apart they are, and how far from a fire and a hot spring, in metres. */
const PUDDLES = { most: 34, apart: 5.5, fire: 2.8, spring: 4, tries: 6000 };
/** Half as wide as one is, and how much longer than that, in metres. */
const SIZES = { least: 0.42, most: 1, longer: [1, 1.7] } as const;
/** Water only stays where the ground is this level around it, and this far from the grass, in metres. */
const LEVEL = 0.07;
const INSIDE = 0.35;
/** Low ground belongs to the beach, where water seeps away. */
const DRY_FROM = 0.5;
/** Some of them are there later than others. Each takes this share of the time to fill up. */
const FILLS = 0.5;
/** How far its shape reaches at most, next to its usual size, for its bays and the wet ground around it. */
const REACH = 1.45;
/** Of how many parts it's made, around and outwards, to lie on uneven ground, and how far above that, in metres. */
const PARTS = { around: 24, out: 6 };
const LYING = 0.014;
/** This close to the edge the water is too thin to splash, in metres. */
const SHORE = 0.03;
/** How many sticks in puddles can be seen at once, how thick they look down there, and how deep they lie at most, in metres. */
const SUNK = { most: 8, thick: 0.017, deep: 0.014 };
/** Nobody sees them from further away, in metres. */
const FADES = [38, 52] as const;

interface Puddle {
  x: number;
  z: number;
  size: number;
  longer: number;
  turn: number;
  /** For its bays, and for how early it fills up, each any number from 0 to 1. */
  bays: number;
  more: number;
  late: number;
}

/** Something long and thin on the ground of a puddle, from one end to the other. It's gone once it `shows` 0. */
export interface Sunk {
  from: THREE.Vector3;
  to: THREE.Vector3;
  shows: number;
}
/** Everything that lies in puddles. The water draws it, as nothing below it would be seen otherwise. */
export const sunk = new Set<Sunk>();

/** Those of the island that's there now. */
let puddles: readonly Puddle[] = [];

const { sin, cos, atan2, hypot, PI } = Math;
/** How far out the edge is in a direction, next to its usual size: the same as `rim` in the shader below. */
const rim = (angle: number, bays: number, more: number) =>
  1 +
  0.17 * sin(angle * 2 + bays * PI * 2) +
  0.1 * sin(angle * 3 + more * PI * 2) +
  0.05 * sin(angle * 5 + bays * PI * 6);
/** How large one is by now, next to how large it gets. */
const grown = (late: number, level: number) =>
  Math.sqrt(THREE.MathUtils.smoothstep(level, late * (1 - FILLS), late * (1 - FILLS) + FILLS));

/** How much water there is on the ground, from 0 to 1. What's under the snow doesn't count. */
const howFull = () => SETTLED.puddles.value * (1 - SETTLED.snowCover.value);

/** Where a spot is in a puddle: from 0 in its middle to 1 where it reaches when it's full. */
function within({ x, z, size, longer, turn, bays, more }: Puddle, atX: number, atZ: number) {
  const [dx, dz] = [atX - x, atZ - z];
  const [along, across] = [
    (dx * cos(turn) + dz * sin(turn)) / (size * longer),
    (dz * cos(turn) - dx * sin(turn)) / size,
  ];
  return hypot(along, across) / rim(atan2(across, along), bays, more);
}

/** How far a spot is from the edge of the puddle it's in, in metres, or below 0 next to one or without any around. */
export function depthInPuddle(x: number, z: number) {
  const level = howFull();
  let most = -1;
  if (level <= 0) return most;
  for (const puddle of puddles) {
    if (Math.abs(puddle.x - x) > REACH * 2 || Math.abs(puddle.z - z) > REACH * 2) continue;
    most = Math.max(most, (grown(puddle.late, level) - within(puddle, x, z)) * puddle.size);
  }
  return most;
}

/** Whether there's a puddle at a spot, and not only its edge. */
export const isInPuddle = (x: number, z: number) => depthInPuddle(x, z) > SHORE;

/** Level spots on the ways and around the fires, the same ones for everyone. */
function findPuddles() {
  const random = createRandom(land.seed + 77);
  const found: Puddle[] = [];
  for (let i = 0; i < PUDDLES.tries && found.length < PUDDLES.most; i++) {
    const { x, z } = land.anywhere(random);
    const size = between(random, SIZES.least, SIZES.most);
    const longer = between(random, ...SIZES.longer);
    const puddle = { x, z, size, longer, turn: random() * PI, bays: random(), more: random(), late: random() };
    const height = land.terrainHeight(x, z);
    if (height < DRY_FROM || land.onStrand(x, z) > 0 || isUnderRoof(land, x, z)) continue;
    const reach = size * longer;
    if (land.bareDistance(x, z) > -INSIDE - size * 0.6) continue;
    if (land.fires.some((fire) => hypot(fire.x - x, fire.z - z) < PUDDLES.fire + reach)) continue;
    if (land.springs.some((spring) => hypot(spring.x - x, spring.z - z) < PUDDLES.spring + reach)) continue;
    if (found.some((other) => hypot(other.x - x, other.z - z) < PUDDLES.apart)) continue;
    const around = Array.from({ length: 12 }, (_, i) => {
      const angle = (i / 12) * PI * 2;
      const far = rim(angle, puddle.bays, puddle.more);
      const [along, across] = [cos(angle) * far * reach, sin(angle) * far * size];
      return {
        x: x + along * cos(puddle.turn) - across * sin(puddle.turn),
        z: z + along * sin(puddle.turn) + across * cos(puddle.turn),
      };
    });
    const isFree = (spot: { x: number; z: number }) =>
      Math.abs(land.terrainHeight(spot.x, spot.z) - height) < LEVEL &&
      land.bareDistance(spot.x, spot.z) < 0 &&
      !land.deckAt(spot.x, spot.z) &&
      !land.isBlocked(spot.x, spot.z) &&
      !isUnderRoof(land, spot.x, spot.z);
    if (isFree({ x, z }) && around.every(isFree)) found.push(puddle);
  }
  return found;
}

/** All of them in one piece, as they all are filled by the same rain. */
function shapeOf(all: readonly Puddle[]) {
  const places: number[] = [];
  const spots: number[] = [];
  const kinds: number[] = [];
  const corners: number[] = [];
  for (const { x, z, size, longer, turn, bays, more, late } of all) {
    const first = places.length / 3;
    for (let out = 0; out <= PARTS.out; out++) {
      for (let i = 0; i <= PARTS.around; i++) {
        const angle = (i / PARTS.around) * PI * 2;
        const far = (out / PARTS.out) * REACH;
        const [along, across] = [cos(angle) * far, sin(angle) * far];
        const [dx, dz] = [along * size * longer, across * size];
        const [atX, atZ] = [x + dx * cos(turn) - dz * sin(turn), z + dx * sin(turn) + dz * cos(turn)];
        places.push(atX, land.terrainHeight(atX, atZ) + LYING, atZ);
        spots.push(along, across);
        kinds.push(bays, more, late);
        if (out === PARTS.out || i === PARTS.around) continue;
        const corner = first + out * (PARTS.around + 1) + i;
        const next = corner + PARTS.around + 1;
        corners.push(corner, corner + 1, next, corner + 1, next + 1, next);
      }
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  geometry.setAttribute('spot', new THREE.Float32BufferAttribute(spots, 2));
  geometry.setAttribute('kind', new THREE.Float32BufferAttribute(kinds, 3));
  geometry.setIndex(corners);
  return geometry;
}

const VERTEX = `
  attribute vec2 spot;
  attribute vec3 kind;
  varying vec2 at;
  varying vec3 bays;
  varying vec3 place;
  #include <fog_pars_vertex>
  void main() {
    at = spot;
    bays = kind;
    place = position;
    vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
    gl_Position = projectionMatrix * mvPosition;
    #include <fog_vertex>
  }`;

const FRAGMENT = `
  uniform float level;
  uniform float rain;
  uniform float time;
  uniform vec3 mud;
  uniform vec3 daylight;
  uniform vec3 mirror;
  uniform vec3 wood;
  uniform vec4 sticks[${SUNK.most}];
  uniform float shown[${SUNK.most}];
  varying vec2 at;
  varying vec3 bays;
  varying vec3 place;
  #include <common>
  #include <fog_pars_fragment>

  float rim(float angle) {
    return 1.0 + 0.17 * sin(angle * 2.0 + bays.x * PI2) + 0.1 * sin(angle * 3.0 + bays.y * PI2)
      + 0.05 * sin(angle * 5.0 + bays.x * PI2 * 3.0);
  }
  // Rings of drops, one after the other in every square
  float rings(vec2 p, float shift) {
    vec2 cell = floor(p);
    vec3 any = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(113.5, 271.9))) + shift) * 43758.5453);
    float turn = time * (0.9 + any.z * 0.6) + any.x * 7.0;
    float age = fract(turn);
    // Another place each time
    vec2 middle = 0.5 + (fract(any.xy * 57.0 + floor(turn) * vec2(0.37, 0.71)) - 0.5) * 0.45;
    float away = length(p - cell - middle);
    // That of the spot itself, as where a ring is jumps from one square to the next
    float soft = max(length(dFdx(p)), length(dFdy(p))) + 0.015;
    float ring = 1.0 - smoothstep(0.0, soft + 0.02, abs(away - age * 0.27));
    return ring * (1.0 - age) * step(any.y, rain);
  }
  // How much of a spot on the ground is covered by sticks, with edges this soft
  float covered(vec2 spot, float soft) {
    float most = 0.0;
    for (int i = 0; i < ${SUNK.most}; i++) {
      if (shown[i] <= 0.0) continue;
      vec2 along = sticks[i].zw - sticks[i].xy;
      vec2 from = spot - sticks[i].xy;
      float part = clamp(dot(from, along) / dot(along, along), 0.0, 1.0);
      float away = length(from - along * part);
      most = max(most, shown[i] * (1.0 - smoothstep(${SUNK.thick.toFixed(3)} - soft, ${SUNK.thick.toFixed(3)} + soft, away)));
    }
    return most;
  }
  void main() {
    float late = bays.z * ${(1 - FILLS).toFixed(2)};
    float full = sqrt(smoothstep(late, late + ${FILLS.toFixed(2)}, level));
    float far = length(at) / rim(atan(at.y, at.x));
    float inside = full - far;
    float soft = fwidth(far) + 0.004;
    float water = smoothstep(-soft, soft, inside);
    // The ground around it is darker, up to where it was a moment ago
    float damp = smoothstep(-0.2, -0.02, inside) * step(0.01, full) * 0.3;
    if (max(water, damp) < 0.01) discard;

    vec3 view = normalize(cameraPosition - place);
    // The flatter someone looks at it, the more of the sky is in it, and from above it's the wet ground
    float shine = mix(0.1, 0.9, pow(1.0 - clamp(view.y, 0.0, 1.0), 2.2));
    vec3 sky = mirror * vec3(0.62, 0.86, 1.08);
    // Deeper in two steps, as the sea is
    float deep = 0.5 * smoothstep(0.16 - soft, 0.16 + soft, inside) + 0.5 * smoothstep(0.42 - soft, 0.42 + soft, inside);
    vec3 ground = mud * daylight * mix(0.5, 0.24, deep);
    // Water bends what's in it, more the deeper it is, and everything wavers in the rain
    float down = min(${SUNK.deep.toFixed(3)}, max(0.0, inside) * 0.03);
    vec2 bent = -view.xz / max(view.y, 0.35);
    vec2 waves = sin(place.zx * vec2(31.0, 27.0) + time * vec2(5.1, 4.3)) * (0.001 + 0.0025 * rain) * smoothstep(0.0, 0.1, inside);
    float pixel = length(fwidth(place.xz)) * 0.5;
    float stick = covered(place.xz + bent * down + waves, 0.003 + pixel);
    float shade = covered(place.xz + bent * (down + 0.012) + waves + vec2(0.012, 0.008), 0.014 + pixel);
    ground *= 1.0 - 0.5 * shade;
    ground = mix(ground, wood * daylight * (1.05 - 0.25 * deep), stick);
    vec3 color = mix(ground, sky, shine * (1.0 - 0.7 * stick)) * (1.0 - 0.3 * shade * (1.0 - stick));
    float line = smoothstep(0.02, 0.035, inside) * (1.0 - smoothstep(0.05, 0.065, inside));
    color = mix(color, mix(mirror, daylight, 0.5), line * 0.4 * (1.0 - 0.75 * stick));
    if (rain > 0.0) {
      float drops = rings(place.xz * 3.2, 0.0) + rings(place.xz * 4.3 + 17.0, 3.0);
      color = mix(color, mix(mirror, daylight, 0.7), min(1.0, drops) * 0.6);
    }
    float shows = 1.0 - smoothstep(${FADES[0].toFixed(1)}, ${FADES[1].toFixed(1)}, distance(cameraPosition, place));
    gl_FragColor = vec4(mix(mud * daylight * 0.45, color, water), max(water * 0.94, damp) * shows);
    #include <colorspace_fragment>
    #include <fog_fragment>
  }`;

/** Water that stays on the ground when it pours, and dries up later. */
export class Puddles {
  readonly mesh: THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private level = { value: 0 };
  private sticks = { value: Array.from({ length: SUNK.most }, () => new THREE.Vector4()) };
  private shown = { value: Array.from({ length: SUNK.most }, () => 0) };

  constructor(time: { value: number }) {
    puddles = findPuddles();
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      fog: true,
      polygonOffset: true,
      polygonOffsetFactor: -3,
      polygonOffsetUnits: -3,
      uniforms: {
        ...THREE.UniformsUtils.clone(THREE.UniformsLib.fog),
        level: this.level,
        rain: SETTLED.rain,
        mud: { value: new THREE.Color('#8a6038') },
        daylight: Daylight.tint,
        mirror: Daylight.mirror,
        wood: { value: new THREE.Color(STICK_COLOR) },
        sticks: this.sticks,
        shown: this.shown,
      },
      vertexShader: VERTEX,
      fragmentShader: FRAGMENT,
    });
    material.uniforms.time = time;
    this.mesh = new THREE.Mesh(shapeOf(puddles), material);
    this.mesh.name = 'puddles';
    // Over the prints that were there before, and under everything else that can be seen through
    this.mesh.renderOrder = -0.5;
  }

  update() {
    this.level.value = howFull();
    this.mesh.visible = this.level.value > 0;
    // The last ones, if there are too many
    const seen = [...sunk].slice(-SUNK.most);
    for (let i = 0; i < SUNK.most; i++) {
      const one = seen[i];
      this.shown.value[i] = one?.shows ?? 0;
      if (one) this.sticks.value[i]?.set(one.from.x, one.from.z, one.to.x, one.to.z);
    }
  }

  dispose() {
    this.mesh.geometry.dispose();
    this.mesh.material.dispose();
  }
}
