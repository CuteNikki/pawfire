import * as THREE from 'three';

import { CLOTH_PATTERNS, type Look } from '@campfire/shared';

import { CLOTH_PAINTS, COAT_PAINTS, EYE_PAINTS, NOSE_PAINTS } from './looks';
import { drawn, toon } from './toon';

const INK = '#33242e';
const WHITE = '#fffaf2';

export type Face = 'open' | 'closed' | 'happy' | 'joy';

/** The part of the head the face is drawn on, in degrees. */
const FACE_AREA = { width: 140, height: 100 };
const FACE_PIXELS = 9;
const COAT_PIXELS = 4;

/** Makes 0, 0 the middle of the head's front, one unit a degree, and y point up. */
function useDegrees(context: CanvasRenderingContext2D, pixels: number, x: number, y: number) {
  context.scale(pixels, pixels);
  context.translate(x, y);
  context.scale(1, -1);
  context.lineCap = 'round';
  context.lineJoin = 'round';
}

function oval(
  context: CanvasRenderingContext2D,
  x: number,
  y: number,
  width: number,
  height: number,
  color: string | CanvasGradient,
  turn = 0,
) {
  context.fillStyle = color;
  context.beginPath();
  context.ellipse(x, y, width, height, turn, 0, Math.PI * 2);
  context.fill();
}

const mix = (a: string, b: string, amount: number) =>
  `#${new THREE.Color(a).lerp(new THREE.Color(b), amount).getHexString()}`;

/** The color for a line drawn on fur: ink, or a lighter shade of the fur where ink wouldn't show. */
function lineOn(fur: string) {
  const { r, g, b } = new THREE.Color(fur);
  return r * 0.2126 + g * 0.7152 + b * 0.0722 < 0.13 ? mix(fur, WHITE, 0.5) : INK;
}

/** Draws eyes, nose and mouth. */
function drawFace(face: Face, look: Look) {
  const { eyes, nose } = look;
  const { coat, light } = coatColors(look);
  const mask = look.pattern === 'points' ? COAT_PAINTS[look.mark].color : null;
  const { width, height } = FACE_AREA;
  return drawn(width * FACE_PIXELS, height * FACE_PIXELS, (context) => {
    useDegrees(context, FACE_PIXELS, width / 2, height / 2);
    context.strokeStyle = lineOn(mask ?? coat);

    const [eyeX, eyeY] = [31, -5];
    for (const side of [-1, 1]) {
      const x = side * eyeX;
      context.lineWidth = 2.6;
      context.beginPath();
      if (face === 'open') {
        oval(context, x, eyeY, 7.4, 9.6, INK);
        // The color glows up from below, as it does where light falls through an eye
        const glow = context.createLinearGradient(0, eyeY - 9, 0, eyeY + 4);
        glow.addColorStop(0, EYE_PAINTS[eyes].color);
        glow.addColorStop(1, INK);
        oval(context, x, eyeY - 0.8, 5.9, 7.6, glow);
        oval(context, x - 2.2, eyeY + 4.2, 2.9, 3.3, WHITE);
        oval(context, x + 2.6, eyeY - 4.4, 1.4, 1.6, WHITE);
      } else if (face === 'closed') {
        context.ellipse(x, eyeY, 7.4, 3.4, 0, Math.PI, Math.PI * 2);
        context.stroke();
      } else {
        context.ellipse(x, eyeY - 3, 7.4, 7.4, 0, 0, Math.PI);
        context.stroke();
      }
    }

    context.fillStyle = NOSE_PAINTS[nose].color;
    context.beginPath();
    context.moveTo(-3.8, -13.2);
    context.quadraticCurveTo(0, -11.6, 3.8, -13.2);
    context.quadraticCurveTo(2.2, -17, 0, -17);
    context.quadraticCurveTo(-2.2, -17, -3.8, -13.2);
    context.fill();

    context.strokeStyle = lineOn(mask ?? light);
    context.lineWidth = 2;
    if (face === 'joy') {
      context.beginPath();
      context.moveTo(-10.5, -20.5);
      context.quadraticCurveTo(0, -17.5, 10.5, -20.5);
      context.bezierCurveTo(10, -37, -10, -37, -10.5, -20.5);
      context.fillStyle = '#5b2430';
      context.fill();
      context.save();
      context.clip();
      oval(context, 0, -33, 8, 5.5, '#ec7f86');
      context.restore();
      context.stroke();
    } else {
      context.beginPath();
      context.moveTo(-9.5, -20);
      context.quadraticCurveTo(-5.2, -25.5, 0, -20.5);
      context.quadraticCurveTo(5.2, -25.5, 9.5, -20);
      context.moveTo(0, -17);
      context.lineTo(0, -20.5);
      context.stroke();
    }
  });
}

