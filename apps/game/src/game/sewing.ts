import * as THREE from 'three';

import { painted } from './painted';
import { cut, markFolds, measure, sculpt, type Field, type Vector } from './sculpt';
import { OUTLINE_WIDTH } from './toon';

/** What hats, glasses and clothes are put together from. */

/** How the fabric's paint treats a part. The numbers are the ones its shader knows. */
export const DYES = { own: 0, printed: 1, mark: 2, woven: 3, plain: 4, dark: 5, ribbed: 6 } as const;

const { abs, cos, min, PI, sin } = Math;
export const CREAM = '#fffaf0';
export const INK = '#33242e';
export const GOLD = '#f7bd35';

export const grow =
  (field: Field, by: number): Field =>
  (x, y, z) =>
    field(x, y, z) - by;
/** Only what's within all the others too, with soft edges: a line around a sharp one gets ragged. */
export const keep = (field: Field, ...only: Field[]): Field =>
  only.reduce((kept, other) => cut(0.012, kept, (x, y, z) => -other(x, y, z)), field);
export const union =
  (...fields: Field[]): Field =>
  (x, y, z) =>
    min(...fields.map((field) => field(x, y, z)));
/** What's left between two heights, with soft edges. `dip` is how much lower the upper one is, by how far ahead. */
export const between = (field: Field, low: number, high: number, melt = 0.012, dip = (_z: number) => 0) =>
  cut(
    melt,
    cut(melt, field, (_, y) => y - low),
    (_, y, z) => high - dip(z) - y,
  );

/** One piece in one color. `color` is for those that keep their own, whatever the player picks. */
export function piece(geometry: THREE.BufferGeometry, dye: keyof typeof DYES, color = CREAM) {
  geometry.deleteAttribute('uv');
  if (!geometry.hasAttribute('fold')) measure(geometry, 'fold', () => 0);
  measure(geometry, 'dye', () => DYES[dye]);
  return painted(geometry, color);
}

/**
 * Cuts a shape in two along a height, for a band around it in another color with a straight edge. Another shape on top of it
 * would come out of it in bits along its edge.
 */
export function cutAt(
  geometry: THREE.BufferGeometry,
  height: number,
): [below: THREE.BufferGeometry, above: THREE.BufferGeometry] {
  const names = Object.keys(geometry.attributes);
  const sizes = names.map((name) => geometry.getAttribute(name).itemSize);
  const position = geometry.getAttribute('position');
  const corners = Array.from({ length: position.count }, (_, i) =>
    names.flatMap((name, n) =>
      Array.from({ length: sizes[n]! }, (__, k) => geometry.getAttribute(name).getComponent(i, k)),
    ),
  );
  const up = names.slice(0, names.indexOf('position')).reduce((sum, _, n) => sum + sizes[n]!, 1);
  const index = Array.from(geometry.index!.array);
  const between = new Map<string, number>();
  /** The corner where an edge crosses the height, the same one for both triangles next to it. */
  const crossing = (a: number, b: number) => {
    const [from, to] = a < b ? [a, b] : [b, a];
    const name = `${from} ${to}`;
    let found = between.get(name);
    if (found === undefined) {
      const share = (height - corners[from]![up]!) / (corners[to]![up]! - corners[from]![up]!);
      found = corners.push(corners[from]!.map((value, k) => value + (corners[to]![k]! - value) * share)) - 1;
      between.set(name, found);
    }
    return found;
  };
  const halves = [-1, 1].map((side) => {
    const kept: number[] = [];
    for (let i = 0; i < index.length; i += 3) {
      const shape = index.slice(i, i + 3).flatMap((a, k) => {
        const b = index[i + ((k + 1) % 3)]!;
        const [here, next] = [(corners[a]![up]! - height) * side > 0, (corners[b]![up]! - height) * side > 0];
        return [...(here ? [a] : []), ...(here !== next ? [crossing(a, b)] : [])];
      });
      for (let k = 2; k < shape.length; k++) kept.push(shape[0]!, shape[k - 1]!, shape[k]!);
    }
    const used = [...new Set(kept)];
    const place = new Map(used.map((corner, i) => [corner, i]));
    const half = new THREE.BufferGeometry();
    let from = 0;
    names.forEach((name, n) => {
      const values = used.flatMap((corner) => corners[corner]!.slice(from, from + sizes[n]!));
      half.setAttribute(name, new THREE.BufferAttribute(new Float32Array(values), sizes[n]!));
      from += sizes[n]!;
    });
    return half.setIndex(kept.map((corner) => place.get(corner)!));
  });
  return [halves[0]!, halves[1]!];
}

/** This much of a fold has no line, and any more is a strip of ink. */
export const NO_LINE = 0.94;
/** Tiny ones don't need a line as thick as the rest. */
export const thinLine = (geometry: THREE.BufferGeometry, share = 0.5) => measure(geometry, 'fold', () => share);

/** Something flat sewn on, in another color: a line would only be there in bits. */
export const patch = (geometry: THREE.BufferGeometry) => piece(thinLine(geometry, 1), 'dark');

/**
 * The line along where something ends that lies on something else: usual lines are a bigger shape of which only the far side is
 * drawn, and there that's hidden by what it lies on. This is a strip of ink next to its edge instead, `by` metres above what's
 * below it. It's inside out, so what draws lines draws it, and nothing else.
 */
