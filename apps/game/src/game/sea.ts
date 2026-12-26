import * as THREE from 'three';

import { CELL, makeNoise, smoothstep, type River } from '@campfire/shared';

import { AURORA_MIRROR } from './aurora';
import { Daylight } from './daylight';
import { land } from './here';
import { FARTHEST_SIGHT } from './sky';
import { WATER_PARTS } from './water';

/** How far away the sea ends, in metres: well beyond what anyone sees. It fades out from this share of the way on. */
export const SEA_ENDS = FARTHEST_SIGHT * 1.3;
const FADES = 0.75;
/** In how many squares it's drawn each way, as spots on one that large would be too inexact up close. */
const SQUARES = 8;
/** How much of the land's detail it knows: every so many of its squares. */
const EVERY = 2;
/** Waves don't roll further inland than this, in metres from the coast, and are gone a little before. */
const INLAND = { from: 3, to: 9 };
/** So deep that no waves break there, in metres. */
const CALM = 3;
/** Far from any river, in metres. */
const AWAY = 40;
/** The river slows down towards its ends, this far from them, in metres. */
const SLOWS = { from: 20, to: 6 };
/** Where a river without a pond parts, to flow into the sea both ways, it's calm for this far, in metres. */
const PARTS = { from: 4, to: 14 };

/**
 * Out at sea, glints lie the way the wind blows, turning by up to `turns` radians every now and then. Where land is
 * within a few `rings` of them, in metres, they turn along with it: all the way for ground this `steep`.
 */
const LIES = { every: 6, wind: 0.12, turns: 0.45, wide: 34, rings: [4, 9, 16], corners: 12, steep: 0.09 };
/** In how many ways glints can lie, each of them drawn by itself, as noise that's bent would be torn. */
const WAYS = 10;

const VERTEX = `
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
  }`;