interface CoatColors {
  coat: string;
  /** Muzzle and belly. */
  light: string;
  paws: string;
  bands: string;
  spots: string;
  ears: string;
}

function coatColors({ coat: coatName, pattern, mark: markName }: Look): CoatColors {
  const coat = COAT_PAINTS[coatName].color;
  const mark = COAT_PAINTS[markName].color;
  const colors = { coat, light: mix(coat, WHITE, 0.82), paws: coat, bands: coat, spots: coat, ears: coat };
  switch (pattern) {
    case 'plain':
      return colors;
    case 'socks':
      return { ...colors, light: mark, paws: mark };
    case 'tabby':
      return { ...colors, bands: mark };
    case 'flame':
      return { ...colors, paws: mark };
    case 'patches':
      return { ...colors, spots: mark };
    case 'points':
      return { ...colors, light: coat, paws: mark, ears: mark };
  }
}

/** Draws the head's fur, all the way around, with the cheeks. */
function drawCoat(look: Look, colors: CoatColors) {
  const mark = COAT_PAINTS[look.mark].color;
  return drawn(360 * COAT_PIXELS, 180 * COAT_PIXELS, (context) => {
    useDegrees(context, COAT_PIXELS, 180, 90);
    context.fillStyle = colors.coat;
    context.fillRect(-180, -90, 360, 180);

    if (look.pattern === 'points') {
      // A mask that fades out into the coat
      const mask = context.createRadialGradient(0, 0, 12, 0, 0, 46);
      mask.addColorStop(0, mark);
      mask.addColorStop(0.62, mark);
      mask.addColorStop(1, colors.coat);
      context.save();
      context.translate(0, -14);
      context.scale(1, 0.78);
      context.fillStyle = mask;
      context.fillRect(-60, -60, 120, 120);
      context.restore();
    }
    if (look.pattern === 'patches') {
      oval(context, 38, 14, 25, 34, mark, 0.35);
      oval(context, -120, 20, 40, 30, mark, -0.3);
      oval(context, 150, -25, 32, 26, mark);
    }

    if (look.pattern !== 'points') {
      context.fillStyle = colors.light;
      // The lower half of the face, rising to a soft point between the eyes
      context.beginPath();
      context.moveTo(0, 6);
      context.bezierCurveTo(9, 2, 10, -10, 26, -15);
      context.bezierCurveTo(48, -21, 62, -26, 66, -44);
      context.bezierCurveTo(68, -70, 40, -90, 0, -90);
      context.bezierCurveTo(-40, -90, -68, -70, -66, -44);
      context.bezierCurveTo(-62, -26, -48, -21, -26, -15);
      context.bezierCurveTo(-10, -10, -9, 2, 0, 6);
      context.fill();
    }

    if (look.pattern === 'tabby') {
      context.fillStyle = mark;
      const stripe = (x: number, y: number, width: number, length: number, turn: number) => {
        context.save();
        context.translate(x, y);
        context.rotate(turn);
        context.beginPath();
        context.moveTo(-width, length / 2);
        context.bezierCurveTo(-width, 0, -width * 0.7, -length / 2, 0, -length / 2);
        context.bezierCurveTo(width * 0.7, -length / 2, width, 0, width, length / 2);
        context.fill();
        context.restore();
      };
      stripe(0, 43, 4, 34, 0);
      for (const side of [-1, 1]) {
        stripe(side * 14, 44, 3.4, 25, side * -0.1);
        stripe(side * 76, -4, 3.6, 28, side * -1.5);
        stripe(side * 80, -19, 3.2, 24, side * -1.4);
        for (const [x, y, length] of [
          [128, 34, 26],
          [134, 14, 21],
          [130, -6, 24],
        ] as const) {
          oval(context, side * x, y, length, 4.5, mark, side * -0.12);
        }
      }
    }
    if (look.pattern === 'flame') {
      const flame = (size: number, y: number, color: string) => {
        context.save();
        context.translate(0, y);
        context.scale(size, size);
        context.fillStyle = color;
        context.beginPath();
        context.moveTo(2, 21);
        context.bezierCurveTo(4, 9, 15, 5, 13, -8);
        context.bezierCurveTo(11, -20, -11, -20, -13, -8);
        context.bezierCurveTo(-14, 0, -7, 2, -7, 9);
        context.bezierCurveTo(-3, 8, 1, 13, 2, 21);
        context.fill();
        context.restore();
      };
      flame(1, 36, mark);
      flame(0.5, 30, colors.light);
    }

    for (const side of [-1, 1]) {
      const [x, y] = [side * 50, -21];
      if (look.cheeks !== 'none') oval(context, x, y, 9.5, 6, 'rgb(238 105 105 / 0.42)');
      if (look.cheeks === 'freckles') {
        for (const [dx, dy] of [
          [-5, 1.5],
          [0, -2],
          [4.5, 2],
        ] as const) {
          oval(context, x + side * dx, y + dy, 1.15, 1.25, 'rgb(110 50 45 / 0.75)');
        }
      }
      if (look.cheeks === 'whiskers') {
        context.strokeStyle = INK;
        context.lineWidth = 1.7;
        context.beginPath();
        for (const dy of [3.6, -3.6]) {
          context.moveTo(x - side * 1, y + dy * 0.7);
          context.lineTo(x + side * 13, y + dy * 1.6);
        }
        context.stroke();
      }
    }
  });
}

