import * as THREE from 'three';
import { mergeVertices, toCreasedNormals } from 'three/addons/utils/BufferGeometryUtils.js';

import { HANGOUTS, type Point } from '@campfire/shared';

import { changeShader } from './scatter';

/** How much snow lies on everything, how wet it is, how much water stays on the ground, and how much it rains, from 0 to 1. */
export const SETTLED = { snowCover: { value: 0 }, wetness: { value: 0 }, puddles: { value: 0 }, rain: { value: 0 } };

const SNOW = new THREE.Color('#f3f8ff').multiplyScalar(1.12);
/** A fire keeps the ground around it free of snow, this far out in metres. */
export const MELTED = 2.3;
/** How much less snow lies where everyone walks, for the ways to be found: only patches of it are left. */
const TRODDEN = 0.8;
/** Something that isn't on this island, for shaders that always have as many. */
export const NOWHERE = -1000;
/** The most fires an island has: the one in the middle and those of the smaller camps. */
const FIRES = 1 + Object.keys(HANGOUTS).length;
/** What keeps the snow away: those, and a hot spring. */
const WARM = FIRES + 1;
const fires = { value: Array.from({ length: WARM }, () => new THREE.Vector3(NOWHERE, NOWHERE, 0)) };
/** Forgets where the fires of the last island were. */
export const forgetFires = () => fires.value.forEach((spot) => spot.set(NOWHERE, NOWHERE, 0));
/** Keeps the snow away from one of the island's fires, by how much it burns, from 0 to 1. */
export function melt(index: number, { x, z }: Point, burns: number) {
  fires.value[index]?.set(x, z, MELTED * burns);
}
/** Keeps it away from a hot spring, `reach` metres around it. */
export const melting = ({ x, z }: Point, reach: number) => fires.value[FIRES]?.set(x, z, reach);

const NOISE = `
  // 1 above 0, with an edge as soft as a pixel
  float settledAbove(float value) {
    float soft = max(fwidth(value), 1e-4);
    return smoothstep(-soft, soft, value);
  }
  float settledHash(vec2 p) {
    vec3 any = fract(p.xyx * 0.1031);
    any += dot(any, any.yzx + 33.33);
    return fract((any.x + any.y) * any.z);
  }
  float settledNoise(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(
      mix(settledHash(cell), settledHash(cell + vec2(1.0, 0.0)), f.x),
      mix(settledHash(cell + vec2(0.0, 1.0)), settledHash(cell + vec2(1.0, 1.0)), f.x), f.y);
  }`;

/** Adds what the shaders below need: the uniforms, the noise, and where in the world a pixel is. */
function prepare(shader: Parameters<THREE.Material['onBeforeCompile']>[0]) {
  Object.assign(shader.uniforms, SETTLED, { snowColor: { value: SNOW } });
  shader.vertexShader = shader.vertexShader
    .replace('#include <common>', '#include <common>\nvarying vec3 settledAt;')
    .replace(
      '#include <project_vertex>',
      `#include <project_vertex>
      vec4 settledPlace = vec4(transformed, 1.0);
      #ifdef USE_INSTANCING
        settledPlace = instanceMatrix * settledPlace;
      #endif
      settledAt = (modelMatrix * settledPlace).xyz;`,
    );
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <common>',
    `#include <common>
    uniform float snowCover;
    uniform float wetness;
    uniform vec3 snowColor;
    varying vec3 settledAt;
    ${NOISE}`,
  );
}

/**
 * For something with flat sides, such as a rock: remembers as the `cap` of each corner how much it would face up if the shape
 * was round. Snow then ends at one line around it, instead of covering some of its sides and leaving out others.
 */
export function rounded(geometry: THREE.BufferGeometry) {
  const bare = new THREE.BufferGeometry();
  bare.setAttribute('position', geometry.getAttribute('position'));
  bare.setIndex(geometry.index);
  const round = toCreasedNormals(mergeVertices(bare, 1e-3), Math.PI);
  const normal = round.getAttribute('normal');
  const cap = Float32Array.from({ length: normal.count }, (_, i) => normal.getY(i));
  return geometry.setAttribute('cap', new THREE.BufferAttribute(cap, 1));
}

/**
 * Lets snow settle on whatever faces up, more and more of it. `steep` is how steep it can still lie, from 0 for
 * upright walls to 1 for only where it's flat. Shapes that are `rounded` have to say so.
 */
