import * as THREE from 'three';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

import { castShadows } from './casters';

/** Light falls on toon materials in these steps, from shadow to sun. */
const steps = new THREE.DataTexture(new Uint8Array([88, 195, 255]), 3, 1, THREE.RedFormat);
steps.needsUpdate = true;

export function toon(parameters: THREE.MeshToonMaterialParameters) {
  return new THREE.MeshToonMaterial({ gradientMap: steps, ...parameters });
}

/** Where the sun only grazes a surface, as the cosine of the angle between them: from shade to light. */
const GRAZED = { from: '0.06', to: '0.14' };

/** How deep the space is that the sun's shadows cover, in metres. */
export const SHADOW_DEPTH = 119;
/** Nothing closer than this casts a shadow on a cat, which is a little more than its own size. */
const OWN_SHADOW = 1.3;

/**
 * For the cats: a single, slightly soft edge between light and shade, and no shadows from their own ears and
 * paws. Trees still cast theirs. What they do need, such as under the chin, is drawn with `toonShade`.
 */
export function softToon(parameters: THREE.MeshToonMaterialParameters) {
  const material = toon(parameters);
  material.defines = {
    ...material.defines,
    SOFT_TOON: '',
    OWN_SHADOW_METRES: OWN_SHADOW.toFixed(2),
  };
  return material;
}

export const hidesOwnShadow = ({ material }: THREE.Mesh) =>
  !Array.isArray(material) && material.defines !== undefined && 'SOFT_TOON' in material.defines;

/** 1 where a value is below an edge, softened by a pixel. */
export const EDGE = `float below(float edge, float value) {
  float soft = max(fwidth(value), 1e-5);
  return 1.0 - smoothstep(edge - soft, edge + soft, value);
}`;

/** The sun would burn out the lighter colors. */
export const SOFTER = `outgoingLight *= 0.9;
  #include <opaque_fragment>`;

/** That, and a thin line of light along the top of the shape, inside the drawn outline. */
export const RIM_LIGHT = `float rim = 1.0 - max(dot(normalize(vViewPosition), normal), 0.0);
  outgoingLight += diffuseColor.rgb * smoothstep(0.62, 0.68, rim) * smoothstep(0.1, 0.5, normal.y) * 0.22;`;
export const RIM = `${RIM_LIGHT}
  ${SOFTER}`;

/**
 * Gives cast shadows the same tone as the side away from the sun, in every toon material. By default they
 * are darker, and where a round shape turns away from the light the two overlap in a smudge. Lamps and
 * fires glow softly instead of in steps, as a second set of hard edges makes a mess of the sun's.
 */
