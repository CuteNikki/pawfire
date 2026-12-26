import * as THREE from 'three';

import { FIELD_OF_VIEW } from '@/settings';

import type { Seen, SimplerIndex, SimpleTask } from './simpler-worker';
import { isLine } from './toon';

/**
 * How much of a shape is left from how many metres away on, and how far it may be off, as a share of its size. The
 * shapes are fine enough for a close look, and there may be a hundred cats around.
 */
const LEVELS = [
  { from: 0, share: 1, error: 0, lines: true },
  // From here on, nobody can tell it from all of them
  { from: 4, share: 0.4, error: 0.004, lines: true },
  { from: 7.5, share: 0.25, error: 0.01, lines: true },
  { from: 18, share: 0.06, error: 0.03, lines: true },
  // There's nothing to see of the lines anymore
  { from: 34, share: 0.06, error: 0.03, lines: false },
] as const;
type Level = (typeof LEVELS)[number];
/** How much closer someone has to come again for more, for nobody to go back and forth, as a share of the distance. */
const LINGERS = 0.9;
/** How much closer all of this is in a crowd. */
const CROWDED = 0.6;
/** Too few triangles to save any, */
const FEW = 200;
/** also for what there are many copies of. */
const FEW_COPIED = 60;

/** Which level is right for something this far away, that has had `before` until now. In a crowd they begin closer. */
export function levelAt(away: number, before: number, crowded: boolean) {
  const distance = crowded ? away / CROWDED : away;
  const level = LEVELS.findLastIndex(({ from }) => distance >= from);
  if (level >= before) return level;
  return LEVELS.findLastIndex(({ from }) => distance >= from * LINGERS);
}

/** What the simpler shapes of one are made for, or null for those that are still being made. */
const simpler = new WeakMap<THREE.BufferGeometry, Map<string, THREE.BufferGeometry | null>>();
/** The one that a simpler one was made of. */
const originals = new WeakMap<THREE.BufferGeometry, THREE.BufferGeometry>();

/** Makes simpler shapes next to the game, as a large one takes longer than a frame does. */
let worker: Worker | null = null;
/** What to do with each of them once it's there. */
const waiting = new Map<number, (index: SimplerIndex['index']) => void>();
let lastId = 0;

/** How many simpler shapes are still being made. */
export const shapesWaiting = () => waiting.size;

function startWorker() {
  const started = new Worker(new URL('./simpler-worker.ts', import.meta.url), { type: 'module' });
  started.onmessage = ({ data: { id, index } }: MessageEvent<SimplerIndex>) => {
    waiting.get(id)?.(index);
    waiting.delete(id);
  };
  return started;
}

/** The shape made simpler, or null while it's still being made. */
function simplerShape(
  shape: THREE.BufferGeometry,
  key: string,
  task: () => Omit<SimpleTask, 'id' | 'position' | 'index'>,
) {
  const made = simpler.get(shape) ?? new Map<string, THREE.BufferGeometry | null>();
  const known = made.get(key);
  if (known !== undefined) return known;
  const position = shape.getAttribute('position');
  if (!shape.index || !(position.array instanceof Float32Array)) return shape;
  made.set(key, null);
  simpler.set(shape, made);
  const id = ++lastId;
  waiting.set(id, (index) => {
    // Nobody needs it anymore
    if (simpler.get(shape) !== made) return;
    const less = withTriangles(shape, index);
    originals.set(less, shape);
    made.set(key, less);
  });
  worker ??= startWorker();
  worker.postMessage({ id, position: position.array, index: shape.index.array, ...task() } satisfies SimpleTask);
  return null;
}

/** What knows how far each corner of a head is from where a color begins, in metres, */
const COLORS = 'zones';
/** how close to there it matters, */
const COLOR_EDGE = 0.02;
/** and how much worse it is to move such an edge than the shape itself. Less than 2, and ears far away lose theirs. */
const COLOR_WEIGHT = 4;

/** What a corner knows, for the worker. */
function seenOf(shape: THREE.BufferGeometry, name: string): Pick<Seen, 'array' | 'itemSize' | 'normalized'>[] {
  if (!shape.hasAttribute(name)) return [];
  const { array, itemSize, normalized } = shape.getAttribute(name);
  return [{ array, itemSize, normalized }];
}

/** The same corners, joined by other triangles. */
function withTriangles(shape: THREE.BufferGeometry, index: SimplerIndex['index']) {
  const less = new THREE.BufferGeometry();
  for (const [name, attribute] of Object.entries(shape.attributes)) less.setAttribute(name, attribute);
  less.morphAttributes = shape.morphAttributes;
  less.morphTargetsRelative = shape.morphTargetsRelative;
  less.boundingSphere = shape.boundingSphere;
  less.setIndex(new THREE.BufferAttribute(index, 1));
  return less;
}

/** How much of the world a pixel covers a metre away from the camera, in metres. */
let pixel = 0;
/** The same for those the picture is really drawn with. */
let drawnPixel = 0;
/** The same on a usual screen, 1080 pixels high, which all distances for details are meant for. */
const USUAL_PIXEL = (2 * Math.tan(THREE.MathUtils.degToRad(FIELD_OF_VIEW.usual / 2))) / 1080;

