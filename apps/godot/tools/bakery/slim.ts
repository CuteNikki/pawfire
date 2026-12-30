// What makes converted shapes cheap to draw: leaves out what nobody can see, and joins the rest with as few triangles as it takes
// to be off by no more than a few millimetres.
export type Field = (x: number, y: number, z: number) => number;
interface Shape {
  getAttribute(name: string): { array: ArrayLike<number>; count: number };
  index: { array: ArrayLike<number> };
}
/** How far off a shape may be where one of these numbers of a corner is off by 1, in metres. Colors have edges, light hasn't. */
const WEIGHTS = { normal: 0.03, own: 0.004, fold: 0.004 };
/** How close to an edge between two colors of fur it matters, in metres, and how much worse it is to move that than the shape. */
const EDGE = { near: 0.02, weight: 1 };
/** Arms bend, for which they need corners all along: how far their middle is off the line at most, and where the paw begins, in metres. */
const ARM = { pieces: [1, 7], bend: 0.2, wrist: -0.12 };
/** How close to a line that fur comes out of cloth at it matters, in metres, and how much worse it is to move that than the shape. */
const COMES_OUT = { near: 0.02, weight: 2 };
/** So does cloth that hangs, less far. */
const CLOTH_BENDS = 0.07;
/** And around whoever wears it: a flat hem would be joined right across from one side to the other, and cut through the legs of someone who sits. */
const HEM_BENDS = 0.1;
const HEM_WIDE = 0.25;
const { MeshoptSimplifier } = await import(
  `${import.meta.dir}/../node_modules/three/examples/jsm/libs/meshopt_simplifier.module.js`
);
await MeshoptSimplifier.ready;

/** The triangles that have a corner that isn't hidden. */
export function seenOf(index: ArrayLike<number>, isHidden: (corner: number) => boolean) {
  const seen: number[] = [];
  for (let k = 0; k < index.length; k += 3) {
    const three = [index[k]!, index[k + 1]!, index[k + 2]!];
    if (!three.every(isHidden)) seen.push(...three);
  }
  return Uint32Array.from(seen);
}

/**
 * As few triangles as it takes, for shapes that are off by `error` metres at most. `hangs` is how far down cloth each corner is,
 * from 0 to 1, `covers` how far outside of things that it comes out of, and `care` how much more it matters there how round it is.
 */
export function slim(
  shape: Shape,
  index: Uint32Array,
  error: number,
  hangs?: (corner: number) => number,
  covers: Field[] = [],
  care: (x: number, y: number, z: number) => number = () => 1,
) {
  const position = Float32Array.from(shape.getAttribute('position').array);
  const count = position.length / 3;
  const [normal, own, fold, piece] = ['normal', 'own', 'fold', 'piece'].map(
    (name) => shape.getAttribute(name).array,
  ) as [ArrayLike<number>, ArrayLike<number>, ArrayLike<number>, ArrayLike<number>];
  const each = 9 + covers.length;
  const known = new Float32Array(count * each);
  for (let i = 0; i < count; i++) {
    // Only heads have edges between colors in between their corners
    const isHead = piece[i] === 2;
    const spot = [position[i * 3]!, position[i * 3 + 1]!, position[i * 3 + 2]!] as const;
    const round = WEIGHTS.normal * care(...spot);
    for (let k = 0; k < 3; k++) {
      known[i * each + k] = normal[i * 3 + k]! * round;
      known[i * each + 3 + k] = isHead
        ? Math.max(-EDGE.near, Math.min(EDGE.near, own[i * 4 + k]!)) * EDGE.weight
        : own[i * 4 + k]! * WEIGHTS.own;
    }
    known[i * each + 6] = fold[i]! * WEIGHTS.fold;
    const along = ARM.pieces.includes(piece[i]!) ? Math.min(1, Math.max(0, position[i * 3 + 1]! / ARM.wrist)) : 0;
    const down = hangs?.(i) ?? 0;
    known[i * each + 7] = 4 * along * (1 - along) * ARM.bend + 4 * down * (1 - down) * CLOTH_BENDS;
    known[i * each + 8] = ((down * (spot[0] ** 2 + spot[2] ** 2)) / HEM_WIDE) * HEM_BENDS;
    covers.forEach(
      (field, k) =>
        (known[i * each + 9 + k] =
          Math.max(-COMES_OUT.near, Math.min(COMES_OUT.near, field(...spot))) * COMES_OUT.weight),
    );
  }
  // It measures those as a share of the size of the shape
  const size = MeshoptSimplifier.getScale(position, 3);
  return MeshoptSimplifier.simplifyWithAttributes(
    index,
    position,
    3,
    known,
    each,
    Array(each).fill(1 / size),
    null,
    0,
    error,
    ['ErrorAbsolute'],
  )[0] as Uint32Array;
}
