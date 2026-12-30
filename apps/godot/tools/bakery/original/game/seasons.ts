import * as THREE from 'three';

import type { Nature } from '@campfire/shared';

import { changeShader } from './scatter';

const NATURES = ['spring', 'summer', 'fall', 'winter'] as const satisfies Nature[];
/** How much of each season it is: spring, summer, fall and winter as x, y, z and w, together always 1. */
export const SEASONAL = { season: { value: new THREE.Vector4(0, 1, 0, 0) } };
/** How long it takes to get from one season to another, in seconds. */
const TURNS = 4;

/** The leaves of trees in fall, and in blossom in spring. */
export const FALL_LEAVES = ['#ea8a35', '#d9572f', '#efb83a'] as const;
/** Those of birches in fall. */
export const GOLDEN = ['#f7c63f', '#ffd95e', '#f3b235'] as const;
export const BLOSSOM = '#ffb9cf';

/** The season around the player, on its way from one to the next. */
export class SeasonNow {
  private started = false;
  /** Whether it's turning right now. */
  turning = false;

  update(nature: Nature, seconds: number) {
    const { value } = SEASONAL.season;
    const most = this.started ? seconds / TURNS : 1;
    this.started = true;
    this.turning = false;
    NATURES.forEach((one, i) => {
      const goal = Number(one === nature);
      const left = goal - value.getComponent(i);
      if (left) this.turning = true;
      value.setComponent(i, Math.abs(left) <= most ? goal : value.getComponent(i) + Math.sign(left) * most);
    });
  }
}

/** How much of a season it is, from 0 to 1. */
export const shareOf = (nature: Nature) => SEASONAL.season.value.getComponent(NATURES.indexOf(nature));

/** A number from 0 to 1 for whatever stands at a spot, which its colors are picked by. The shaders have the same. */
export const lotOf = ({ x, z }: { x: number; z: number }) => {
  const any = x * 7.13 + z * 3.71;
  return any - Math.floor(any);
};
/** One of a few for a spot, the way the shaders pick them. */
export const drawn = <Item>(items: readonly Item[], spot: { x: number; z: number }) =>
  items[Math.min(items.length - 1, Math.floor(lotOf(spot) * items.length))];

/** What greens become in a season. */
interface Tint {
  /** Each plant gets one of them, or stays as it is with null. */
  colors: readonly (string | null)[];
  /** How much of its own color it loses, from 0 to 1. */
  share: number;
  /** How much brighter it gets than its own green. */
  light?: number;
}
export type Tints = Partial<Record<Nature, Tint>>;

const number = (value: number) => value.toFixed(4);
const weights = (shares: Record<Nature, number>) => `vec4(${NATURES.map((one) => number(shares[one])).join(', ')})`;

/** A color with the brightness of 1, times `light`. */
function hueOf(color: string, light: number) {
  const { r, g, b } = new THREE.Color(color);
  const scale = light / (r * 0.2126 + g * 0.7152 + b * 0.0722);
  return `vec3(${[r, g, b].map((part) => number(part * scale)).join(', ')})`;
}

/** Tells a shader which season it is, once for all of the changes below. */
function declare(shader: Parameters<THREE.Material['onBeforeCompile']>[0]) {
  if ('season' in shader.uniforms) return;
  Object.assign(shader.uniforms, SEASONAL);
  shader.vertexShader = shader.vertexShader.replace('#include <common>', '#include <common>\nuniform vec4 season;');
}

/** Gives the green parts of plants, or of the ground, the colors of the season. Wood and flowers keep theirs. */
export const seasonal = <Material extends THREE.Material>(material: Material, name: string, tints: Tints) =>
  changeShader(material, `seasonal-${name}`, (shader) => {
    declare(shader);
    const steps = NATURES.flatMap((nature, i) => {
      const tint = tints[nature];
      if (!tint) return [];
      const { colors, share, light = 1 } = tint;
      return colors.map((color, k) => {
        if (!color) return '';
        const [from, to] = [k / colors.length, k === colors.length - 1 ? 2 : (k + 1) / colors.length];
        return `if (lot >= ${number(from)} && lot < ${number(to)})
          vColor.rgb = mix(vColor.rgb, ${hueOf(color, light)} * bright, green * season[${i}] * ${number(share)});`;
      });
    });
    shader.vertexShader = shader.vertexShader.replace(
      '#include <color_vertex>',
      `#include <color_vertex>
        {
          float lot = 0.0;
          #ifdef USE_INSTANCING
            lot = fract(instanceMatrix[3].x * 7.13 + instanceMatrix[3].z * 3.71);
          #endif
          float green = smoothstep(0.01, 0.06, vColor.g - vColor.r);
          float bright = dot(vColor.rgb, vec3(0.2126, 0.7152, 0.0722));
          ${steps.join('\n')}
        }`,
    );
  });

/** Lets plants grow only in some seasons, by how big they are in each. */
export const growing = <Material extends THREE.Material>(material: Material, sizes: Record<Nature, number>) =>
  changeShader(material, `growing-${NATURES.map((one) => sizes[one]).join('-')}`, (shader) => {
    declare(shader);
    shader.vertexShader = shader.vertexShader.replace(
      '#include <project_vertex>',
      `transformed *= dot(season, ${weights(sizes)});\n#include <project_vertex>`,
    );
  });

/** Trees lose their leaves in winter: each corner goes back into the branch at its `root`. */
export const shedding = <Material extends THREE.Material>(material: Material) =>
  changeShader(material, 'shedding', (shader) => {
    declare(shader);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute vec3 root;')
      .replace(
        '#include <project_vertex>',
        'transformed = mix(transformed, root, season.w);\n#include <project_vertex>',
      );
  });
