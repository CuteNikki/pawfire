import * as THREE from 'three';

import { CLOTH_PATTERNS, type Look } from '@campfire/shared';

import { ARM_LENGTH, BELL_MIDDLE, NECK_HEIGHT } from './cat-shapes';
import { CLOTH_PAINTS, COAT_PAINTS, EYE_PAINTS, NOSE_PAINTS } from './looks';
import { drawn, EDGE, RIM, SOFTER, softToon } from './toon';
import { hatEdge } from './wardrobe';

const INK = '#33242e';
const WHITE = '#fffaf2';
const MOUTH = '#b5485a';
const TONGUE = '#ff9a9e';

/** `left` and `right` look that way, and `winkLeft` winks with that eye, all from the cat's side. */
export type EyesShape =
  | 'open'
  | 'wide'
  | 'scared'
  | 'left'
  | 'right'
  | 'up'
  | 'sleepy'
  | 'closed'
  | 'cozy'
  | 'happy'
  | 'wink'
  | 'winkLeft'
  | 'squeezed'
  | 'teary'
  | 'stars';
export type MouthShape = 'smile' | 'grin' | 'laugh' | 'blep' | 'pout' | 'oh' | 'yawn' | 'talk' | 'ouch' | 'wail';

/** The parts of the head the eyes and the mouth are drawn on, in degrees around their middle. */
const EYES_AREA = { width: 104, height: 36, y: -8 };
const MOUTH_AREA = { width: 44, height: 34, y: -24 };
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

/** How different the inside of the ears has to be from the fur around it, out of 1. */
const APART = 0.34;

/** The color for the inside of the ears: darker where it would blend in with the fur, or lighter if that is dark. */
function insideEar(color: string, fur: string) {
  const [a, b] = [new THREE.Color(color), new THREE.Color(fur)].map((c) => c.convertLinearToSRGB()) as [
    THREE.Color,
    THREE.Color,
  ];
  const difference = Math.hypot(a.r - b.r, a.g - b.g, a.b - b.b);
  const away = b.r + b.g + b.b < 1 ? WHITE : '#7a2530';
  return mix(color, away, Math.max(0, 1 - difference / APART) * 0.4);
}

/** The color for a line drawn on fur: ink, or a lighter shade of the fur where ink wouldn't show. */
function lineOn(fur: string) {
  const { r, g, b } = new THREE.Color(fur);
  return r * 0.2126 + g * 0.7152 + b * 0.0722 < 0.13 ? mix(fur, WHITE, 0.5) : INK;
}

function drawOn(area: typeof EYES_AREA, draw: (context: CanvasRenderingContext2D) => void) {
  return drawn(area.width * FACE_PIXELS, area.height * FACE_PIXELS, (context) => {
    useDegrees(context, FACE_PIXELS, area.width / 2, area.height / 2 + area.y);
    draw(context);
  });
}

const EYE = { x: 30, y: -8, width: 8.2, height: 10.4 };
/** How far the eyes move to look aside. */
const GLANCE = 3.4;