/** Everything that colors one cat. */
export class CatPaint {
  readonly head = toon({});
  readonly body = toon({});
  readonly cloth = toon({});
  readonly bell = toon({ color: '#f4c542' });
  private uniforms = {
    coatMap: { value: null as THREE.Texture | null },
    faceMap: { value: null as THREE.Texture | null },
    coat: { value: new THREE.Color() },
    light: { value: new THREE.Color() },
    paws: { value: new THREE.Color() },
    bands: { value: new THREE.Color() },
    spots: { value: new THREE.Color() },
    leftEar: { value: new THREE.Color() },
    rightEar: { value: new THREE.Color() },
    clothMark: { value: new THREE.Color() },
    clothPattern: { value: 0 },
  };
  private faces = new Map<Face, THREE.Texture>();
  private look: Look | null = null;

  constructor() {
    this.head.onBeforeCompile = (shader) => this.paintHead(shader);
    this.head.customProgramCacheKey = () => 'cat-head';
    this.body.onBeforeCompile = (shader) => this.paintBody(shader);
    this.body.customProgramCacheKey = () => 'cat-body';
    this.cloth.onBeforeCompile = (shader) => this.paintCloth(shader);
    this.cloth.customProgramCacheKey = () => 'cat-cloth';
  }

  setLook(look: Look) {
    const colors = coatColors(look);
    const { uniforms } = this;
    uniforms.coat.value.set(colors.coat);
    uniforms.light.value.set(colors.light);
    uniforms.paws.value.set(colors.paws);
    uniforms.bands.value.set(colors.bands);
    uniforms.spots.value.set(colors.spots);
    uniforms.leftEar.value.set(look.pattern === 'patches' ? colors.spots : colors.ears);
    uniforms.rightEar.value.set(colors.ears);
    uniforms.coatMap.value?.dispose();
    uniforms.coatMap.value = drawCoat(look, colors);
    const cloth = CLOTH_PAINTS[look.neckColor].color;
    this.cloth.color.set(cloth);
    // Light on every color but the lightest
    uniforms.clothMark.value.set(look.neckColor === 'chalk' ? CLOTH_PAINTS.coal.color : mix(cloth, WHITE, 0.85));
    uniforms.clothPattern.value = CLOTH_PATTERNS.indexOf(look.neckPattern);
    this.clearFaces();
    this.look = look;
  }

  setFace(face: Face) {
    if (!this.look) return;
    let texture = this.faces.get(face);
    if (!texture) this.faces.set(face, (texture = drawFace(face, this.look)));
    this.uniforms.faceMap.value = texture;
  }

  dispose() {
    this.uniforms.coatMap.value?.dispose();
    this.clearFaces();
    for (const material of [this.head, this.body, this.cloth, this.bell]) material.dispose();
  }