const FRAGMENT = `
  uniform float time;
  uniform sampler2D ground;
  uniform sampler2D lies;
  uniform float lieWide;
  uniform float wide;
  uniform float river;
  uniform float parts;
  uniform vec3 shallow;
  uniform vec3 deep;
  uniform vec3 foam;
  uniform vec3 daylight;
  uniform float overcast;
  uniform float rough;
  varying vec2 spot;
  varying float away;
  #include <common>
  #include <fog_pars_fragment>
  ${WATER_PARTS.pars}

  /** Long, thin glints that drift along, all of them lying one way. */
  float streaks(float way) {
    way = mod(way, ${WAYS.toFixed(1)});
    float turn = way * PI / ${WAYS.toFixed(1)};
    vec2 ahead = vec2(cos(turn), sin(turn));
    vec2 at = vec2(dot(spot, ahead), dot(spot, vec2(-ahead.y, ahead.x))) + way * 31.0;
    return noise(vec2(at.x * 0.5 + time * 0.3, at.y * 2.2 - time * 0.12));
  }

  void main() {
    vec4 below = texture2D(ground, spot / wide + 0.5);
    float depth = -below.r;
    // Waves don't care about the shallows levelling off
    float beach = -below.g;
    float along = below.b;
    float aside = below.a;
    // 1 in the middle of the river, where it's the fastest
    float flows = (1.0 - smoothstep(1.6, 4.0, abs(aside)))
      * (1.0 - smoothstep(river - ${SLOWS.from.toFixed(1)}, river - ${SLOWS.to.toFixed(1)}, abs(along)))
      * max(1.0 - parts, smoothstep(${PARTS.from.toFixed(1)}, ${PARTS.to.toFixed(1)}, abs(along)));
    // Either way it's towards the sea, and not the same on both sides
    float down = mix(along, abs(along) + step(0.0, along) * 57.0, parts);
    float ripple = noise(spot * 0.55 + time * 0.25) + noise(spot * 0.9 - time * 0.2);

    vec3 color = mix(shallow, deep, smoothstep(0.1, 3.4, depth + (ripple - 1.0) * 0.25));
    // Those of the two closest ways, one of which ends where the other begins
    vec2 lie = texture2D(lies, spot / lieWide + 0.5).rg;
    float way = atan(lie.y, lie.x) * 0.5 / PI * ${WAYS.toFixed(1)};
    float other = smoothstep(0.4, 0.6, fract(way)) * 0.4;
    float glint = max(streaks(floor(way)) - other, streaks(floor(way) + 1.0) - 0.4 + other) * (1.0 - flows);
    // Down the river they go along with it, and are pulled long
    float drift = noise(vec2(down * 0.8 - time * 1.15, aside * 5.5 + noise(vec2(down * 0.5 - time * 0.7, 7.0)) * 2.0));
    float glints = max(smoothstep(0.83 - rough * 0.1, 0.87 - rough * 0.08, glint), smoothstep(0.78, 0.82, drift) * step(0.5, flows));
    // Too fine to draw far away and too big from up close
    color = mix(color, foam, glints * (0.35 + rough * 0.3) * smoothstep(2.0, 9.0, away) * (1.0 - smoothstep(25.0, 110.0, away)));

    // Waves that roll in and fade out on the beach
    float wave = fract(beach * 1.3 + time * 0.16);
    // Further out in a storm, and wider
    float line = smoothstep(0.86 - rough * 0.16, 0.9 - rough * 0.12, wave + (ripple - 1.0) * (0.12 + rough * 0.2))
      * (1.0 - smoothstep(0.25 + rough * 0.8, 1.1 + rough * 1.1, beach));
    float edge = 1.0 - smoothstep(0.05, 0.09, depth + (ripple - 1.0) * 0.07);
    float white = max(line * 0.75, edge);
    color = mix(underClouds(color, overcast), foam, white) * daylight;
    color += auroraIn(vec3(spot.x, 0.0, spot.y), time) * (1.0 - white);

    gl_FragColor = vec4(color, max(white, smoothstep(-0.02, 1.4, depth) * 0.35 + 0.57 + smoothstep(1.4, 3.6, depth) * 0.08));
    #include <colorspace_fragment>
    #include <fog_fragment>
    // Whatever is behind it has the color of the haze already, other than the islands far away
    float ends = smoothstep(${FADES.toFixed(2)}, 1.0, distance(spot, cameraPosition.xz) / ${SEA_ENDS.toFixed(1)});
    gl_FragColor.a *= 1.0 - smoothstep(0.6, 1.0, max(fogFactor, ends));
  }`;

/**
 * For the sea to know where it's shallow, and where the river flows: how high the ground is, how high if the beach went
 * on, and how far along and beside the middle of the river a spot is.
 */
function makeMap(river: River | null) {
  const size = Math.round((land.half * 2) / CELL / EVERY) + 1;
  const values = new Uint16Array(size * size * 4);
  const half = (river?.length ?? 0) / 2;
  const { toHalfFloat } = THREE.DataUtils;
  const spots = Array.from({ length: size * size }, (_, i) => ({
    x: (i % size) * EVERY * CELL - land.half,
    z: Math.floor(i / size) * EVERY * CELL - land.half,
  }));
  const nears = spots.map(({ x, z }) => river?.near(x, z) ?? null);
  /** Far away on the same side as the spots next to it, or the river would seem to run between the two. */
  const farFrom = (i: number) => {
    const beside = [i - 1, i + 1, i - size, i + size, i - size - 1, i - size + 1, i + size - 1, i + size + 1];
    return beside.some((other) => (nears[other]?.distance ?? 0) < 0) ? -AWAY : AWAY;
  };
  for (const [at, { x, z }] of spots.entries()) {
    const inland = smoothstep(INLAND.from, INLAND.to, -land.coastDistance(x, z));
    const beach = land.beachHeight(x, z);
    const near = nears[at];
    const i = at * 4;
    values[i] = toHalfFloat(land.terrainHeight(x, z));
    values[i + 1] = toHalfFloat(beach + (-CALM - beach) * inland);
    values[i + 2] = toHalfFloat((near?.along ?? half * 2) - half);
    values[i + 3] = toHalfFloat(near?.distance ?? farFrom(at));
  }
  return asMap(values, size);
}

/**
 * Which way glints lie: the cosine and sine of twice the angle, for the ways between two of its pixels to be right.
 * The ground in circles around a spot tells where the shore is.
 */
