import * as THREE from 'three';

import { CLOTH_PATTERNS, type Cloth, type ClothPattern } from '@campfire/shared';

import { NECK_HEIGHT } from './cat-shapes';
import { CLOTH_PAINTS, colorOf } from './looks';
import { DYES } from './sewing';
import { EDGE, RIM, softToon } from './toon';

/** How far around a print is laid out, in metres from the middle, and how big it is. */
const PLACES = {
  hat: { radius: 0.3, size: 1.35 },
  body: { radius: 0.17, size: 1 },
  sleeve: { radius: 0.08, size: 1 },
};

/** Shader code for the color of a `spot` on fabric, `dyed` in one of the ways there are, or with its `ownColor`. */
export function fabricColor(place: keyof typeof PLACES) {
  const { radius, size } = PLACES[place];
  return `int kind = int(dyed + 0.5);
  if (kind == ${DYES.own}) diffuseColor.rgb = ownColor;
  else if (kind == ${DYES.mark}) diffuseColor.rgb = markColor;
  else if (kind == ${DYES.dark}) diffuseColor.rgb = dyeColor * 0.78;
  else if (kind == ${DYES.woven}) {
    // Rings from the middle out, as straw is laid
    float strand = abs(mod(length(spot.xz) - spot.y * 0.6, 0.034) - 0.017) - 0.0022;
    diffuseColor.rgb = mix(ownColor, ownColor * 0.84, below(0.0, strand));
  } else {
    diffuseColor.rgb = dyeColor;
    vec3 way = normalize(spot);
    bool above = ${place === 'hat' ? 'way.y > 0.8' : 'false'};
    vec2 sheet = (above ? spot.xz : vec2(atan(spot.x, spot.z) * ${radius.toFixed(3)}, spot.y)) / ${size.toFixed(2)};
    float stripe = abs(mod(spot.y / ${size.toFixed(2)}, 0.062) - 0.031) - 0.0125;
    vec2 cell = mod(vec2(sheet.x + sheet.y, sheet.x - sheet.y), 0.074) - 0.037;
    float marked = print > 1.5 ? length(cell) - 0.0165 : print > 0.5 ? stripe : 1.0;
    if (kind == ${DYES.printed}) diffuseColor.rgb = mix(diffuseColor.rgb, markColor, below(0.0, marked));
  }
  ${place === 'body' ? `// Under the chin\n  toonShade = below(${(NECK_HEIGHT - 0.055).toFixed(4)} + spot.x * spot.x * 1.2, spot.y);` : ''}`;
}

/** What a hat or a piece of clothing is made of, in the color and with the print the player picked. */
export class Fabric {
  readonly materials: Partial<Record<keyof typeof PLACES, THREE.MeshToonMaterial>> = {};
  readonly uniforms = {
    dyeColor: { value: new THREE.Color() },
    markColor: { value: new THREE.Color() },
    print: { value: 0 },
  };

  constructor(...places: (keyof typeof PLACES)[]) {
    for (const place of places) {
      const material = softToon({ vertexColors: true });
      material.onBeforeCompile = (shader) => this.paint(shader, place);
      material.customProgramCacheKey = () => `fabric-${place}`;
      this.materials[place] = material;
    }
  }

  set(color: Cloth, pattern: ClothPattern, mark: Cloth) {
    const { dyeColor, markColor, print } = this.uniforms;
    dyeColor.value.set(colorOf(CLOTH_PAINTS, color));
    markColor.value.set(colorOf(CLOTH_PAINTS, mark));
    print.value = CLOTH_PATTERNS.indexOf(pattern);
  }

  private paint(shader: THREE.WebGLProgramParametersWithUniforms, place: keyof typeof PLACES) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float dye;\nvarying float dyed;\nvarying vec3 spot;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nspot = position;\ndyed = dye;');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        uniform vec3 dyeColor;
        uniform vec3 markColor;
        uniform float print;
        varying float dyed;
        varying vec3 spot;`,
      )
      .replace('#include <color_fragment>', `vec3 ownColor = vColor.rgb;\n${fabricColor(place)}`)
      .replace('#include <opaque_fragment>', RIM);
  }

  dispose() {
    for (const material of Object.values(this.materials)) material.dispose();
  }
}
