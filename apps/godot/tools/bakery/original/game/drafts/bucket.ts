import * as THREE from 'three';

import { made } from '../bands';
import { SKULL } from '../cat-shapes';
import { ball, cut, join, stick, type Field } from '../sculpt';
import { grow, onto, piece, thinLine, union } from '../sewing';
import type { HatShape } from '../wardrobe';
import { abs, at, atan2, band, cos, hypot, max, min, NO_LINE, PI, reach, sin, TURN } from './kit';

const RAD = PI / 180;
/** How high up its brim begins, and by how much more towards the front. */
const [EDGE, SLOPE] = [0.205, 0.24];
/** How far out its brim goes and how thick it is, from its middle to its outside. */
const [WIDE, THICK] = [0.375, 0.021];
/** It's a little wider than deep. */
const DEEP = 1.04;
/** Its brim hangs down softly all around, a little wavy. */
const height = (x: number, z: number) => {
  const out = hypot(x, z * DEEP);
  const over = max(0, out - 0.255);
  return EDGE + z * SLOPE - over * (0.6 + over * 2) + sin(atan2(x, z) * 5) * 0.02 * over;
};
type Rows = readonly [readonly number[], readonly number[], readonly number[]];
/** Rays to its top come from here, from straight up, as 1, to where its brim begins, closer to each other where it's round. */
const MIDDLE = new THREE.Vector3(0, 0.23, -0.02);
const UP: Rows = [
  [0.93, 0.8, 0.7, 0.63, 0.58, 0.54, 0.5, 0.46, 0.42, 0.37, 0.3, 0.2, 0.1, 0.02],
  [0.91, 0.68, 0.57, 0.49, 0.41, 0.3, 0.15, 0.02],
  [0.89, 0.51, 0.35, 0.05],
];
/** Further down it goes by how far out it is: along its brim, around its edge, by degrees, and back in below it, up to where there's a head. */
const FOOT_OUT = 0.262;
const OUT: Rows = [[0.275, 0.292, 0.315, 0.342, 0.362], [0.28, 0.33, 0.362], [0.3]];
const AROUND_EDGE: Rows = [
  [70, 40, 10, -20, -50, -80],
  [60, 10, -50],
  [40, -50],
];
const BACK_IN: Rows = [[0.355, 0.32, 0.27], [0.35, 0.27], [0.27]];
const COLUMNS = [60, 36, 20] as const;

/** A bucket hat, which covers the head as caps do. */
export function bucketHat(ears: HatShape['ears']): HatShape {
  const flat: Field = (x, y, z) => (abs(y - height(x, z)) - 0.004) * 0.84;
  const brim: Field = (x, y, z) => {
    const [across, up] = [hypot(x, z * DEEP) - WIDE, flat(x, y, z)];
    return (hypot(max(across, 0), max(up, 0)) + min(0, max(across, up)) - 0.017) * 0.95;
  };
  // Straight sides and an almost flat top with a round edge
  const crown = cut(
    0.02,
    cut(
      0.05,
      join(
        0.05,
        stick([0, 0.2, -0.02], [0, 0.4, -0.05], 0.235, 0.2),
        ball([0, 0.26, -0.02], [0.25, 0.16, 0.235]),
        grow(SKULL, 0.014),
      ),
      (_, y, z) => 0.4 - y - (z + 0.03) * 0.12,
    ),
    (x, y, z) => y - height(x, z),
  );
  // Round enough in between to go over the feet of a dog's ears
  const whole = join(0.085, brim, crown);
  /** So far out on its brim, or that much above it. */
  const onBrim = (angle: number, out: number, by = 0) => {
    const [x, z] = [sin(angle) * out, (cos(angle) * out) / DEEP];
    return new THREE.Vector3(x, height(x, z) + by, z);
  };
  const onCrown = (angle: number, up: number) => {
    const way = new THREE.Vector3(sin(angle) * cos(up), sin(up), cos(angle) * cos(up));
    let far = 0.4;
    for (let i = 0; i < 40; i++) {
      const spot = MIDDLE.clone().addScaledVector(way, far);
      far -= whole(spot.x, spot.y, spot.z) * 0.7;
    }
    return MIDDLE.clone().addScaledVector(way, far);
  };
  /** Rings around it from its top to its edge and in again below that: sculpted, its edge would be ragged, and so would the line there. */
  const hat = () => {
    const columns = at(COLUMNS);
    const corners: THREE.Vector3[] = [onCrown(0, PI / 2)];
    for (let i = 0; i < columns; i++) {
      const angle = (i / columns) * TURN;
      const foot = onBrim(angle, FOOT_OUT, THICK).sub(MIDDLE);
      const lowest = atan2(foot.y, hypot(foot.x, foot.z));
      corners.push(
        ...at(UP).map((up) => onCrown(angle, lowest + (PI / 2 - lowest) * up)),
        ...at(OUT).map((out) => onto(whole, onBrim(angle, out, THICK), 0).at),
        ...at(AROUND_EDGE).map((turn) =>
          onBrim(angle, WIDE + cos(turn * RAD) * THICK * 0.8, 0).setY(
            onBrim(angle, WIDE).y + sin(turn * RAD) * THICK - cos(turn * RAD) * THICK * 0.6,
          ),
        ),
        ...at(BACK_IN).map((out) => onBrim(angle, out, -THICK)),
      );
    }
    const rows = (corners.length - 1) / columns;
    // Only right at its edge there's a line below it
    const lined = rows - at(BACK_IN).length;
    const index: number[] = [];
    for (let i = 0; i < columns; i++) {
      const [one, next] = [1 + i * rows, 1 + ((i + 1) % columns) * rows];
      index.push(0, one, next);
      for (let k = 0; k < rows - 1; k++)
        index.push(one + k, one + k + 1, next + k + 1, one + k, next + k + 1, next + k);
    }
    return made(corners, index, undefined, (corner) => (corner && (corner - 1) % rows >= lined ? NO_LINE : 0));
  };
  const WAYS = Array.from({ length: 28 }, (_, i) => (i / 28) * TURN);
  /** Around the foot of its crown. */
  const ribbon = () => {
    const spots = WAYS.map((angle) => {
      let y = EDGE + 0.055;
      let spot = new THREE.Vector3();
      for (let i = 0; i < 6; i++) {
        const far = reach(whole, angle, y, 0, 1, -0.02);
        spot = new THREE.Vector3(sin(angle) * far, y, cos(angle) * far - 0.02);
        y = EDGE + 0.055 + spot.z * SLOPE;
      }
      return spot;
    });
    return band(whole, spots, { half: 0.018, thick: 0.006, isClosed: true });
  };
  const stitches = () =>
    band(
      whole,
      WAYS.map((angle) => onBrim(angle, 0.325, THICK)),
      { half: 0.0042, thick: 0.0025, isClosed: true, sink: 0.002 },
    );
  return {
    field: union(brim, crown),
    edge: [EDGE, SLOPE],
    ears,
    // What's sewn on has no line of its own, which would only be there in bits
    pieces: () => [
      piece(hat(), 'printed'),
      piece(thinLine(ribbon(), NO_LINE), 'mark'),
      piece(thinLine(stitches(), NO_LINE), 'dark'),
    ],
  };
}
