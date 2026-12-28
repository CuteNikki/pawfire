import * as THREE from 'three';

import { CLOTH_PATTERNS, type Look, type Mouth, type Species, type Whiskers } from '@campfire/shared';

import { ARM_LENGTH, BELL_MIDDLE, earsAside, NECK_HEIGHT, tailOf } from './cat-shapes';
import { BLUSH_PAINTS, CLOTH_PAINTS, COAT_PAINTS, EYE_PAINTS, NOSE_PAINTS } from './looks';
import { drawn, EDGE, RIM, SOFTER, softToon } from './toon';
import { hatEdge } from './wardrobe';

const INK = '#33242e';
const WHITE = '#fffaf2';
const MOUTH = '#b5485a';
const TONGUE = '#ff9a9e';
/** What a monkey's face is like, without its fur. */
const SKIN = '#ffd9b3';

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
const EYES_AREA = { width: 104, height: 40, y: -6 };
const MOUTH_AREA = { width: 44, height: 34, y: -24 };
const FACE_PIXELS = 9;
const COAT_PIXELS = 4;
/** How many expressions of one character are kept at once, as each is a picture of its own. */
const MOST_FEATURES = 8;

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

function drawOn(area: typeof EYES_AREA, fineness: number, draw: (context: CanvasRenderingContext2D) => void) {
  const pixels = FACE_PIXELS * fineness;
  return drawn(area.width * pixels, area.height * pixels, (context) => {
    useDegrees(context, pixels, area.width / 2, area.height / 2 + area.y);
    draw(context);
  });
}

const EYE = { x: 30, y: -8, width: 8.2, height: 10.4 };
/** How much higher or lower than usual the brows are, in degrees. */
const BROW_LIFTS: Partial<Record<EyesShape, number>> = {
  wide: 1.6,
  stars: 1.6,
  up: 2,
  squeezed: -3,
  closed: -2,
  cozy: -1.5,
  sleepy: -1,
};
/** How far the eyes move to look aside. */
const GLANCE = 3.4;

type EyeLook = Pick<Look, 'eyes' | 'otherEye' | 'eyeShape' | 'lashes' | 'brows'>;

function drawEyes(
  shape: EyesShape,
  { eyes, otherEye, eyeShape, lashes, brows }: EyeLook,
  line: string,
  fineness: number,
) {
  return drawOn(EYES_AREA, fineness, (context) => {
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
    /** A round eye with its shine, as most shapes have it. */
    const roundEye = (x: number, size: number, sparkling: boolean) => {
      const color = EYE_PAINTS[x > 0 ? otherEye : eyes].color;
      const [width, height] = [EYE.width * size, EYE.height * size];
      if (eyeShape === 'button') {
        oval(context, x, EYE.y, width * 0.74, height * 0.72, mix(color, INK, 0.6));
        oval(context, x - width * 0.2, EYE.y + height * 0.28, width * 0.28, height * 0.22, WHITE, 0.3);
        return;
      }
      oval(context, x, EYE.y, width, height, INK);
      // The color glows up from below, as it does where light falls through an eye
      const glow = context.createLinearGradient(0, EYE.y - height, 0, EYE.y + height * 0.35);
      glow.addColorStop(0, mix(color, WHITE, 0.25));
      glow.addColorStop(0.45, color);
      glow.addColorStop(1, eyeShape === 'slit' ? mix(color, INK, 0.25) : INK);
      if (eyeShape === 'slit') {
        // All color, with a narrow pupil
        oval(context, x, EYE.y - 0.3, width - 1.4, height - 1.6, glow);
        oval(context, x, EYE.y, width * 0.24, height * 0.72, INK);
      } else oval(context, x, EYE.y - 0.8, width - 1.5, height - 2, glow);
      // A big shine, a small one across from it and a tiny one, the same way round in both eyes
      if (sparkling) {
        sparkle(x - width * 0.12, EYE.y + height * 0.22, width * 0.78);
        sparkle(x + width * 0.42, EYE.y - height * 0.46, width * 0.36);
        return;
      }
      // Below the lid, for those with one
      const top = eyeShape === 'almond' || eyeShape === 'dreamy' ? 0.2 : 0.42;
      oval(context, x - width * 0.28, EYE.y + height * top, width * 0.42, height * 0.36, WHITE, 0.3);
      oval(context, x + width * 0.38, EYE.y - height * 0.42, width * 0.2, height * 0.17, WHITE);
      oval(context, x + width * 0.42, EYE.y + height * 0.2, width * 0.1, height * 0.08, WHITE);
    };
    /** Lashes at the outer corner of an eye, turned down by `turn` for closed ones, in radians. */
    const drawLashes = (x: number, y: number, side: number, turn = 0) => {
      if (lashes === 'none') return;
      context.save();
      context.lineWidth = 1.9;
      context.beginPath();
      for (const [dx, dy, angle, length] of lashes === 'short'
        ? ([[0, 0, 0.45, 4.6]] as const)
        : ([
            [0.6, -2.6, 0.12, 4.4],
            [0, 0, 0.55, 5.4],
            [-2.2, 2.2, 1, 4.6],
          ] as const)) {
        const [fromX, fromY] = [x + side * dx, y + dy * (turn ? 0.4 : 1)];
        context.moveTo(fromX, fromY);
        const [toX, toY] = [Math.cos(angle - turn) * length, Math.sin(angle - turn) * length];
        context.quadraticCurveTo(fromX + side * toX * 0.6, fromY + toY * 0.3, fromX + side * toX, fromY + toY);
      }
      context.stroke();
      context.restore();
    };
    /** An eye that is cut off by its lid, which goes from the inside over the middle to the outside. */
    const underLid = (x: number, size: number, sparkling: boolean, lid: readonly [number, number, number]) => {
      const side = Math.sign(x);
      const [inner, outer] = [x - side * (EYE.width + 0.4) * size, x + side * (EYE.width + 0.8) * size];
      const edge = () => {
        context.moveTo(inner, EYE.y + lid[0]);
        context.quadraticCurveTo(x, EYE.y + lid[1], outer, EYE.y + lid[2]);
      };
      context.save();
      context.beginPath();
      edge();
      context.lineTo(outer, EYE.y - 14);
      context.lineTo(inner, EYE.y - 14);
      context.clip();
      roundEye(x, size, sparkling);
      context.restore();
      context.beginPath();
      edge();
      context.stroke();
      drawLashes(outer, EYE.y + lid[2], side);
    };
    const openEye = (x: number, size: number, sparkling = eyeShape === 'sparkly') => {
      const side = Math.sign(x);
      // Wide awake, there's no heavy lid
      if (eyeShape === 'dreamy' && size <= 1) return underLid(x, size, sparkling, [4, 10, 3]);
      if (eyeShape !== 'almond') {
        roundEye(x, size, sparkling);
        const small = eyeShape === 'button' ? 0.74 : 1;
        drawLashes(x + side * EYE.width * 0.86 * size * small, EYE.y + EYE.height * 0.56 * size * small, side);
        return;
      }
      // Pointed at both ends, and up on the outside
      const [inner, outer] = [x - side * 9.4 * size, x + side * 10 * size];
      const [low, high] = [EYE.y - 3.2 * size, EYE.y + 3.8 * size];
      const upper = () =>
        context.bezierCurveTo(
          x - side * 5 * size,
          EYE.y + 10.5 * size,
          x + side * 5 * size,
          EYE.y + 12.5 * size,
          outer,
          high,
        );
      context.save();
      context.beginPath();
      context.moveTo(inner, low);
      upper();
      context.bezierCurveTo(
        x + side * 7.5 * size,
        EYE.y - 9.5 * size,
        x - side * 4 * size,
        EYE.y - 12.5 * size,
        inner,
        low,
      );
      context.fillStyle = INK;
      context.fill();
      context.clip();
      roundEye(x, size * 1.02, sparkling);
      context.restore();
      context.beginPath();
      context.moveTo(inner, low);
      upper();
      context.stroke();
      drawLashes(outer, high, side);
    };
    /** Half open, under a heavy lid. It hangs down on the outside, as the other way around looks angry. */
    const sleepyEye = (x: number) => underLid(x, 1, false, [1, 7.5, -3]);
    /** Up in the middle by `worry`, and higher by `lift`. */
    const brow = (side: number, worry = 0, lift = 0) => {
      const y = EYE.y + 15.4 + lift;
      if (brows === 'dots') oval(context, side * (EYE.x - 3.5), y, 3.3, 2.2, line, side * -0.25 - side * worry * 0.1);
      if (brows !== 'lines') return;
      context.beginPath();
      context.moveTo(side * (EYE.x - 7), y - 0.6 + worry);
      context.quadraticCurveTo(side * EYE.x, y + 2.6, side * (EYE.x + 7), y - 1.4 - worry);
      context.stroke();
    };
    const arc = (x: number, y: number, height: number, up: boolean) => {
      context.beginPath();
      if (up) context.ellipse(x, y, 7.6, height, 0, 0, Math.PI);
      else context.ellipse(x, y, 7.6, height, 0, Math.PI, Math.PI * 2);
      context.stroke();
      const side = Math.sign(x);
      drawLashes(x + side * 7.2, y + (up ? 1 : -1), side, 0.9);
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
          sleepyEye(x);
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
      // Scared eyes come with their own
      if (shape === 'scared') continue;
      brow(side, shape === 'teary' ? 2 : 0, BROW_LIFTS[shape] ?? 0);
    }
  });
}

