import * as THREE from 'three';

import { CAMPFIRE } from '@campfire/shared';

import { changeShader } from './scatter';

/** How much snow lies on everything, and how wet it is, from 0 to 1. */
export const SETTLED = { snowCover: { value: 0 }, wetness: { value: 0 } };

const SNOW = new THREE.Color('#f3f8ff').multiplyScalar(1.12);
/** The fire keeps the ground around it free of snow, this far out in metres. */
export const MELTED = 2.3;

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
 * Lets snow settle on whatever faces up, more and more of it. `steep` is how steep it can still lie, from 0 for
 * upright walls to 1 for only where it's flat.
 */
export const snowy = <Material extends THREE.Material>(material: Material, steep = 0.5) =>
  changeShader(material, `snowy-${steep}`, (shader) => {
    prepare(shader);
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

/** The ground gets white in patches that grow together, away from the fire and the waves, and darker when it's wet. */
export const weathered = <Material extends THREE.Material>(material: Material) =>
  changeShader(material, 'weathered', (shader) => {
    prepare(shader);
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <normal_fragment_maps>',
      `#include <normal_fragment_maps>
      diffuseColor.rgb *= 1.0 - wetness * 0.24;
      if (snowCover > 0.0) {
        float drift = settledNoise(settledAt.xz * 0.45) * 0.6 + settledNoise(settledAt.xz * 1.7) * 0.28 + settledNoise(settledAt.xz * 7.0) * 0.12;
        float lies = settledAbove(snowCover * 1.12 - 0.06 - drift);
        float fire = length(settledAt.xz - vec2(${CAMPFIRE.x.toFixed(2)}, ${CAMPFIRE.z.toFixed(2)})) + (drift - 0.5) * 1.6;
        lies *= settledAbove(fire - ${MELTED.toFixed(2)});
        lies *= settledAbove(settledAt.y + (drift - 0.5) * 0.3 - 0.23);
        diffuseColor.rgb = mix(diffuseColor.rgb, snowColor * (0.93 + drift * 0.1), lies);
      }`,
    );
  });