function makeLies() {
  const size = Math.round((land.half * 2) / LIES.every) + 1;
  const values = new Uint16Array(size * size * 4);
  const noise = makeNoise(land.seed);
  const { toHalfFloat } = THREE.DataUtils;
  const around = LIES.rings.flatMap((far) =>
    Array.from({ length: LIES.corners }, (_, i) => {
      const turn = (i / LIES.corners) * Math.PI * 2;
      return { x: Math.cos(turn), z: Math.sin(turn), far };
    }),
  );
  for (let row = 0; row < size; row++) {
    for (let column = 0; column < size; column++) {
      const [x, z] = [column * LIES.every - land.half, row * LIES.every - land.half];
      const wind = LIES.wind + (noise(x / LIES.wide, z / LIES.wide) - 0.5) * 2 * LIES.turns;
      // How steep it is on average, and which way
      let [upX, upZ] = [0, 0];
      for (const ring of around) {
        const height = Math.min(1, land.terrainHeight(x + ring.x * ring.far, z + ring.z * ring.far));
        upX += (ring.x * height * 2) / ring.far / around.length;
        upZ += (ring.z * height * 2) / ring.far / around.length;
      }
      const near = smoothstep(0, LIES.steep, Math.hypot(upX, upZ));
      const shore = Math.atan2(upZ, upX) + Math.PI / 2;
      const i = (row * size + column) * 4;
      values[i] = toHalfFloat(Math.cos(wind * 2) * (1 - near) + Math.cos(shore * 2) * near);
      values[i + 1] = toHalfFloat(Math.sin(wind * 2) * (1 - near) + Math.sin(shore * 2) * near);
    }
  }
  return { map: asMap(values, size), wide: size * LIES.every };
}

function asMap(values: Uint16Array<ArrayBuffer>, size: number) {
  const map = new THREE.DataTexture(values, size, size, THREE.RGBAFormat, THREE.HalfFloatType);
  map.magFilter = map.minFilter = THREE.LinearFilter;
  map.needsUpdate = true;
  return map;
}

/** The water all around the island and in its river, which are both as high. */
export class Sea {
  readonly mesh: THREE.Mesh<THREE.PlaneGeometry, THREE.ShaderMaterial>;
  private map: THREE.DataTexture;
  /** How much of a storm there is, from 0 to 1. */
  readonly rough = { value: 0 };
  private lies = makeLies();

  constructor(time: { value: number }) {
    this.map = makeMap(land.river);
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      fog: true,
      uniforms: {
        ...THREE.UniformsUtils.clone(THREE.UniformsLib.fog),
        ground: { value: this.map },
        lies: { value: this.lies.map },
        lieWide: { value: this.lies.wide },
        // Each of its pixels is in the middle of a corner
        wide: { value: land.half * 2 + EVERY * CELL },
        river: { value: (land.river?.length ?? 0) / 2 },
        parts: { value: land.river?.pond ? 0 : 1 },
        shallow: { value: new THREE.Color(WATER_PARTS.colors.shallow) },
        deep: { value: new THREE.Color(WATER_PARTS.colors.deep) },
        foam: { value: new THREE.Color(WATER_PARTS.colors.foam) },
        daylight: Daylight.tint,
        overcast: Daylight.overcast,
        rough: this.rough,
        ...AURORA_MIRROR.uniforms,
      },
      vertexShader: VERTEX,
      fragmentShader: FRAGMENT,
    });
    material.uniforms.time = time;
    const shape = new THREE.PlaneGeometry(SEA_ENDS * 2, SEA_ENDS * 2, SQUARES, SQUARES);
    this.mesh = new THREE.Mesh(shape.rotateX(-Math.PI / 2), material);
  }

  /** Goes along with the camera, for nobody to see where it ends. Its waves stay where they are. */
  follow({ x, z }: THREE.Vector3) {
    this.mesh.position.set(x, 0, z);
    this.mesh.updateMatrixWorld();
  }

  dispose() {
    this.map.dispose();
    this.lies.map.dispose();
  }
}