  private clearFaces() {
    for (const texture of this.faces.values()) texture.dispose();
    this.faces.clear();
  }

  /** Wraps the fur around the head by direction from its middle, and lays the face over its front. */
  private paintHead(shader: THREE.WebGLProgramParametersWithUniforms) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute vec2 zones;\nvarying vec2 ear;\nvarying vec3 spot;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\near = zones;\nspot = position;');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        uniform sampler2D coatMap;
        uniform sampler2D faceMap;
        uniform vec3 leftEar;
        uniform vec3 rightEar;
        varying vec2 ear;
        varying vec3 spot;`,
      )
      .replace(
        '#include <color_fragment>',
        `vec3 look = normalize(spot);
        vec2 angles = degrees(vec2(atan(look.x, look.z), asin(clamp(look.y, -1.0, 1.0))));
        vec2 around = angles / vec2(360.0, 180.0) + 0.5;
        // At the back the angle jumps from one end of the picture to the other, which isn't a real step
        vec2 dx = dFdx(around);
        vec2 dy = dFdy(around);
        dx.x -= round(dx.x);
        dy.x -= round(dy.x);
        vec3 fur = textureGrad(coatMap, around, dx, dy).rgb;
        fur = mix(fur, spot.x > 0.0 ? leftEar : rightEar, below(0.0, ear.y));

        vec2 front = angles / vec2(${FACE_AREA.width.toFixed(1)}, ${FACE_AREA.height.toFixed(1)}) + 0.5;
        vec4 face = texture2D(faceMap, front);
        vec2 within = step(abs(front - 0.5), vec2(0.49));
        fur = mix(fur, face.rgb, face.a * within.x * within.y);

        diffuseColor.rgb = mix(fur, vec3(0.86, 0.38, 0.38), below(0.0, ear.x));`,
      )
      .replace('#include <opaque_fragment>', SOFTER);
  }

  private paintCloth(shader: THREE.WebGLProgramParametersWithUniforms) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 spot;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nspot = position;');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        uniform vec3 clothMark;
        uniform float clothPattern;
        varying vec3 spot;`,
      )
      .replace(
        '#include <color_fragment>',
        `// Laid out flat: metres around the neck, and up
        vec2 sheet = vec2(atan(spot.x, spot.z) * 0.15, spot.y);
        float stripe = abs(mod(sheet.x * 0.8 + sheet.y, 0.052) - 0.026) - 0.009;
        vec2 cell = mod(vec2(sheet.x + sheet.y, sheet.x - sheet.y), 0.044) - 0.022;
        float marked = clothPattern > 1.5 ? length(cell) - 0.0095 : clothPattern > 0.5 ? stripe : 1.0;
        diffuseColor.rgb = mix(diffuseColor.rgb, clothMark, below(0.0, marked));`,
      )
      .replace('#include <opaque_fragment>', RIM);
  }

  private paintBody(shader: THREE.WebGLProgramParametersWithUniforms) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute vec4 zones;\nvarying vec4 zone;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nzone = zones;');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        uniform vec3 coat;
        uniform vec3 light;
        uniform vec3 paws;
        uniform vec3 bands;
        uniform vec3 spots;
        varying vec4 zone;`,
      )
      .replace(
        '#include <color_fragment>',
        `vec3 fur = mix(coat, spots, below(0.0, zone.w));
        fur = mix(fur, bands, below(0.0, zone.z));
        fur = mix(fur, light, below(0.0, zone.x));
        diffuseColor.rgb = mix(fur, paws, below(0.0, zone.y));`,
      )
      .replace('#include <opaque_fragment>', RIM);
  }
}

/** 1 where a value is below an edge, softened by a pixel. */
const EDGE = `float below(float edge, float value) {
  float soft = max(fwidth(value), 1e-5);
  return 1.0 - smoothstep(edge - soft, edge + soft, value);
}`;

/** The sun would burn out the lighter colors. */
const SOFTER = `outgoingLight *= 0.9;
  #include <opaque_fragment>`;

/** That, and a thin line of light along the top of the shape, inside the drawn outline. */
const RIM = `float rim = 1.0 - max(dot(normalize(vViewPosition), normal), 0.0);
  outgoingLight += diffuseColor.rgb * smoothstep(0.62, 0.68, rim) * smoothstep(0.1, 0.5, normal.y) * 0.22;
  ${SOFTER}`;