export function rim(
  around: Field,
  below: Field,
  by: number,
  low: Vector,
  high: Vector,
  cell = 0.0125,
  width = OUTLINE_WIDTH,
) {
  const strip = sculpt(
    cut(0.003, grow(below, by), (x, y, z) => width - around(x, y, z)),
    low,
    high,
    // Its edges get wavy where it's hardly wider than a cell
    cell / 2,
  );
  const [position, normal] = [strip.getAttribute('position'), strip.getAttribute('normal')];
  const isHidden = Array.from({ length: position.count }, (_, i) => {
    const spot = [position.getX(i), position.getY(i), position.getZ(i)] as const;
    // Lines aren't moved back where they face down
    normal.setXYZ(i, 0, -1, 0);
    return around(...spot) < -0.0015 || below(...spot) < 0;
  });
  const index = Array.from(strip.index?.array ?? []);
  const seen: number[] = [];
  for (let i = 0; i < index.length; i += 3) {
    const [a, b, c] = index.slice(i, i + 3) as [number, number, number];
    if (!(isHidden[a] && isHidden[b] && isHidden[c])) seen.push(a, c, b);
  }
  return piece(thinLine(strip.setIndex(seen), 1), 'own', INK);
}

const AHEAD = new THREE.Vector3(0, 0, 1);
export const dot = (at: THREE.Vector3, out: THREE.Vector3, [wide, thick]: readonly [number, number]) =>
  thinLine(
    new THREE.SphereGeometry(1, 18, 12)
      .scale(wide, wide, thick)
      .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(AHEAD, out))
      .translate(at.x, at.y, at.z),
  );
/**
 * A button: a dot on a dark one that's a little wider. A usual line would cover half of it wherever there are too few corners left for
 * it to be round.
 */
export function button(
  at: THREE.Vector3,
  out: THREE.Vector3,
  [wide, thick]: readonly [number, number],
  dye: Parameters<typeof piece>[1],
  color = CREAM,
) {
  const round = (size: number, high: number, by: number) =>
    new THREE.SphereGeometry(1, 10, 6)
      .rotateX(PI / 2)
      .scale(size, size, high)
      .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(AHEAD, out))
      .translate(at.x + out.x * by, at.y + out.y * by, at.z + out.z * by);
  return [
    piece(thinLine(round(wide, thick, 0.002), NO_LINE), dye, color),
    piece(thinLine(round(wide + BUTTON_LINE, thick * 0.6, 0), 1), 'own', INK),
  ];
}
const BUTTON_LINE = 0.005;

/** Something long and thin through some spots, in metres from its middle to its side. */
export const wire = (spots: THREE.Vector3[], thick: number, isClosed = false, steps = spots.length * 4) =>
  thinLine(
    new THREE.TubeGeometry(new THREE.CatmullRomCurve3(spots, isClosed, 'centripetal'), steps, thick, 6, isClosed),
    0.6,
  );

const slope = new THREE.Vector3();
/** The closest place that is `by` metres above a shape, and which way is out there. */
export function onto(field: Field, spot: THREE.Vector3, by: number) {
  const at = spot.clone();
  const e = 0.002;
  for (let i = 0; i < 12; i++) {
    const { x, y, z } = at;
    slope
      .set(
        field(x + e, y, z) - field(x - e, y, z),
        field(x, y + e, z) - field(x, y - e, z),
        field(x, y, z + e) - field(x, y, z - e),
      )
      .divideScalar(e * 2);
    at.addScaledVector(slope, (by - field(x, y, z)) / Math.max(0.25, slope.lengthSq()));
  }
  return { at, out: slope.clone().normalize() };
}

/** A direction from the middle of the head, in degrees: around to the left from the front, and up. */
export const towards = (around: number, up: number) =>
  new THREE.Vector3().setFromSphericalCoords(1, ((90 - up) * PI) / 180, (around * PI) / 180);

/** What stands on a head or in it is as big as this at most, in metres from its middle. */
export const sculptOnHead = (field: Field, cell = 0.0125, top = 0.56) =>
  markFolds(sculpt(field, [-0.5, -0.14, -0.5], [0.5, top, 0.5], cell), field);

/** A place on a head to make something for as if it stood upright there: leaning ahead, in radians. */
export class Seat {
  constructor(
    readonly at: THREE.Vector3,
    readonly lean: number,
  ) {}

  /** The shape as it is on the head. */
  placed(field: Field): Field {
    const { at, lean } = this;
    const [up, ahead] = [cos(lean), sin(lean)];
    return (x, y, z) => {
      const [dy, dz] = [y - at.y, z - at.z];
      return field(x - at.x, dy * up + dz * ahead, dz * up - dy * ahead);
    };
  }

  place<Shape extends THREE.BufferGeometry | THREE.Vector3>(shape: Shape): Shape {
    if (shape instanceof THREE.Vector3) shape.applyAxisAngle(new THREE.Vector3(1, 0, 0), this.lean).add(this.at);
    else shape.rotateX(this.lean).translate(this.at.x, this.at.y, this.at.z);
    return shape;
  }

  /** Made upright within `low` and `high`, and then put there. */
  sculpt(field: Field, low: Vector, high: Vector, cell: number) {
    return this.place(markFolds(sculpt(field, low, high, cell), field));
  }
}

/** A round one of soft wool, with tufts so wide that it stays round. */
export const bobble =
  ([cx, cy, cz]: Vector, size: number): Field =>
  (x, y, z) =>
    Math.hypot(x - cx, y - cy, z - cz) - size - (sin(x * 62) + sin(y * 62 + 1) + sin(z * 62)) * 0.03 * size;
/** From 0 to 1 and back, so many times around, with a point where it's 1. */
export const spikes = (angle: number, times: number) => 1 - abs(sin((angle * times) / 2));