function shareShadowTone() {
  const chunks = THREE.ShaderChunk;
  // Already done, when this file reloads during development
  if (chunks.gradientmap_pars_fragment.includes('toonSun')) return;
  const castShadow = /directLight\.color \*= (.*getShadow\( directionalShadowMap.*);/;
  const lightStep = 'return vec3( textureLod( gradientMap, coord, 0.0 ).r );';
  if (!castShadow.test(chunks.lights_fragment_begin) || !chunks.gradientmap_pars_fragment.includes(lightStep)) {
    throw new Error('This version of Three.js applies shadows in another way');
  }
  const fireShadow = 'vPointShadowCoord[ i ],';
  if (!chunks.lights_fragment_begin.includes(fireShadow)) {
    throw new Error('This version of Three.js applies the shadows of lamps in another way');
  }
  chunks.lights_fragment_begin = chunks.lights_fragment_begin.replace(
    fireShadow,
    'fromFire( vPointShadowCoord[ i ] ),',
  );
  // As if everything were that much closer to the light than it is, for what has no shadows of its own
  chunks.shadowmap_pars_fragment = `#ifndef OWN_SHADOW_METRES
    #define OWN_SHADOW_METRES 0.0
  #endif
  #define OWN_SHADOW ( OWN_SHADOW_METRES / ${SHADOW_DEPTH.toFixed(1)} )
  vec4 fromFire( vec4 way ) {
    return vec4( way.xyz * max( 0.0, 1.0 - OWN_SHADOW_METRES / length( way.xyz ) ), way.w );
  }
  ${chunks.shadowmap_pars_fragment}`;
  const bias = 'directionalLightShadow.shadowBias';
  chunks.lights_fragment_begin = chunks.lights_fragment_begin.replace(castShadow, (_line, usual: string) => {
    const shadow = usual.replace(bias, `${bias} - OWN_SHADOW`);
    return `
    #ifdef TOON
      toonSun = true;
      toonShadow = ${shadow};
    #else
      directLight.color *= ${shadow};
    #endif`;
  });
  chunks.gradientmap_pars_fragment = `bool toonSun = false;\nfloat toonShadow = 1.0;\nfloat toonShade = 1.0;\n${chunks.gradientmap_pars_fragment.replace(
    lightStep,
    `if ( ! toonSun ) return vec3( smoothstep( -0.4, 1.0, dotNL ) );
    float darkest = textureLod( gradientMap, vec2( 0.0 ), 0.0 ).r;
    float lit = mix( darkest, 1.0, min( toonShade, smoothstep( 0.3, 0.7, toonShadow ) ) );
    #ifdef SOFT_TOON
      return vec3( min( lit, mix( darkest, 1.0, smoothstep( -0.05, 0.05, dotNL ) ) ) );
    #else
      // What the sun only grazes is in the shade, before the edge of its own shadow can leave teeth on it
      float grazed = mix( darkest, 1.0, smoothstep( ${GRAZED.from}, ${GRAZED.to}, dotNL ) );
      return vec3( min( min( lit, grazed ), textureLod( gradientMap, coord, 0.0 ).r ) );
    #endif`,
  )}`;
}
shareShadowTone();

/**
 * Has every pixel skip the fires and lamps whose light doesn't get there. Three.js works them all out, also those that
 * are off, and there are always as many of them, as each other number would need all shaders to be made anew.
 */
function skipDarkLights() {
  const chunks = THREE.ShaderChunk;
  const begin = 'getPointLightInfo( pointLight, geometryPosition, directLight );';
  const end =
    'RE_Direct( directLight, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );';
  const [before, after, ...more] = chunks.lights_fragment_begin.split(begin);
  // Already done, when this file reloads during development
  if (after?.trimStart().startsWith('if ( directLight.visible ) {')) return;
  if (!after?.includes(end) || more.length) throw new Error('This version of Three.js applies lamps in another way');
  // The first one after it is that of the same light
  chunks.lights_fragment_begin = `${before}${begin}
    if ( directLight.visible ) {${after.replace(end, `${end}\n    }`)}`;
}
skipDarkLights();

const INK = '#2b2030';
export const OUTLINE_WIDTH = 0.011;

/**
 * How much closer to the camera than it is something is drawn that hangs down from the neck, in metres, for what lies under
 * it not to cut into its line. Up at the head it's where it is.
 */
const HANGS = { nearer: 0.045, from: 0.44, to: 0.475 };
/** Draws what's around a neck like that. Its line needs the same. */
export function drawNearer(shader: Parameters<THREE.Material['onBeforeCompile']>[0]) {
  shader.vertexShader = shader.vertexShader.replace(
    '#include <project_vertex>',
    `#include <project_vertex>
    float nearer = ${HANGS.nearer} * (1.0 - smoothstep(${HANGS.from}, ${HANGS.to}, position.y));
    vec4 closer = projectionMatrix * (mvPosition + vec4(0.0, 0.0, nearer, 0.0));
    gl_Position.z = closer.z / closer.w * gl_Position.w;`,
  );
}

const lines = new Set<THREE.Material>();
let linesShown = true;
/** Draws the lines around everything, or leaves them all out. */
export function showLines(on: boolean) {
  linesShown = on;
  for (const line of lines) line.visible = on;
}

export function makeOutline(width = OUTLINE_WIDTH, hangs = false) {
  const material = new THREE.MeshBasicMaterial({ color: INK, side: THREE.BackSide });
  material.defines = { LINE_WIDTH: width.toFixed(5), ...(hangs && { HANGS: '' }) };
  material.onBeforeCompile = (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <begin_vertex>',
      `vec3 transformed = position + normal * LINE_WIDTH * (1.0 - fold);`,
    );
    // Shapes without folds don't have this, and get 0 for it
    shader.vertexShader = `attribute float fold;\n${shader.vertexShader}`;
    if (hangs) drawNearer(shader);
  };
  material.visible = linesShown;
  lines.add(material);
  return material;
}

/** Another one of a line, whatever was changed about it, that comes and goes with all others. */
export function outlineLike(line: THREE.Material) {
  const other = line.clone();
  other.visible = linesShown;
  lines.add(other);
  return other;
}

export const isLineMaterial = (material: THREE.Material) => lines.has(material);
/** Whether a mesh is only the line around another one. */
export const isLine = ({ material }: THREE.Mesh) => !Array.isArray(material) && isLineMaterial(material);
/** How wide a line is, and how to make another one like it. */
export function lineLike({ defines }: THREE.Material) {
  const width = Number(defines?.LINE_WIDTH ?? OUTLINE_WIDTH);
  return { width, make: () => makeOutline(width) };
}

/**
 * The usual line, and the same one for shapes on joints and for those that stretch. Three.js would have to switch what a
 * material draws with for every mesh if they shared one, which takes far longer than drawing them.
 */
export const outline = makeOutline();
export const jointOutline = makeOutline();
/** For what's around a neck. */
export const neckOutline = makeOutline(OUTLINE_WIDTH, true);
const stretchOutline = makeOutline();

const thinLines = new Map<number, THREE.Material>();
/** The usual line, but only a `share` of its width, for something small. */
export function thinner(share: number) {
  const tenths = Math.round(share * 10);
  const line = thinLines.get(tenths) ?? (tenths >= 10 ? outline : makeOutline((OUTLINE_WIDTH * tenths) / 10));
  thinLines.set(tenths, line);
  return line;
}

/**
 * A mesh with a drawn line around it: the same shape again, a little bigger and inside out, so only its
 * rim shows. Scale the geometry rather than the mesh, or the line's width scales too. Shapes with hard edges
 * get them smoothed for the line. Round shapes don't need that: give those the `line` to draw with.
 */
export function outlined(
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  line?: THREE.Material,
  smoothed = !line,
) {
  const mesh = new THREE.Mesh(geometry, material);
  castShadows(mesh);
  mesh.receiveShadow = true;

  if (!smoothed) {
    mesh.add(new THREE.Mesh(geometry, line === outline && geometry.morphAttributes.position ? stretchOutline : line));
    return mesh;
  }
  // Shared corners get one normal between them, or the line would break open there
  const hull = geometry.clone();
  for (const name of Object.keys(hull.attributes)) if (name !== 'position') hull.deleteAttribute(name);
  const smooth = mergeVertices(hull, 1e-4);
  smooth.computeVertexNormals();
  mesh.add(new THREE.Mesh(smooth, line ?? outline));
  return mesh;
}

/** A texture drawn on a canvas. */
export function drawn(width: number, height: number, draw: (context: CanvasRenderingContext2D) => void) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d');
  if (context) draw(context);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 4;
  return texture;
}

/** Frees everything below an object on the graphics card. */
export function disposeTree(root: THREE.Object3D) {
  root.traverse((object) => {
    if (object instanceof THREE.Mesh || object instanceof THREE.Points) object.geometry.dispose();
  });
}
