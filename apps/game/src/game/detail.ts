import * as THREE from 'three';
import type { MeshoptSimplifier } from 'three/addons/libs/meshopt_simplifier.module.js';

import { isLine } from './toon';

/**
 * How much of a shape is left from how many metres away on, and how far it may be off, as a share of its size. The
 * shapes are fine enough for a close look, and there may be a hundred cats around.
 */
const LEVELS = [
  { from: 0, share: 1, error: 0, lines: true },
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
/** and how many ms of every frame there are for making simpler shapes. */
const PATIENCE = 4;

/** Which level is right for something this far away, that has had `before` until now. In a crowd they begin closer. */
export function levelAt(away: number, before: number, crowded: boolean) {
  const distance = crowded ? away / CROWDED : away;
  const level = LEVELS.findLastIndex(({ from }) => distance >= from);
  if (level >= before) return level;
  return LEVELS.findLastIndex(({ from }) => distance >= from * LINGERS);
}

/** By how much of the shape is left. */
const simpler = new WeakMap<THREE.BufferGeometry, Map<number, THREE.BufferGeometry>>();
/** The one that a simpler one was made of. */
const originals = new WeakMap<THREE.BufferGeometry, THREE.BufferGeometry>();

let simplifier: typeof MeshoptSimplifier | null = null;
void import('three/addons/libs/meshopt_simplifier.module.js').then(async (module) => {
  await module.MeshoptSimplifier.ready;
  simplifier = module.MeshoptSimplifier;
});

/** What knows how far each corner of a head is from where a color begins, in metres, */
const COLORS = 'zones';
/** how close to there it matters, */
const COLOR_EDGE = 0.02;
/** and how much worse it is to move such an edge than the shape itself. Less than 2, and ears far away lose theirs. */
const COLOR_WEIGHT = 4;

/** How far each corner is from an edge between two colors, or nothing for shapes without any. */
function colorEdges(shape: THREE.BufferGeometry) {
  if (!shape.hasAttribute(COLORS)) return null;
  const { array, itemSize } = shape.getAttribute(COLORS);
  const edges = Float32Array.from(array, (away) => THREE.MathUtils.clamp(away, -COLOR_EDGE, COLOR_EDGE));
  return { edges, itemSize };
}

/** Joins the same corners with fewer triangles, so what each corner knows stays right. */
function simplify(shape: THREE.BufferGeometry, { share, error }: Level) {
  const position = shape.getAttribute('position');
  if (!simplifier || !shape.index || !(position.array instanceof Float32Array)) return shape;
  const target = Math.floor(shape.index.count * share);
  const count = target - (target % 3);
  const all = new Uint32Array(shape.index.array);
  const colors = colorEdges(shape);
  const [index] = colors
    ? simplifier.simplifyWithAttributes(
        all,
        position.array,
        3,
        colors.edges,
        colors.itemSize,
        Array.from({ length: colors.itemSize }, () => COLOR_WEIGHT),
        null,
        count,
        error,
        ['LockBorder'],
      )
    : simplifier.simplify(all, position.array, 3, count, error, ['LockBorder']);
  const less = new THREE.BufferGeometry();
  for (const [name, attribute] of Object.entries(shape.attributes)) less.setAttribute(name, attribute);
  less.morphAttributes = shape.morphAttributes;
  less.morphTargetsRelative = shape.morphTargetsRelative;
  less.boundingSphere = shape.boundingSphere;
  less.setIndex([...index]);
  return less;
}

/** When the time for this frame is over, on the browser's clock. */
let until = 0;
export function startDetail(now: number) {
  until = now + PATIENCE;
}

/** The shape with the details of a level, or null if there's no time left to make it right now. */
function shapeFor(shown: THREE.BufferGeometry, level: Level) {
  const shape = originals.get(shown) ?? shown;
  if (level.share === 1 || !shape.index || shape.index.count < FEW * 3) return shape;
  const made = simpler.get(shape) ?? new Map<number, THREE.BufferGeometry>();
  const known = made.get(level.share);
  if (known) return known;
  if (!simplifier || performance.now() > until) return null;
  const less = simplify(shape, level);
  made.set(level.share, less);
  simpler.set(shape, made);
  originals.set(less, shape);
  return less;
}

/** From this level on, shadows look the same. */
const SHADOW_LEVEL = 1;
/** What a shape's shadow is drawn with: a simpler one, once there was time to make it. */
export const shadowShape = (shown: THREE.BufferGeometry) =>
  originals.has(shown) ? shown : (shapeFor(shown, LEVELS[SHADOW_LEVEL]) ?? shown);

/** Gives everything below an object the details of a level. Whether all of it was ready. */
export function setDetail(root: THREE.Object3D, number: number) {
  const level = LEVELS[number] ?? LEVELS[0];
  let isDone = true;
  root.traverse((object) => {
    if (!(object instanceof THREE.Mesh) || object instanceof THREE.InstancedMesh) return;
    const mesh: THREE.Mesh = object;
    if (isLine(mesh)) mesh.layers.mask = Number(level.lines);
    const shape = shapeFor(mesh.geometry, level);
    if (shape) mesh.geometry = shape;
    else isDone = false;
  });
  return isDone;
}