export const snowy = <Material extends THREE.Material>(material: Material, steep = 0.5, isRounded = false) =>
  changeShader(material, `snowy-${steep}-${isRounded}`, (shader) => {
    prepare(shader);
    if (isRounded) {
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', '#include <common>\nattribute float cap;\nvarying float capped;')
        .replace('#include <project_vertex>', '#include <project_vertex>\ncapped = cap;');
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', '#include <common>\nvarying float capped;')
        .replace(
          '#include <normal_fragment_maps>',
          `#include <normal_fragment_maps>
      if (snowCover > 0.0) {
        // Not so rough that there are holes in it, or patches next to it
        float rough = settledNoise(settledAt.xz * 2.6 + settledAt.y * 1.7) * 0.3 + settledNoise(settledAt.xz * 7.0) * 0.07;
        float least = mix(1.25, ${steep.toFixed(2)}, snowCover) + rough - 0.2;
        diffuseColor.rgb = mix(diffuseColor.rgb, snowColor, settledAbove(capped - least));
      }`,
        );
      return;
    }
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <normal_fragment_maps>',
      `#include <normal_fragment_maps>
      if (snowCover > 0.0) {
        float faces = dot(normal, normalize((viewMatrix * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
        float rough = settledNoise(settledAt.xz * 5.0 + settledAt.y * 3.0) * 0.22 + settledNoise(settledAt.xz * 1.3) * 0.2;
        float least = mix(1.25, ${steep.toFixed(2)}, snowCover) + rough - 0.2;
        diffuseColor.rgb = mix(diffuseColor.rgb, snowColor, settledAbove(faces - least));
      }`,
    );
  });

/** For steep trees: snow lies on each layer of branches from the top down, by the `cap` of a corner, which is 1 up there. */
export const snowCapped = <Material extends THREE.Material>(material: Material) =>
  changeShader(material, 'snow-capped', (shader) => {
    prepare(shader);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float cap;\nvarying float capped;')
      .replace('#include <project_vertex>', '#include <project_vertex>\ncapped = cap;');
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying float capped;')
      .replace(
        '#include <normal_fragment_maps>',
        `#include <normal_fragment_maps>
      if (snowCover > 0.0) {
        float faces = dot(normal, normalize((viewMatrix * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
        float rough = settledNoise(settledAt.xz * 3.1 + settledAt.y * 2.0) * 0.34 + settledNoise(settledAt.xz * 8.0 - settledAt.y * 5.0) * 0.14;
        float edge = 1.0 - snowCover * 0.95 + rough;
        diffuseColor.rgb = mix(diffuseColor.rgb, snowColor, settledAbove(capped - edge) * step(0.0, faces));
      }`,
      );
  });

/** Turns plants whiter in the snow, by up to `share`, as they're too thin for it to lie on them, and buries more than half of them. */
export const frosted = <Material extends THREE.Material>(material: Material, share: number) =>
  changeShader(material, `frosted-${share}`, (shader) => {
    prepare(shader);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nuniform float snowCover;')
      .replace('#include <project_vertex>', 'transformed.y *= 1.0 - snowCover * 0.55;\n#include <project_vertex>');
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <normal_fragment_maps>',
      `#include <normal_fragment_maps>
      diffuseColor.rgb = mix(diffuseColor.rgb, snowColor, smoothstep(0.35, 1.0, snowCover) * ${share.toFixed(2)});`,
    );
  });

/**
 * The ground gets white in patches that grow together, away from fires and the waves, and darker when it's wet. `edge` is
 * how far it is to the bare ground, which people walk on.
 */
export const weathered = <Material extends THREE.Material>(material: Material) =>
  changeShader(material, 'weathered', (shader) => {
    prepare(shader);
    Object.assign(shader.uniforms, { settledFires: fires });
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', `#include <common>\nuniform vec3 settledFires[${WARM}];`)
      .replace(
        '#include <normal_fragment_maps>',
        `#include <normal_fragment_maps>
      diffuseColor.rgb *= 1.0 - wetness * 0.24;
      if (snowCover > 0.0) {
        float drift = settledNoise(settledAt.xz * 0.45) * 0.6 + settledNoise(settledAt.xz * 1.7) * 0.28 + settledNoise(settledAt.xz * 7.0) * 0.12;
        // Turned, for its squares not to show
        vec2 turned = vec2(settledAt.x * 0.8 - settledAt.z * 0.6, settledAt.x * 0.6 + settledAt.z * 0.8);
        float patches = settledNoise(turned * 0.7) * 0.5 + settledNoise(turned.yx * 1.9) * 0.35 + settledNoise(turned * 5.0) * 0.15;
        float trodden = 1.0 - smoothstep(-0.55, 0.45, edge + (patches - 0.5) * 1.3);
        float lies = settledAbove(snowCover * 1.12 - 0.06 - mix(drift, patches, trodden) - trodden * ${TRODDEN.toFixed(2)});
        for (int i = 0; i < ${WARM}; i++) {
          float fire = length(settledAt.xz - settledFires[i].xy) + (drift - 0.5) * 1.6;
          if (settledFires[i].z > 0.0) lies *= settledAbove(fire - settledFires[i].z);
        }
        lies *= settledAbove(settledAt.y + (drift - 0.5) * 0.3 - 0.23);
        diffuseColor.rgb = mix(diffuseColor.rgb, snowColor * (0.93 + drift * 0.1), lies);
      }`,
      );
  });