function drawEyes(shape: EyesShape, color: string, line: string) {
  return drawOn(EYES_AREA, (context) => {
    context.strokeStyle = line;
    context.lineWidth = 2.7;

    /** A shine with four points. */
    const sparkle = (x: number, y: number, size: number) => {
      context.fillStyle = WHITE;
      context.beginPath();
      context.moveTo(x, y + size);
      for (const [dx, dy] of [
        [1, 0],
        [0, -1],
        [-1, 0],
        [0, 1],
      ] as const) {
        context.quadraticCurveTo(x, y, x + dx * size, y + dy * size);
      }
      context.fill();
    };
    const openEye = (x: number, size: number, sparkling = false) => {
      const [width, height] = [EYE.width * size, EYE.height * size];
      oval(context, x, EYE.y, width, height, INK);
      // The color glows up from below, as it does where light falls through an eye
      const glow = context.createLinearGradient(0, EYE.y - height, 0, EYE.y + height * 0.35);
      glow.addColorStop(0, mix(color, WHITE, 0.25));
      glow.addColorStop(0.45, color);
      glow.addColorStop(1, INK);
      oval(context, x, EYE.y - 0.8, width - 1.5, height - 2, glow);
      // A big shine, a small one across from it and a tiny one, the same way round in both eyes
      if (sparkling) {
        sparkle(x - width * 0.12, EYE.y + height * 0.22, width * 0.78);
        sparkle(x + width * 0.42, EYE.y - height * 0.46, width * 0.36);
        return;
      }
      oval(context, x - width * 0.28, EYE.y + height * 0.42, width * 0.42, height * 0.36, WHITE, 0.3);
      oval(context, x + width * 0.38, EYE.y - height * 0.42, width * 0.2, height * 0.17, WHITE);
      oval(context, x + width * 0.42, EYE.y + height * 0.2, width * 0.1, height * 0.08, WHITE);
    };
    /** Half open, under a heavy lid. */
    const sleepyEye = (x: number, side: number) => {
      // It hangs down on the outside, as the other way around looks angry
      const [inner, outer] = [x - side * (EYE.width + 0.4), x + side * (EYE.width + 0.8)];
      const lid = () => {
        context.moveTo(inner, EYE.y + 1);
        context.quadraticCurveTo(x, EYE.y + 7.5, outer, EYE.y - 3);
      };
      context.save();
      context.beginPath();
      lid();
      context.lineTo(outer, EYE.y - 14);
      context.lineTo(inner, EYE.y - 14);
      context.clip();
      openEye(x, 1);
      context.restore();
      context.beginPath();
      lid();
      context.stroke();
    };
    const arc = (x: number, y: number, height: number, up: boolean) => {
      context.beginPath();
      if (up) context.ellipse(x, y, 7.6, height, 0, 0, Math.PI);
      else context.ellipse(x, y, 7.6, height, 0, Math.PI, Math.PI * 2);
      context.stroke();
    };
    for (const side of [-1, 1]) {
      const x = side * EYE.x;
      switch (shape) {
        case 'open':
          openEye(x, 1);
          break;
        case 'wide':
          openEye(x, 1.13);
          break;
        case 'scared': {
          // Wide open, under brows that go up in the middle
          openEye(x, 1.1);
          context.beginPath();
          context.moveTo(x - side * 8, EYE.y + 15.6);
          context.quadraticCurveTo(x, EYE.y + 14.2, x + side * 8.5, EYE.y + 9.6);
          context.stroke();
          break;
        }
        case 'left':
          openEye(x + GLANCE, 1);
          break;
        case 'right':
          openEye(x - GLANCE, 1);
          break;
        case 'up':
          context.save();
          context.translate(0, GLANCE);
          openEye(x, 1);
          context.restore();
          break;
        case 'sleepy':
          sleepyEye(x, side);
          break;
        case 'closed':
          arc(x, EYE.y, 3.2, false);
          break;
        case 'cozy':
          arc(x, EYE.y + 1, 5, false);
          break;
        case 'happy':
          arc(x, EYE.y - 3.5, 8, true);
          break;
        case 'wink':
        case 'winkLeft':
          if (side === (shape === 'wink' ? 1 : -1)) openEye(x, 1);
          else arc(x, EYE.y - 3.5, 7.5, true);
          break;
        case 'stars':
          openEye(x, 1.13, true);
          break;
        case 'teary': {
          openEye(x, 1.1);
          // Wet all along the bottom, with a tear about to fall
          oval(context, x, EYE.y - 8.6, 6.4, 2.6, '#d4f1ff');
          oval(context, x + side * 6.2, EYE.y - 9.6, 2.5, 3.4, '#bfe8ff');
          oval(context, x + side * 5.6, EYE.y - 8.8, 0.9, 1.1, WHITE);
          break;
        }
        case 'squeezed':
          context.beginPath();
          context.moveTo(x + side * 6, EYE.y + 6);
          context.lineTo(x - side * 5.5, EYE.y);
          context.lineTo(x + side * 6, EYE.y - 6);
          context.stroke();
      }
    }
  });
}