/**
 * At the start of every frame, with the camera and how many pixels high the picture is. On phones and other fine
 * screens that's the larger pixels that pages are measured in, as nobody can make out more than those. `drawn` is how
 * many it's really drawn with, for the pictures on characters: blurred ones would show.
 */
export function startDetail({ fov }: THREE.PerspectiveCamera, height: number, drawn = height) {
  const high = 2 * Math.tan(THREE.MathUtils.degToRad(fov / 2));
  pixel = high / height;
  drawnPixel = high / drawn;
}

/** How much of the world a pixel covers this far away, in metres. */
export const pixelAt = (away: number) => away * pixel;

/** How far away something looks as small on a usual screen, as it does from here on this one. Never closer than it is. */
export const seenFrom = (away: number) => away * Math.max(1, pixel / USUAL_PIXEL);

/** The shape with the details of a level, or null while it's still being made. */
function shapeFor(shown: THREE.BufferGeometry, { share, error }: Level) {
  const shape = originals.get(shown) ?? shown;
  if (share === 1 || !shape.index || shape.index.count < FEW * 3) return shape;
  return simplerShape(shape, `share ${share}`, () => ({
    share,
    error,
    isAbsolute: false,
    seen: seenOf(shape, COLORS).map((seen) => ({ ...seen, weight: COLOR_WEIGHT, most: COLOR_EDGE })),
  }));
}

/** From this level on, shadows look the same. */
const SHADOW_LEVEL = 2;
/** What a shape's shadow is drawn with: a simpler one, once there was time to make it. */
export const shadowShape = (shown: THREE.BufferGeometry) =>
  originals.has(shown) ? shown : (shapeFor(shown, LEVELS[SHADOW_LEVEL]) ?? shown);

/** How far off a shape may be, in metres, from the finest to the coarsest. */
const ERRORS = [0, 0.005, 0.015, 0.04, 0.15] as const;
/** The same for shadows, which are never finer than that. */
export const SHADOW_ERROR = 0.015;

/** A shape with the details of a level, or null while it's still being made. */
export const detailedShape = (shape: THREE.BufferGeometry, level: number) =>
  shapeFor(shape, LEVELS[level] ?? LEVELS[0]);
/** How much is left of a shape at a level: the same for some of them. */
export const shareAt = (level: number) => (LEVELS[level] ?? LEVELS[0]).share;
/** How fine the pictures of whoever is far away are: see `finenessAt`. */
export const FAR_AWAY = 1 / 4;
const FINENESSES = [FAR_AWAY, 1 / 2, 1] as const;
/** How many pixels a metre of a character's face has in its finest pictures, and how many of them each one on the screen needs. */
const FACE = { pixels: 1700, each: 1.5 };
/** How many of the pixels of its pictures a character needs this far away, in metres, as a share in both directions. */
export function finenessAt(away: number) {
  const needed = FACE.each / (Math.max(away, 0.01) * drawnPixel * FACE.pixels);
  return FINENESSES.find((fineness) => fineness >= needed) ?? 1;
}
/** Whether there are lines at a level. */
export const hasLines = (level: number) => (LEVELS[level] ?? LEVELS[0]).lines;

/** The coarsest of them that nobody can tell from the real shape where a pixel covers this many metres. */
export const errorFor = (pixel: number) => ERRORS.findLast((error) => error <= pixel) ?? 0;
/** The same for something that is this far off already. */
export function nextError(pixel: number, before: number) {
  const error = errorFor(pixel);
  return error < before ? errorFor(pixel / LINGERS) : error;
}

/**
 * How far off a shape counts as, in metres, where its normals or its colors are off by 1. The light and the snow go by
 * normals. Shadows need neither.
 */
const LOOKS = { normal: 0.1, color: 0.3 };

/**
 * The shape with as few triangles as it takes to be off by no more than this, in metres, for the picture or only for
 * shadows. Null while it's still being made.
 */
export function shapeWithin(shape: THREE.BufferGeometry, error: number, use: 'picture' | 'shadow') {
  if (error === 0 || !shape.index || shape.index.count < FEW_COPIED * 3) return shape;
  return simplerShape(shape, `${use} ${error}`, () => ({
    share: 0,
    error,
    isAbsolute: true,
    seen:
      use === 'shadow'
        ? []
        : Object.entries(LOOKS).flatMap(([name, weight]) =>
            seenOf(shape, name).map((seen) => ({ ...seen, weight, most: Infinity })),
          ),
  }));
}

/** Lets go of all the simpler ones. */
export function disposeWithin(shape: THREE.BufferGeometry) {
  for (const less of simpler.get(shape)?.values() ?? []) if (less !== shape) less?.dispose();
  simpler.delete(shape);
}

/** Gives everything below an object the details of a level, except for what has its own. Whether all of it was ready. */
export function setDetail(root: THREE.Object3D, number: number) {
  const level = LEVELS[number] ?? LEVELS[0];
  let isDone = true;
  root.traverse((object) => {
    if (!(object instanceof THREE.Mesh) || object instanceof THREE.InstancedMesh || object.userData.ownDetail) return;
    const mesh: THREE.Mesh = object;
    if (isLine(mesh)) mesh.layers.mask = Number(level.lines);
    const shape = shapeFor(mesh.geometry, level);
    if (shape) mesh.geometry = shape;
    else isDone = false;
  });
  return isDone;
}