/** How wide and high the nose is, next to a cat's. */
const NOSE_SIZES: Record<Species, readonly [number, number]> = {
  cat: [1, 1],
  fox: [1.35, 1.25],
  bunny: [0.9, 0.9],
  bear: [1.6, 1.4],
  redPanda: [1.35, 1.25],
  raccoon: [1.4, 1.3],
  monkey: [1.1, 0.8],
  dog: [1.6, 1.45],
  mouse: [0.95, 0.95],
  otter: [1.75, 1.25],
  deer: [1.45, 1.25],
  sheep: [1.1, 0.95],
  // None at all
  axolotl: [0, 0],
};

/** Those with teeth to see when they yawn. */
const TOOTHY: ReadonlySet<Mouth> = new Set(['fang', 'fangs', 'underbite', 'grin']);
/** Those in one curve, which goes along further down. */
const LOW_MOUTHS: ReadonlySet<Mouth> = new Set(['smile', 'underbite']);

function drawMouth(
  shape: MouthShape,
  { species, mouth, nose }: Pick<Look, 'species' | 'mouth' | 'nose'>,
  line: string,
  fineness: number,
) {
  return drawOn(MOUTH_AREA, fineness, (context) => {
    context.strokeStyle = line;
    context.lineWidth = 2;
    const hasFrontTeeth = species === 'bunny' || species === 'mouse';

    /** Colors a tooth, which is the path there is. */
    const fillTooth = (line = 1.2) => {
      context.fillStyle = WHITE;
      context.fill();
      context.lineWidth = line;
      context.stroke();
      context.lineWidth = 2;
    };
    const triangle = (...[[ax, ay], [bx, by], [cx, cy]]: [[number, number], [number, number], [number, number]]) => {
      context.beginPath();
      context.moveTo(ax, ay);
      context.lineTo(bx, by);
      context.lineTo(cx, cy);
      context.closePath();
      fillTooth();
    };
    /** From cheek to cheek, all teeth, which are this high in the middle. */
    const teeth = (size: number, height: number) => {
      const wide = 9.6 * size;
      const shape = new Path2D();
      shape.moveTo(-wide, -17);
      shape.quadraticCurveTo(0, -20.6, wide, -17);
      shape.quadraticCurveTo(wide * 0.62, -18.8 - height * 1.28, 0, -18.8 - height);
      shape.quadraticCurveTo(-wide * 0.62, -18.8 - height * 1.28, -wide, -17);
      shape.closePath();
      context.fillStyle = WHITE;
      context.fill(shape);
      context.save();
      context.clip(shape);
      context.lineWidth = 0.8;
      context.beginPath();
      for (const x of [-0.56, -0.19, 0.19, 0.56]) {
        context.moveTo(x * wide, -16);
        context.lineTo(x * wide, -30);
      }
      context.stroke();
      context.restore();
      context.lineWidth = 1.8;
      context.stroke(shape);
      context.lineWidth = 2;
    };
    /** A line that goes up and down, from one side of a mouth to the other. */
    const wave = (path: CanvasRenderingContext2D | Path2D, size: number) => {
      path.moveTo(-8.5 * size, -20);
      for (let i = 0; i < 5; i++) {
        path.quadraticCurveTo((-6.8 + i * 3.4) * size, i % 2 ? -23.2 : -16.8, (-5.1 + i * 3.4) * size, -20);
      }
    };
    /** The cat's smile, `size` times as wide as usual. */
    const lips = (size: number, kind = mouth) => {
      if (kind === 'fang' && hasFrontTeeth) {
        // Two front teeth, side by side
        for (const side of [-1, 1]) {
          context.beginPath();
          context.roundRect(side === 1 ? 0 : -2.7 * size, -24.6, 2.7 * size, 5.6, 0.9);
          fillTooth();
        }
      } else if (kind === 'fang' || kind === 'fangs') {
        // One little tooth on its left, or one on both sides
        for (const side of kind === 'fang' ? [1] : [-1, 1]) {
          const [near, tip, far] = kind === 'fang' ? [2.6, -24.6, 6.6] : [2.1, -25.4, 7];
          triangle([side * near * size, -20.4], [side * 4.4 * size, tip], [side * far * size, -20]);
        }
      } else if (kind === 'underbite') {
        // Up from behind its lower lip
        for (const side of [-1, 1]) {
          triangle([side * 2.5 * size, -20.6], [side * 4.5 * size, -16.9], [side * 6.3 * size, -19.4]);
        }
      } else if (kind === 'grin') {
        teeth(size, 6.4);
        return;
      }
      context.beginPath();
      if (kind === 'smile') {
        context.moveTo(-7.4 * size, -18.8);
        context.quadraticCurveTo(0, -25.4, 7.4 * size, -18.8);
      } else if (kind === 'underbite') {
        context.moveTo(-8.6 * size, -18);
        context.quadraticCurveTo(0, -23.4, 8.6 * size, -18);
      } else if (kind === 'wobbly') {
        wave(context, size);
      } else if (kind === 'pout') {
        context.moveTo(-4.6 * size, -21.4);
        context.quadraticCurveTo(0, -15.6, 4.6 * size, -21.4);
        // A lip that sticks out
        context.moveTo(-1.9 * size, -24);
        context.quadraticCurveTo(0, -25.4, 1.9 * size, -24);
      } else if (kind === 'smirk') {
        // Up on one side
        context.moveTo(-5.4 * size, -19.6);
        context.quadraticCurveTo(-3.4 * size, -22.2, 0, -18.6);
        context.quadraticCurveTo(6 * size, -23.4, 10.4 * size, -15.4);
      } else {
        context.moveTo(-8.4 * size, -17.6);
        context.quadraticCurveTo(-4.8 * size, -23, 0, -18.4);
        context.quadraticCurveTo(4.8 * size, -23, 8.4 * size, -17.6);
      }
      context.stroke();
    };
    /** A tongue that sticks out, `size` times as far as usual, or out of the corner of a mouth. */
    const tongue = (size: number, aside = false) => {
      context.save();
      if (aside) {
        context.translate(6.2, -19.4);
        context.rotate(0.32);
        context.translate(-2.6, 19);
      }
      context.fillStyle = TONGUE;
      context.beginPath();
      context.moveTo(2.6 - 3 * size, -19);
      context.lineTo(2.6 + 3 * size, -20.4);
      context.bezierCurveTo(
        2.6 + 3.4 * size,
        -20.4 - 8.1 * size,
        2.6 - 2.6 * size,
        -20.4 - 8.1 * size,
        2.6 - 3 * size,
        -19,
      );
      context.fill();
      context.lineWidth = 1.5;
      context.stroke();
      context.restore();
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
      // Whoever pouts still smiles about something funny
      const kind = mouth === 'pout' ? 'cat' : mouth;
      // The teeth stay together, only that there's more of them to see
      if (kind === 'grin') return teeth(0.9 + (size - 0.9) * 0.6, 4.6 + depth * 0.55);
      const shape = new Path2D();
      if (kind === 'wobbly') {
        wave(shape, size * 0.8);
        shape.bezierCurveTo(6.2 * size, -20.5 - depth * 1.33, -6.2 * size, -20.5 - depth * 1.33, -6.8 * size, -20);
        fillMouth(shape, -20.5 - depth, 4.2 * size, depth * 0.5);
        return;
      }
      if (kind === 'smile' || kind === 'underbite') {
        // The same curve all the way across, open below
        const [side, top] = [5.4 * size, -19.4];
        shape.moveTo(-side, top);
        shape.quadraticCurveTo(0, top - 1.6, side, top);
        shape.bezierCurveTo(side * 0.9, top - depth * 1.4, -side * 0.9, top - depth * 1.4, -side, top);
        fillMouth(shape, top - depth, side * 0.8, depth * 0.5);
        if (kind === 'smile') return;
        // Two teeth stand on its lower lip
        for (const at of [-side * 0.52, side * 0.52]) {
          const low = -19.1 - depth * 0.97;
          triangle([at - 1.9 * size, low], [at, low + 2.2 + depth * 0.22], [at + 1.9 * size, low]);
        }
        return;
      }
      const [side, top] = [4.5 * size, -20.5];
      shape.moveTo(-side, top);
      shape.quadraticCurveTo(-2.4 * size, -20.7, 0, -18.4);
      shape.quadraticCurveTo(2.4 * size, -20.7, side, top);
      shape.bezierCurveTo(side, top - depth * 1.33, -side, top - depth * 1.33, -side, top);
      fillMouth(shape, top - depth, side * 0.8, depth * 0.5);
      lips(size, kind);
    };
    const roundMouth = (width: number, height: number) => {
      const shape = new Path2D();
      shape.ellipse(0, -18.4 - height, width, height, 0, 0, Math.PI * 2);
      fillMouth(shape, -18.4 - height * 2, width * 0.8, height * 0.7);
      return shape;
    };
    /** The teeth there are to see in a mouth that's wide open. */
    const teethIn = (shape: Path2D) => {
      if (!TOOTHY.has(mouth)) return;
      context.save();
      context.clip(shape);
      context.beginPath();
      if (mouth === 'fang' && hasFrontTeeth) {
        context.moveTo(-2.1, -17);
        context.lineTo(-2.1, -21.6);
        context.lineTo(2.1, -21.6);
        context.lineTo(2.1, -17);
      } else if (mouth === 'grin') {
        context.moveTo(-5, -17);
        context.lineTo(-5, -21);
        context.quadraticCurveTo(0, -22, 5, -21);
        context.lineTo(5, -17);
      } else {
        for (const side of mouth === 'fang' ? [1] : mouth === 'fangs' || mouth === 'underbite' ? [-1, 1] : []) {
          const [from, tip] = mouth === 'underbite' ? [-29.6, -25] : [-18, -23.4];
          context.moveTo(side * 0.35, from);
          context.lineTo(side * 2.3, tip);
          context.lineTo(side * 4.6, from);
        }
      }
      fillTooth(1);
      context.restore();
      context.lineWidth = 1.6;
      context.stroke(shape);
      context.lineWidth = 2;
    };

    const small = mouth === 'tiny' ? 0.62 : 1;
    const open = mouth === 'pout' ? 0.62 : small;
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
        if (mouth === 'tongue') tongue(0.62);
        if (mouth === 'blep') tongue(0.74, true);
        lips(small);
        break;
      case 'grin':
        opened(open, 6 * open);
        break;
      case 'laugh':
        opened(1.3 * open, 9.5 * open);
        break;
      case 'talk':
        opened(0.9 * open, 4 * open);
        break;
      case 'oh':
        roundMouth(2.3, 2.7);
        break;
      case 'yawn':
        teethIn(roundMouth(4.4, 5.4));
        break;
      case 'pout':
        context.beginPath();
        context.moveTo(-4.2, -22);
        context.quadraticCurveTo(0, -17.6, 4.2, -22);
        context.stroke();
        break;
      case 'blep':
        tongue(mouth === 'pout' ? 0.8 : 1, mouth === 'blep');
        if (mouth === 'pout') lips(0.75, 'cat');
        else lips(small);
    }

    // Down to the lips, if they come up to it
    if (!LOW_MOUTHS.has(mouth) && species !== 'axolotl') {
      context.beginPath();
      context.moveTo(0, -15);
      context.lineTo(0, -18.4);
      context.stroke();
    }
    context.fillStyle = NOSE_PAINTS[nose].color;
    // Bigger ones grow up from the same spot
    context.translate(0, -15.8);
    context.scale(...NOSE_SIZES[species]);
    context.translate(0, 15.8);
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
  /** The light part of the face. */
  light: string;
  belly: string;
  paws: string;
  bands: string;
  /** Whatever an animal has of its own: the rings around its tail, all of that, or the dots on its back. */
  marks: string;
  spots: string;
  ears: string;
  /** Around the eyes, where the lines have to be seen. */
  eyes: string;
}

/** The ones with a face of their own, which a pattern goes around instead of over it. */
const OWN_FACES: ReadonlySet<Species> = new Set(['redPanda', 'raccoon', 'monkey', 'sheep']);

/** The ones whose ears don't have the color of the coat, so that a patch can't cover one of them. */
const OWN_EARS: ReadonlySet<Species> = new Set(['redPanda', 'raccoon', 'sheep', 'axolotl']);

function coatColors(look: Look): CoatColors {
  const colors = patternColors(look);
  const { coat, paws } = colors;
  const mark = COAT_PAINTS[look.mark].color;
  const light = mix(coat, WHITE, 0.82);
  // What is dark on them has the color of the pattern where that is about the same parts
  const marked = ['mittens', 'mask', 'points'].includes(look.pattern);
  const dark = marked ? mark : mix(coat, INK, 0.7);
  const legs = paws === coat ? dark : paws;
  // An animal's own markings stay what they are, whatever the pattern
  switch (look.species) {
    case 'redPanda':
      return { ...colors, light, belly: legs, paws: legs, marks: light, ears: light, eyes: coat };
    case 'raccoon':
      return {
        ...colors,
        light,
        belly: look.pattern === 'socks' ? mark : light,
        paws: legs,
        marks: dark,
        ears: light,
        eyes: dark,
      };
    case 'monkey': {
      const skin = look.pattern === 'socks' ? mark : mix(coat, SKIN, 0.85);
      return { ...colors, light: skin, belly: skin, paws: paws === coat ? skin : paws, eyes: skin };
    }
    case 'dog':
      return { ...colors, ears: colors.ears === coat ? mix(coat, INK, 0.3) : colors.ears };
    case 'mouse':
      return { ...colors, marks: insideEar(NOSE_PAINTS[look.beans].color, coat) };
    case 'deer':
      return { ...colors, paws: legs, marks: light };
    case 'sheep': {
      // Its face and legs, which have less wool
      const skin = marked || look.pattern === 'socks' ? mark : mix(coat, SKIN, 0.7);
      return {
        ...colors,
        light: skin,
        belly: coat,
        paws: paws === coat ? skin : paws,
        ears: skin,
        eyes: skin,
      };
    }
    case 'axolotl':
      // Its gills
      return { ...colors, ears: marked ? mark : insideEar(NOSE_PAINTS[look.beans].color, coat) };
    default:
      return colors;
  }
}

/** What a pattern colors on any animal. */
function patternColors({ coat: coatName, pattern, mark: markName }: Look): CoatColors {
  const coat = COAT_PAINTS[coatName].color;
  const mark = COAT_PAINTS[markName].color;
  const light = mix(coat, WHITE, 0.82);
  const colors = {
    coat,
    light,
    belly: light,
    paws: coat,
    bands: coat,
    marks: coat,
    spots: coat,
    ears: coat,
    eyes: coat,
  };
  switch (pattern) {
    case 'plain':
      return colors;
    case 'socks':
      return { ...colors, light: mark, belly: mark, paws: mark };
    case 'tabby':
      return { ...colors, bands: mark, marks: mark };
    case 'flame':
      return { ...colors, paws: mark };
    case 'patches':
      return { ...colors, spots: mark };
    case 'points':
      return { ...colors, light: coat, belly: coat, paws: mark, ears: mark, eyes: mark };
    case 'mittens':
      return { ...colors, paws: mark, ears: mark };
    case 'mask':
      return { ...colors, paws: mark, ears: mark, eyes: mark };
  }
}

/** A color that lets this much less than all of what's under it through, from 0 to 1. */
const clear = (color: string, amount: number) =>
  `${color}${Math.round(amount * 255)
    .toString(16)
    .padStart(2, '0')}`;

/** Whiskers on one side of the face, 1 being its left. They start by the middle of the cheek, at 0, 0. */
const WHISKER_LINES: Record<Whiskers, readonly (readonly [number, number, number, number, number, number])[]> = {
  none: [],
  // From where, by where, and to where
  short: [
    [-1, 2.5, 6, 4.1, 13, 5.8],
    [-1, -2.5, 6, -4.1, 13, -5.8],
  ],
  long: [
    [0, 4, 14, 9, 27, 9.5],
    [1, 0, 15, 1.5, 29, -0.5],
    [0, -4, 13, -7, 26, -11],
  ],
  curly: [
    [0, 3, 18, 4, 18, 12],
    [0, -3, 18, -5, 21, 2],
  ],
  droopy: [
    [0, 3, 14, 6, 19, -5],
    [-1, -2, 10, -2, 14, -13],
  ],
  dots: [],
};

function drawWhiskers(context: CanvasRenderingContext2D, whiskers: Whiskers, side: number, color: string) {
  const [x, y] = [side * 49, -23];
  if (whiskers === 'dots') {
    // Where they would grow, beside the mouth
    for (const [dx, dy] of [
      [-24, 0],
      [-20, -3.6],
      [-19, 2.4],
    ] as const) {
      oval(context, x + side * dx, y + dy, 1, 1, color);
    }
    return;
  }
  context.strokeStyle = color;
  context.lineWidth = 1.7;
  context.beginPath();
  for (const [fromX, fromY, byX, byY, toX, toY] of WHISKER_LINES[whiskers]) {
    context.moveTo(x + side * fromX, y + fromY);
    context.quadraticCurveTo(x + side * byX, y + byY, x + side * toX, y + toY);
  }
  context.stroke();
}

/** Draws the light part of a face, and whatever markings an animal has there. */
function drawFace(context: CanvasRenderingContext2D, { species, pattern }: Look, { light: color, eyes }: CoatColors) {
  // Stripes and a flame need the room there
  const foreheadFree = pattern !== 'tabby' && pattern !== 'flame';
  switch (species) {
    case 'redPanda':
      for (const side of [-1, 1]) {
        // A brow, and a cheek that goes on around the side
        oval(context, side * 25, 13, 10, 6.5, color, side * -0.3);
        oval(context, side * 63, -21, 27, 21, color, side * 0.25);
      }
      oval(context, 0, -25, 20, 15, color);
      break;
    case 'raccoon':
      for (const side of [-1, 1]) {
        // Light above and below the mask, which hangs down on the outside
        oval(context, side * 35, 4, 32, 13, color, side * -0.12);
        oval(context, side * 52, -33, 36, 18, color, side * 0.2);
      }
      oval(context, 0, -42, 55, 28, color);
      for (const side of [-1, 1]) oval(context, side * 33, -8.5, 23, 13, eyes, side * -0.28);
      // Up from the nose between them
      context.fillStyle = eyes;
      context.beginPath();
      context.moveTo(-4, -13);
      context.quadraticCurveTo(-8, foreheadFree ? 8 : 2, 0, foreheadFree ? 34 : 15);
      context.quadraticCurveTo(8, foreheadFree ? 8 : 2, 4, -13);
      context.fill();
      break;
    case 'dog':
      // A blaze from its nose up
      oval(context, 0, -25, 24, 16, color);
      context.fillStyle = color;
      context.beginPath();
      context.moveTo(-13, -18);
      if (foreheadFree) {
        context.bezierCurveTo(-7, -4, -7, 10, -5, 30);
        context.quadraticCurveTo(0, 40, 5, 30);
        context.bezierCurveTo(7, 10, 7, -4, 13, -18);
      } else {
        context.quadraticCurveTo(-4, -4, 0, 12);
        context.quadraticCurveTo(4, -4, 13, -18);
      }
      context.fill();
      break;
    case 'mouse':
      oval(context, 0, -27, 24, 14, color);
      break;
    case 'otter':
      // All of the lower half, up to below its eyes
      oval(context, 0, -48, 82, 32, color);
      oval(context, 0, -24, 32, 15, color);
      break;
    case 'deer':
      oval(context, 0, -27, 22, 14, color);
      // Three dots on its forehead, next to nothing else
      if (foreheadFree && pattern !== 'patches') {
        oval(context, 0, 30, 3.4, 4, color);
        for (const side of [-1, 1]) oval(context, side * 11, 24, 2.8, 3.3, color);
      }
      for (const side of [-1, 1]) {
        oval(context, side * 27, 9, 7, 3.6, color, side * -0.25);
      }
      break;
    case 'sheep':
      oval(context, 0, -20, 62, 40, color);
      break;
    case 'axolotl':
      break;
    case 'monkey':
      // As wide as its cheeks, with an arch over each eye
      for (const side of [-1, 1]) oval(context, side * 25, -4, 28, 24, color);
      oval(context, 0, -30, 58, 25, color);
      break;
    case 'bunny':
      oval(context, 0, -24, 21, 13, color);
      break;
    case 'bear':
      oval(context, 0, -20, 24, 16, color);
      break;
    case 'fox':
      // Two cheeks that reach up beside the eyes, with the coat coming down to the nose between them
      context.fillStyle = color;
      context.beginPath();
      context.moveTo(0, -12);
      for (const side of [1, -1]) {
        const curve = (...points: [number, number, number, number, number, number]) =>
          context.bezierCurveTo(...(points.map((value, i) => (i % 2 ? value : value * side)) as typeof points));
        context.moveTo(0, -12);
        curve(8, -9, 14, -17, 26, -19.5);
        curve(40, -22, 50, -8, 66, 4);
        curve(80, -4, 104, -10, 104, -28);
        curve(102, -52, 84, -76, 60, -90);
        context.lineTo(0, -90);
      }
      context.fill();
      break;
    case 'cat':
      // The lower half of the face, rising to a soft point between the eyes
      context.fillStyle = color;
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
}

/** The ones that only have a small light part on their face, which ends before the cheeks. */
const DARK_CHEEKS: ReadonlySet<Species> = new Set(['bunny', 'bear', 'dog', 'mouse', 'deer', 'axolotl']);

/** Draws the head's fur, all the way around, with the cheeks. */
function drawCoat(look: Look, colors: CoatColors, fineness: number) {
  const mark = COAT_PAINTS[look.mark].color;
  const pixels = COAT_PIXELS * fineness;
  return drawn(360 * pixels, 180 * pixels, (context) => {
    useDegrees(context, pixels, 180, 90);
    context.fillStyle = colors.coat;
    context.fillRect(-180, -90, 360, 180);

    if (look.pattern === 'points' && !OWN_FACES.has(look.species)) {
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
      // Around an eye, or above the face
      if (OWN_FACES.has(look.species)) oval(context, 46, 47, 34, 17, mark, -0.25);
      else oval(context, 38, 14, 25, 34, mark, 0.35);
      oval(context, -120, 20, 40, 30, mark, -0.3);
      oval(context, 150, -25, 32, 26, mark);
    }

    if (look.pattern !== 'points' || OWN_FACES.has(look.species)) drawFace(context, look, colors);
    if (look.pattern === 'mask' && look.species !== 'raccoon') {
      // Around the eyes, hanging down on the outside
      for (const side of [-1, 1]) oval(context, side * 32, -10.5, 13.5, 17, mark, side * 0.45);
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

    const lightCheeks = !DARK_CHEEKS.has(look.species);
    const whiskersOn =
      look.pattern === 'points' && !OWN_FACES.has(look.species) ? mark : lightCheeks ? colors.light : colors.coat;
    for (const side of [-1, 1]) {
      const [x, y] = [side * 49, -23];
      const blush = BLUSH_PAINTS[look.blush].color;
      switch (look.cheeks) {
        case 'blush':
        case 'freckles':
          oval(context, x, y, 9, 5.4, clear(blush, 0.45));
          break;
        case 'rosy': {
          // Big, and fading out all around
          context.save();
          context.translate(x, y);
          context.scale(1, 0.72);
          const glow = context.createRadialGradient(0, 0, 0, 0, 0, 15);
          glow.addColorStop(0, clear(blush, 0.62));
          glow.addColorStop(0.45, clear(blush, 0.4));
          glow.addColorStop(1, clear(blush, 0));
          oval(context, 0, 0, 15, 15, glow);
          context.restore();
          break;
        }
        case 'hearts':
          context.fillStyle = clear(blush, 0.8);
          context.beginPath();
          context.moveTo(x, y - 5.6);
          context.bezierCurveTo(x - 9.5, y + 0.6, x - 5.6, y + 7.4, x, y + 2.6);
          context.bezierCurveTo(x + 5.6, y + 7.4, x + 9.5, y + 0.6, x, y - 5.6);
          context.fill();
          break;
        case 'lines':
          context.strokeStyle = clear(blush, 0.8);
          context.lineWidth = 1.8;
          context.beginPath();
          for (const dx of [-5, 0, 5]) {
            context.moveTo(x + dx - 1.4, y - 3.2);
            context.lineTo(x + dx + 1.4, y + 3.2);
          }
          context.stroke();
      }
      if (look.cheeks === 'freckles') {
        for (const [dx, dy] of [
          [-5, 1.5],
          [0, -2],
          [4.5, 2],
        ] as const) {
          oval(context, x + side * dx, y + dy, 1.15, 1.25, 'rgb(110 50 45 / 0.75)');
        }
      }
      drawWhiskers(context, look.whiskers, side, lineOn(whiskersOn));
    }
  });
}

/** What an animal has on its body whatever the pattern: nothing, rings around its tail, a bare tail, dots, or curls. */
const KINDS = { plain: 0, ringed: 1, bare: 2, dappled: 3, woolly: 4 } as const;
/** The color of antlers. */
const HORNS = '#dcbd8f';

/** Far away from any tail. */
const NOWHERE = [0, 0, -9] as const;

const glsl = (vector: readonly number[]) => `vec3(${vector.map((value) => value.toFixed(5)).join(', ')})`;

/** Shader code for one part of a character: what it needs, and what sets the color of a `spot`. */
interface Paint {
  needs: string;
  color: string;
}

/**
 * The direction a spot of the head is lit from, as if it were an egg: the muzzle and the ears would bend the edge of the
 * shade into odd shapes.
 */
export const EGG = '(position / vec3(0.13, 0.09, 0.09))';

const FUR = `uniform vec3 coat;
uniform vec3 light;
uniform vec3 paws;
uniform vec3 beans;
uniform vec3 bands;
uniform vec3 marks;
uniform int kind;
uniform vec3 spots;
uniform bool spotted;
uniform vec4 tailEnd;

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
}`;

/** Fur, with `zones` as the code that works out how far `p` is from the light, paws, bands and spots. */
const furColor = (zones: string) => `vec3 p = spot;
float toLight = 1.0;
float toPaws = 1.0;
float toBands = 1.0;
float toSpots = 1.0;
float toBeans = 1.0;
// Whether a spot is on the side of the paw that has them
bool under = false;
float toMarks = 1.0;
${zones}
vec3 fur = mix(coat, bands, below(0.0, toBands));
if (kind != ${KINDS.woolly}) fur = mix(fur, marks, below(0.0, toMarks));
fur = mix(fur, paws, below(0.0, toPaws));
if (spotted) fur = mix(fur, spots, below(0.0, toSpots));
fur = mix(fur, light, below(0.0, toLight));
if (kind == ${KINDS.woolly}) fur *= 1.0 - 0.13 * below(0.0, toMarks);
diffuseColor.rgb = mix(fur, beans, under ? below(0.0, toBeans) : 0.0);`;

/** Each works in a shader of its own, and all of them next to each other in the one for whole characters. */
export const PAINTS = {
  head: {
    needs: `uniform sampler2D coatMap;
uniform sampler2D eyesMap;
uniform sampler2D mouthMap;
uniform vec3 leftEar;
uniform vec3 rightEar;
uniform vec3 innerEar;
uniform vec2 hatLine;

// Lays a picture over the fur. Its middle is at 0, 0 and its edges are half a unit away.
vec3 lay(vec3 fur, sampler2D picture, vec2 at) {
  vec4 color = texture2D(picture, at + 0.5);
  vec2 within = step(abs(at), vec2(0.49));
  return mix(fur, color.rgb, color.a * within.x * within.y);
}`,
    color: `vec3 look = normalize(spot);
vec2 angles = degrees(vec2(atan(look.x, look.z), asin(clamp(look.y, -1.0, 1.0))));
vec2 around = angles / vec2(360.0, 180.0) + 0.5;
// At the back the angle jumps from one end of the picture to the other, which isn't a real step
vec2 dx = dFdx(around);
vec2 dy = dFdy(around);
dx.x -= round(dx.x);
dy.x -= round(dy.x);
vec3 fur = textureGrad(coatMap, around, dx, dy).rgb;
fur = mix(fur, spot.x > 0.0 ? leftEar : rightEar, below(0.0, ear.y));
fur = mix(fur, vec3(${new THREE.Color(HORNS)
      .toArray()
      .map((part) => part.toFixed(4))
      .join(', ')}), below(0.0, ear.z));

fur = lay(fur, eyesMap, (angles - vec2(0.0, ${EYES_AREA.y.toFixed(1)})) / vec2(${EYES_AREA.width.toFixed(1)}, ${EYES_AREA.height.toFixed(1)}));
fur = lay(fur, mouthMap, (angles - vec2(0.0, ${MOUTH_AREA.y.toFixed(1)})) / vec2(${MOUTH_AREA.width.toFixed(1)}, ${MOUTH_AREA.height.toFixed(1)}));

// Only out of the top of a hat
float inner = below(0.0, ear.x) * step(hatLine.x + spot.z * hatLine.y, spot.y);
diffuseColor.rgb = mix(fur, innerEar, inner);`,
  },
  cloth: {
    needs: `uniform vec3 clothMark;
uniform float clothPattern;`,
    color: `// Laid out flat: metres around the neck, and up
vec2 sheet = vec2(atan(spot.x, spot.z) * 0.15, spot.y);
float stripe = abs(mod(sheet.x * 0.8 + sheet.y, 0.052) - 0.026) - 0.009;
vec2 cell = mod(vec2(sheet.x + sheet.y, sheet.x - sheet.y), 0.044) - 0.022;
float marked = clothPattern > 1.5 ? length(cell) - 0.0095 : clothPattern > 0.5 ? stripe : 1.0;
diffuseColor.rgb = mix(diffuseColor.rgb, clothMark, below(0.0, marked));
// Under the chin
toonShade = below(${(NECK_HEIGHT + 0.004).toFixed(4)}, spot.y);`,
  },
  body: {
    needs: FUR,
    color: furColor(`// The belly, up into the head
toLight = melt(
  ball(p, vec3(0.0, 0.25, 0.17), vec3(0.125, 0.15, 0.1)),
  ball(p, vec3(0.0, 0.42, 0.14), vec3(0.085, 0.13, 0.08)), 0.08);
// Shade under the chin, where the coat goes on without the belly
toonShade = p.z < -0.2 ? 1.0 : below(${(NECK_HEIGHT - 0.055).toFixed(4)} + p.x * p.x * 1.2, p.y);
toLight = min(toLight, distance(p, tailEnd.xyz) - tailEnd.w);
// Feet and the tip of the tail, unless that is light
toPaws = max(p.y - 0.1, -0.16 - p.z);
if (tailEnd.w == 0.0 && kind == 0) toPaws = min(toPaws, max(0.4 - p.y, p.z + 0.3));
under = p.y < 0.077;
toBeans = toPaw(vec2(abs(p.x) - 0.105, p.z - 0.032) / 1.2);
// Three strokes across the back that end in a point, and rings around the tail
float curve = p.y - abs(p.x) * 0.3;
float back = min(min(abs(curve - 0.2), abs(curve - 0.28)), abs(curve - 0.36));
back -= 0.019 * smoothstep(0.0, -0.1, p.z) - 0.003;
toBands = p.z < -0.2 ? abs(mod(p.y - p.z * 0.8, 0.1) - 0.05) - 0.016 : back;
if (kind == ${KINDS.ringed}) {
  toMarks = max((abs(fract(aside * 1.45) - 0.5) - 0.23) * 0.08, (0.6 - aside) * 0.1);
  toBands = max(toBands, -0.2 - p.z);
}
if (kind == ${KINDS.bare}) toMarks = (0.75 - aside) * 0.1;
if (kind == ${KINDS.dappled}) {
  // In rows down its back, every other one half a step along
  vec2 at = vec2(atan(p.x, -p.z) * 0.17, p.y - 0.17) / vec2(0.075, 0.062);
  at.x += mod(floor(at.y), 2.0) * 0.5;
  toMarks = max(length((fract(at) - 0.5) * vec2(0.075, 0.062)) - 0.0135, max(abs(p.y - 0.294) - 0.124, max(p.z + 0.03, -0.19 - p.z)));
}
if (kind == ${KINDS.woolly}) {
  // Little arcs in rows, all the way around
  vec2 at = vec2(atan(p.x, p.z) * 0.17, p.y - 0.15) / vec2(0.089, 0.066);
  at.x += mod(floor(at.y), 2.0) * 0.5;
  vec2 curl = (fract(at) - 0.5) * vec2(0.089, 0.066);
  toMarks = max(abs(length(curl) - 0.017) - 0.0032, max(curl.y - 0.004, max(abs(p.y - 0.282) - 0.132, -0.15 - p.z)));
}
toSpots = min(
  min(ball(p, vec3(0.14, 0.33, -0.1), vec3(0.12, 0.12, 0.13)), ball(p, vec3(-0.13, 0.15, 0.03), vec3(0.11, 0.12, 0.15))),
  ball(p, vec3(0.0, 0.3, -0.42), vec3(0.12, 0.1, 0.12)));
// A tail with colors of its own keeps them
if (kind == ${KINDS.ringed} || kind == ${KINDS.bare}) toSpots = max(toSpots, -0.2 - p.z);`),
  },
  arm: {
    needs: FUR,
    color: furColor(`float outward = p.x * aside;
toPaws = p.y + ${(ARM_LENGTH * 0.72).toFixed(4)};
toBands = min(abs(p.y + 0.07), abs(p.y + 0.115)) - (0.0155 * smoothstep(-0.06, 0.05, outward) - 0.003);
// On the palm, which faces ahead and down, with the toes towards the tip
vec3 q = p - vec3(0.0, ${(-ARM_LENGTH).toFixed(4)}, 0.006);
under = dot(q, vec3(0.0, -0.45, 0.893)) > 0.0;
toBeans = toPaw(vec2(q.x, dot(q, vec3(0.0, -0.893, -0.45))));
// One arm only
toSpots = aside > 0.0 ? ball(p, vec3(0.03, -0.17, 0.0), vec3(0.1, 0.075, 0.1)) : 1.0;`),
  },
  // A seam, a slit that ends in a round hole, and a shine
  bell: {
    needs: '',
    color: `vec3 p = spot - ${glsl(BELL_MIDDLE)};
float hole = min(length(p.xy - vec2(0.0, -0.02)) - 0.009, max(abs(p.x) - 0.0035, p.y + 0.02));
diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.16, 0.06, 0.03), p.z > 0.0 ? below(0.0, hole) : 0.0);
// The seam between its two halves
float seam = abs(p.y - 0.004) - 0.0028;
diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.62, 0.3, 0.05), below(0.0, seam));
float shine = length((p.xy - vec2(-0.019, 0.026)) * vec2(1.0, 1.5)) - 0.0085;
diffuseColor.rgb = mix(diffuseColor.rgb, vec3(1.0, 0.95, 0.75), p.z > 0.0 ? below(0.0, shine) : 0.0);`,
  },
} as const satisfies Record<string, Paint>;

/** Everything that colors one character. */
export class CatPaint {
  readonly head = softToon({});
  readonly body = softToon({});
  readonly arm = softToon({});
  readonly cloth = softToon({});
  readonly bell = softToon({ color: '#f7bd35' });
  readonly uniforms = {
    coatMap: { value: null as THREE.Texture | null },
    eyesMap: { value: null as THREE.Texture | null },
    mouthMap: { value: null as THREE.Texture | null },
    coat: { value: new THREE.Color() },
    light: { value: new THREE.Color() },
    paws: { value: new THREE.Color() },
    beans: { value: new THREE.Color() },
    innerEar: { value: new THREE.Color() },
    bands: { value: new THREE.Color() },
    marks: { value: new THREE.Color() },
    kind: { value: KINDS.plain as number },
    spots: { value: new THREE.Color() },
    leftEar: { value: new THREE.Color() },
    rightEar: { value: new THREE.Color() },
    /** See `hatEdge`. */
    hatLine: { value: new THREE.Vector2() },
    clothMark: { value: new THREE.Color() },
    clothPattern: { value: 0 },
    spotted: { value: false },
    /** The middle of the light end of its tail, and how far that goes. */
    tailEnd: { value: new THREE.Vector4() },
  };
  private features = new Map<EyesShape | MouthShape, THREE.Texture>();
  private look: Look | null = null;
  private face: [EyesShape, MouthShape] | null = null;

  /** `fineness` is how many of the pixels its pictures have, in both directions, from 0 to 1. */
  constructor(private fineness = 1) {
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
    uniforms.light.value.set(colors.belly);
    uniforms.paws.value.set(colors.paws);
    const soft = NOSE_PAINTS[look.beans].color;
    uniforms.beans.value.set(soft);
    uniforms.innerEar.value.set(insideEar(soft, look.species === 'fox' ? colors.coat : colors.ears));
    uniforms.bands.value.set(colors.bands);
    uniforms.marks.value.set(colors.marks);
    uniforms.kind.value =
      look.species === 'deer' && look.pattern !== 'tabby'
        ? KINDS.dappled
        : look.species === 'sheep'
          ? KINDS.woolly
          : KINDS[tailOf(look.species).kind ?? 'plain'];
    uniforms.spots.value.set(colors.spots);
    uniforms.spotted.value = look.pattern === 'patches';
    const oneEar = look.pattern === 'patches' && !OWN_EARS.has(look.species);
    uniforms.leftEar.value.set(oneEar ? colors.spots : colors.ears);
    uniforms.rightEar.value.set(colors.ears);
    const { light } = tailOf(look.species);
    uniforms.tailEnd.value.set(...(light?.middle ?? NOWHERE), light?.size ?? 0);
    uniforms.hatLine.value.set(...hatEdge(earsAside(look.species) ? 'none' : look.hat));
    uniforms.coatMap.value?.dispose();
    uniforms.coatMap.value = drawCoat(look, colors, this.fineness);
    this.cloth.color.set(CLOTH_PAINTS[look.neckColor].color);
    uniforms.clothMark.value.set(CLOTH_PAINTS[look.neckMark].color);
    uniforms.clothPattern.value = CLOTH_PATTERNS.indexOf(look.neckPattern);
    this.clearFeatures();
    this.look = look;
  }

  /** Draws all pictures again with more or fewer pixels: with all of them, those of a hundred characters fill a phone. */
  setFineness(fineness: number) {
    const { look, uniforms, face } = this;
    if (fineness === this.fineness) return;
    this.fineness = fineness;
    if (!look) return;
    uniforms.coatMap.value?.dispose();
    uniforms.coatMap.value = drawCoat(look, coatColors(look), fineness);
    this.clearFeatures();
    if (face) this.setFace(...face);
  }

  setFace(eyes: EyesShape, mouth: MouthShape) {
    const { look, uniforms, fineness } = this;
    this.face = [eyes, mouth];
    if (!look) return;
    const colors = coatColors(look);
    const aroundMouth = look.pattern === 'points' && !OWN_FACES.has(look.species) ? colors.eyes : colors.light;
    uniforms.eyesMap.value = this.feature(eyes, () => drawEyes(eyes, look, lineOn(colors.eyes), fineness));
    uniforms.mouthMap.value = this.feature(mouth, () => drawMouth(mouth, look, lineOn(aroundMouth), fineness));
  }

  dispose() {
    this.uniforms.coatMap.value?.dispose();
    this.clearFeatures();
    for (const material of [this.head, this.body, this.arm, this.cloth, this.bell]) material.dispose();
  }

  /** Draws an expression when it's first needed, and keeps the last ones. */
  private feature(shape: EyesShape | MouthShape, draw: () => THREE.Texture) {
    const { features } = this;
    const texture = features.get(shape) ?? draw();
    // The last one that was needed is always at the end
    features.delete(shape);
    features.set(shape, texture);
    for (const [oldest, old] of features) {
      if (features.size <= MOST_FEATURES) break;
      old.dispose();
      features.delete(oldest);
    }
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
        '#include <common>\nattribute vec3 zones;\nvarying vec3 ear;\nvarying vec3 spot;\nvarying vec3 egg;',
      )
      .replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>\near = zones;\nspot = position;\negg = normalMatrix * ${EGG};`,
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>\n${EDGE}\nvarying vec3 ear;\nvarying vec3 spot;\nvarying vec3 egg;\n${PAINTS.head.needs}`,
      )
      .replace('#include <color_fragment>', PAINTS.head.color)
      .replace('#include <normal_fragment_maps>', 'normal = normalize(egg);')
      .replace('#include <opaque_fragment>', SOFTER);
  }

  private paintCloth(shader: THREE.WebGLProgramParametersWithUniforms) {
    this.paintSpots(shader, PAINTS.cloth);
    shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>', RIM);
  }

  /** Colors something by where a spot was when it was sculpted, so the pattern bends along with it. */
  private paintSpots(shader: THREE.WebGLProgramParametersWithUniforms, { needs, color }: Paint) {
    Object.assign(shader.uniforms, this.uniforms);
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        '#include <common>\nattribute float side;\nvarying vec3 spot;\nvarying float aside;',
      )
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nspot = position;\naside = side;');
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', `#include <common>\n${EDGE}\nvarying vec3 spot;\nvarying float aside;\n${needs}`)
      .replace('#include <color_fragment>', color);
  }

  private paintBody(shader: THREE.WebGLProgramParametersWithUniforms) {
    this.paintSpots(shader, PAINTS.body);
    shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>', RIM);
  }

  private paintArm(shader: THREE.WebGLProgramParametersWithUniforms) {
    this.paintSpots(shader, PAINTS.arm);
    shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>', RIM);
  }

  private paintBell(shader: THREE.WebGLProgramParametersWithUniforms) {
    this.paintSpots(shader, PAINTS.bell);
  }
}