function drawMouth(shape: MouthShape, nose: string, line: string) {
  return drawOn(MOUTH_AREA, (context) => {
    context.strokeStyle = line;
    context.lineWidth = 2;

    /** The cat's smile, `size` times as wide as usual. */
    const lips = (size = 1) => {
      context.beginPath();
      context.moveTo(-8.4 * size, -17.6);
      context.quadraticCurveTo(-4.8 * size, -23, 0, -18.4);
      context.quadraticCurveTo(4.8 * size, -23, 8.4 * size, -17.6);
      context.stroke();
    };
    /** Colors an open mouth, with a tongue lying in the bottom of it. */
    const fillMouth = (shape: Path2D, bottom: number, width: number, height: number) => {
      context.fillStyle = MOUTH;
      context.fill(shape);
      context.save();
      context.clip(shape);
      oval(context, 0, bottom, width, height, TONGUE);
      context.restore();
      context.lineWidth = 1.6;
      context.stroke(shape);
      context.lineWidth = 2;
    };
    /** The smile, with a mouth open under the middle of it, as deep as given. */
    const opened = (size: number, depth: number) => {
      const [side, top] = [4.5 * size, -20.5];
      const shape = new Path2D();
      shape.moveTo(-side, top);
      shape.quadraticCurveTo(-2.4 * size, -20.7, 0, -18.4);
      shape.quadraticCurveTo(2.4 * size, -20.7, side, top);
      shape.bezierCurveTo(side, top - depth * 1.33, -side, top - depth * 1.33, -side, top);
      fillMouth(shape, top - depth, side * 0.8, depth * 0.5);
      lips(size);
    };
    const roundMouth = (width: number, height: number) => {
      const shape = new Path2D();
      shape.ellipse(0, -18.4 - height, width, height, 0, 0, Math.PI * 2);
      fillMouth(shape, -18.4 - height * 2, width * 0.8, height * 0.7);
    };

    switch (shape) {
      case 'ouch':
        // Lips pressed together, trembling
        context.beginPath();
        context.moveTo(-7.5, -22.4);
        for (let i = 0; i < 5; i++) {
          const x = -7.5 + i * 3;
          context.quadraticCurveTo(x + 1.5, i % 2 ? -25.2 : -18.4, x + 3, i === 4 ? -22.4 : -21.8);
        }
        context.stroke();
        break;
      case 'wail': {
        // Wide open, with corners that hang down and a lip that trembles
        const shape = new Path2D();
        shape.moveTo(-7.6, -26.4);
        shape.bezierCurveTo(-6.4, -17.4, 6.4, -17.4, 7.6, -26.4);
        shape.quadraticCurveTo(5.4, -29.2, 3.6, -26.8);
        shape.quadraticCurveTo(1.8, -24.6, 0, -26.8);
        shape.quadraticCurveTo(-1.8, -29.2, -3.6, -26.8);
        shape.quadraticCurveTo(-5.4, -24.6, -7.6, -26.4);
        fillMouth(shape, -28.4, 5, 3.4);
        break;
      }
      case 'smile':
        lips();
        break;
      case 'grin':
        opened(1, 6);
        break;
      case 'laugh':
        opened(1.3, 9.5);
        break;
      case 'talk':
        opened(0.9, 4);
        break;
      case 'oh':
        roundMouth(2.3, 2.7);
        break;
      case 'yawn':
        roundMouth(4.4, 5.4);
        break;
      case 'pout':
        context.beginPath();
        context.moveTo(-4.2, -22);
        context.quadraticCurveTo(0, -17.6, 4.2, -22);
        context.stroke();
        break;
      case 'blep': {
        context.fillStyle = TONGUE;
        context.beginPath();
        context.moveTo(-0.4, -19);
        context.lineTo(5.6, -20.4);
        context.bezierCurveTo(6, -28.5, 0, -28.5, -0.4, -19);
        context.fill();
        context.lineWidth = 1.5;
        context.stroke();
        context.lineWidth = 2;
        lips();
      }
    }

    context.beginPath();
    context.moveTo(0, -15);
    context.lineTo(0, -18.4);
    context.stroke();
    context.fillStyle = nose;
    context.beginPath();
    context.moveTo(-3.7, -11.8);
    context.quadraticCurveTo(0, -10.2, 3.7, -11.8);
    context.quadraticCurveTo(2.4, -15.6, 0, -15.8);
    context.quadraticCurveTo(-2.4, -15.6, -3.7, -11.8);
    context.fill();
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
        context.bezierCurveTo(width, length / 2 + width, -width, length / 2 + width, -width, length / 2);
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
      const [x, y] = [side * 49, -23];
      if (look.cheeks !== 'none') oval(context, x, y, 9, 5.4, 'rgb(240 105 110 / 0.45)');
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
  readonly head = softToon({});
  readonly body = softToon({});
  readonly arm = softToon({});
  readonly cloth = softToon({});
  readonly bell = softToon({ color: '#f7bd35' });
  private uniforms = {
    coatMap: { value: null as THREE.Texture | null },
    eyesMap: { value: null as THREE.Texture | null },
    mouthMap: { value: null as THREE.Texture | null },
    coat: { value: new THREE.Color() },
    light: { value: new THREE.Color() },
    paws: { value: new THREE.Color() },
    beans: { value: new THREE.Color() },
    innerEar: { value: new THREE.Color() },
    bands: { value: new THREE.Color() },
    spots: { value: new THREE.Color() },
    leftEar: { value: new THREE.Color() },
    rightEar: { value: new THREE.Color() },
    /** See `hatEdge`. */
    hatLine: { value: new THREE.Vector2() },
    clothMark: { value: new THREE.Color() },
    clothPattern: { value: 0 },
    spotted: { value: false },
  };
  private features = new Map<EyesShape | MouthShape, THREE.Texture>();
  private look: Look | null = null;

  constructor() {
    this.head.onBeforeCompile = (shader) => this.paintHead(shader);
    this.head.customProgramCacheKey = () => 'cat-head';
    this.body.onBeforeCompile = (shader) => this.paintBody(shader);
    this.body.customProgramCacheKey = () => 'cat-body';
    this.arm.onBeforeCompile = (shader) => this.paintArm(shader);
    this.arm.customProgramCacheKey = () => 'cat-arm';
    this.cloth.onBeforeCompile = (shader) => this.paintCloth(shader);
    this.cloth.customProgramCacheKey = () => 'cat-cloth';
    this.bell.onBeforeCompile = (shader) => this.paintBell(shader);
    this.bell.customProgramCacheKey = () => 'cat-bell';
  }

  setLook(look: Look) {
    const colors = coatColors(look);
    const { uniforms } = this;
    uniforms.coat.value.set(colors.coat);
    uniforms.light.value.set(colors.light);
    uniforms.paws.value.set(colors.paws);
    const soft = NOSE_PAINTS[look.beans].color;
    uniforms.beans.value.set(soft);
    uniforms.innerEar.value.set(insideEar(soft, colors.ears));
    uniforms.bands.value.set(colors.bands);
    uniforms.spots.value.set(colors.spots);
    uniforms.spotted.value = look.pattern === 'patches';
    uniforms.leftEar.value.set(look.pattern === 'patches' ? colors.spots : colors.ears);
    uniforms.rightEar.value.set(colors.ears);
    uniforms.hatLine.value.set(...hatEdge(look.hat));
    uniforms.coatMap.value?.dispose();
    uniforms.coatMap.value = drawCoat(look, colors);
    this.cloth.color.set(CLOTH_PAINTS[look.neckColor].color);
    uniforms.clothMark.value.set(CLOTH_PAINTS[look.neckMark].color);
    uniforms.clothPattern.value = CLOTH_PATTERNS.indexOf(look.neckPattern);
    this.clearFeatures();
    this.look = look;
  }

  setFace(eyes: EyesShape, mouth: MouthShape) {
    const { look, uniforms } = this;
    if (!look) return;
    const { coat, light } = coatColors(look);
    const mask = look.pattern === 'points' ? COAT_PAINTS[look.mark].color : null;
    uniforms.eyesMap.value = this.feature(eyes, () =>
      drawEyes(eyes, EYE_PAINTS[look.eyes].color, lineOn(mask ?? coat)),
    );
    uniforms.mouthMap.value = this.feature(mouth, () =>
      drawMouth(mouth, NOSE_PAINTS[look.nose].color, lineOn(mask ?? light)),
    );
  }

  dispose() {
    this.uniforms.coatMap.value?.dispose();
    this.clearFeatures();
    for (const material of [this.head, this.body, this.arm, this.cloth, this.bell]) material.dispose();
  }

  /** Draws every expression once, when it's first needed. */
  private feature(shape: EyesShape | MouthShape, draw: () => THREE.Texture) {
    let texture = this.features.get(shape);
    if (!texture) this.features.set(shape, (texture = draw()));
    return texture;
  }

  private clearFeatures() {
    for (const texture of this.features.values()) texture.dispose();
    this.features.clear();
  }

  /** Wraps the fur around the head by direction from its middle, and lays the face over its front. */
  private paintHead(shader: THREE.WebGLProgramParametersWithUniforms) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        '#include <common>\nattribute vec2 zones;\nvarying vec2 ear;\nvarying vec3 spot;\nvarying vec3 egg;',
      )
      .replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\near = zones;\nspot = position;\negg = normalMatrix * (position / vec3(0.13, 0.09, 0.09));',
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        uniform sampler2D coatMap;
        uniform sampler2D eyesMap;
        uniform sampler2D mouthMap;
        uniform vec3 leftEar;
        uniform vec3 rightEar;
        uniform vec3 innerEar;
        uniform vec2 hatLine;
        varying vec2 ear;
        varying vec3 spot;
        varying vec3 egg;

        // Lays a picture over the fur. Its middle is at 0, 0 and its edges are half a unit away.
        vec3 lay(vec3 fur, sampler2D picture, vec2 at) {
          vec4 color = texture2D(picture, at + 0.5);
          vec2 within = step(abs(at), vec2(0.49));
          return mix(fur, color.rgb, color.a * within.x * within.y);
        }`,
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

        fur = lay(fur, eyesMap, (angles - vec2(0.0, ${EYES_AREA.y.toFixed(1)})) / vec2(${EYES_AREA.width.toFixed(1)}, ${EYES_AREA.height.toFixed(1)}));
        fur = lay(fur, mouthMap, (angles - vec2(0.0, ${MOUTH_AREA.y.toFixed(1)})) / vec2(${MOUTH_AREA.width.toFixed(1)}, ${MOUTH_AREA.height.toFixed(1)}));

        // Only out of the top of a hat
        float inner = below(0.0, ear.x) * step(hatLine.x + spot.z * hatLine.y, spot.y);
        diffuseColor.rgb = mix(fur, innerEar, inner);`,
      )
      // Lit as if it were an egg: the muzzle and the ears would bend the edge of the shade into odd shapes
      .replace('#include <normal_fragment_maps>', 'normal = normalize(egg);')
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
        diffuseColor.rgb = mix(diffuseColor.rgb, clothMark, below(0.0, marked));
        // Under the chin
        toonShade = below(${(NECK_HEIGHT + 0.004).toFixed(4)}, spot.y);`,
      )
      .replace('#include <opaque_fragment>', RIM);
  }

  /**
   * Colors a part of the body by where a spot was when it was sculpted, so the pattern bends along with it.
   * `zones` is the shader code that works out how far `p` is from the light, paws, bands and spots.
   */
  private paintFur(shader: THREE.WebGLProgramParametersWithUniforms, zones: string) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float side;\nvarying vec4 spot;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nspot = vec4(position, side);');
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        ${EDGE}
        uniform vec3 coat;
        uniform vec3 light;
        uniform vec3 paws;
        uniform vec3 beans;
        uniform vec3 bands;
        uniform vec3 spots;
        uniform bool spotted;
        varying vec4 spot;

        float ball(vec3 p, vec3 middle, vec3 size) {
          vec3 q = (p - middle) / size;
          return length(q) * (length(q) - 1.0) / max(length(q / size), 1e-4);
        }
        float melt(float a, float b, float k) {
          float near = max(k - abs(a - b), 0.0) / k;
          return min(a, b) - near * near * k * 0.25;
        }
        float oval(vec2 at, vec2 size) {
          return (length(at / size) - 1.0) * min(size.x, size.y);
        }
        // How far a spot is from the soft parts under a paw: a pad, and three toes further up
        float toPaw(vec2 at) {
          at.x = abs(at.x);
          float pad = melt(oval(at - vec2(0.0, -0.012), vec2(0.024, 0.02)), oval(at - vec2(0.015, -0.023), vec2(0.017, 0.014)), 0.012);
          float toes = min(oval(at - vec2(0.0, 0.034), vec2(0.0125, 0.0155)), oval(at - vec2(0.033, 0.021), vec2(0.0115, 0.0145)));
          return min(pad, toes);
        }`,
      )
      .replace(
        '#include <color_fragment>',
        `vec3 p = spot.xyz;
        float toLight = 1.0;
        float toPaws = 1.0;
        float toBands = 1.0;
        float toSpots = 1.0;
        float toBeans = 1.0;
        // Whether a spot is on the side of the paw that has them
        bool under = false;
        ${zones}
        vec3 fur = mix(coat, bands, below(0.0, toBands));
        fur = mix(fur, paws, below(0.0, toPaws));
        if (spotted) fur = mix(fur, spots, below(0.0, toSpots));
        fur = mix(fur, light, below(0.0, toLight));
        diffuseColor.rgb = mix(fur, beans, under ? below(0.0, toBeans) : 0.0);`,
      )
      .replace('#include <opaque_fragment>', RIM);
  }

  private paintBody(shader: THREE.WebGLProgramParametersWithUniforms) {
    this.paintFur(
      shader,
      `// The belly, up to the chin
      toLight = melt(
        ball(p, vec3(0.0, 0.25, 0.17), vec3(0.125, 0.15, 0.1)),
        ball(p, vec3(0.0, 0.42, 0.14), vec3(0.085, 0.13, 0.08)), 0.08);
      // Shade under the chin, where the coat goes on without the belly
      toonShade = p.z < -0.2 ? 1.0 : below(${(NECK_HEIGHT - 0.055).toFixed(4)} + p.x * p.x * 1.2, p.y);
      toLight = max(toLight, p.y - ${NECK_HEIGHT.toFixed(4)});
      // Feet and the tip of the tail
      toPaws = p.z < -0.3 ? 0.4 - p.y : p.y - 0.1;
      under = p.y < 0.077;
      toBeans = toPaw(vec2(abs(p.x) - 0.105, p.z - 0.032) / 1.2);
      // Three strokes across the back that end in a point, and rings around the tail
      float curve = p.y - abs(p.x) * 0.3;
      float back = min(min(abs(curve - 0.2), abs(curve - 0.28)), abs(curve - 0.36));
      back -= 0.019 * smoothstep(0.0, -0.1, p.z) - 0.003;
      toBands = p.z < -0.2 ? abs(mod(p.y - p.z * 0.8, 0.1) - 0.05) - 0.016 : back;
      toSpots = min(
        min(ball(p, vec3(0.14, 0.33, -0.1), vec3(0.12, 0.12, 0.13)), ball(p, vec3(-0.13, 0.15, 0.03), vec3(0.11, 0.12, 0.15))),
        ball(p, vec3(0.0, 0.3, -0.42), vec3(0.12, 0.1, 0.12)));`,
    );
  }

  private paintArm(shader: THREE.WebGLProgramParametersWithUniforms) {
    this.paintFur(
      shader,
      `float outward = p.x * spot.w;
      toPaws = p.y + ${(ARM_LENGTH * 0.72).toFixed(4)};
      toBands = min(abs(p.y + 0.07), abs(p.y + 0.115)) - (0.0155 * smoothstep(-0.06, 0.05, outward) - 0.003);
      // On the palm, which faces ahead and down, with the toes towards the tip
      vec3 q = p - vec3(0.0, ${(-ARM_LENGTH).toFixed(4)}, 0.006);
      under = dot(q, vec3(0.0, -0.45, 0.893)) > 0.0;
      toBeans = toPaw(vec2(q.x, dot(q, vec3(0.0, -0.893, -0.45))));
      // One arm only
      toSpots = spot.w > 0.0 ? ball(p, vec3(0.03, -0.17, 0.0), vec3(0.1, 0.075, 0.1)) : 1.0;`,
    );
  }

  /** A seam, a slit that ends in a round hole, and a shine. */
  private paintBell(shader: THREE.WebGLProgramParametersWithUniforms) {
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 spot;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nspot = position;');
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', `#include <common>\n${EDGE}\nvarying vec3 spot;`)
      .replace(
        '#include <color_fragment>',
        `vec3 p = spot - ${glsl(BELL_MIDDLE)};
        float hole = min(length(p.xy - vec2(0.0, -0.02)) - 0.009, max(abs(p.x) - 0.0035, p.y + 0.02));
        diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.16, 0.06, 0.03), p.z > 0.0 ? below(0.0, hole) : 0.0);
        // The seam between its two halves
        float seam = abs(p.y - 0.004) - 0.0028;
        diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.62, 0.3, 0.05), below(0.0, seam));
        float shine = length((p.xy - vec2(-0.019, 0.026)) * vec2(1.0, 1.5)) - 0.0085;
        diffuseColor.rgb = mix(diffuseColor.rgb, vec3(1.0, 0.95, 0.75), p.z > 0.0 ? below(0.0, shine) : 0.0);`,
      );
  }
}

const glsl = (vector: readonly number[]) => `vec3(${vector.map((value) => value.toFixed(5)).join(', ')})`;
