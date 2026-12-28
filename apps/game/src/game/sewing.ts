import * as THREE from 'three';

import { painted } from './painted';
import { cut, markFolds, measure, sculpt, type Field, type Vector } from './sculpt';

/** What hats, glasses and clothes are put together from. */

/** How the fabric's paint treats a part. The numbers are the ones its shader knows. */
export const DYES = { own: 0, printed: 1, mark: 2, woven: 3, plain: 4, dark: 5 } as const;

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
/** What's left between two heights, with soft edges. */
export const between = (field: Field, low: number, high: number, melt = 0.012) =>
  cut(
    melt,
    cut(melt, field, (_, y) => y - low),
    (_, y) => high - y,
  );

/** One piece in one color. `color` is for those that keep their own, whatever the player picks. */
export function piece(geometry: THREE.BufferGeometry, dye: keyof typeof DYES, color = CREAM) {
  geometry.deleteAttribute('uv');
  if (!geometry.hasAttribute('fold')) measure(geometry, 'fold', () => 0);
  measure(geometry, 'dye', () => DYES[dye]);
  return painted(geometry, color);
}

/** Tiny ones don't need a line as thick as the rest. */
export const thinLine = (geometry: THREE.BufferGeometry, share = 0.5) => measure(geometry, 'fold', () => share);

/** Something flat sewn on, in another color: a line would only be there in bits. */
export const patch = (geometry: THREE.BufferGeometry) => piece(thinLine(geometry, 1), 'dark');

const AHEAD = new THREE.Vector3(0, 0, 1);
export const dot = (at: THREE.Vector3, out: THREE.Vector3, [wide, thick]: readonly [number, number]) =>
  thinLine(
    new THREE.SphereGeometry(1, 18, 12)
      .scale(wide, wide, thick)
      .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(AHEAD, out))
      .translate(at.x, at.y, at.z),
  );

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

/** Uneven like fluff. */
export const fluff = (x: number, y: number, z: number) => (sin(x * 95) + sin(y * 95) + sin(z * 95)) * 0.0035;
/** From 0 to 1 and back, so many times around, with a point where it's 1. */
export const spikes = (angle: number, times: number) => 1 - abs(sin((angle * times) / 2));
