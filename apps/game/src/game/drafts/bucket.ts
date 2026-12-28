import * as THREE from 'three';

import { FOOT, inkBelow } from '../bands';
import { SKULL } from '../cat-shapes';
import { ball, cut, join, stick, type Field } from '../sculpt';
import { grow, piece, sculptOnHead, thinLine, union } from '../sewing';
import { abs, atan2, band, cos, hypot, max, min, NO_LINE, PI, reach, sin } from './kit';

/** DRAFTS: a bucket hat, which covers the head as the game's own caps do. */
export function addCovering(covering: object, ears: object) {
  const [EDGE, SLOPE] = [0.205, 0.24];
  /** Its brim hangs down softly all around, a little wavy. */
  const height = (x: number, z: number) => {
    const out = hypot(x, z * 1.04);
    return EDGE + z * SLOPE - max(0, out - 0.255) * 0.84 + sin(atan2(x, z) * 5) * 0.03 * max(0, out - 0.26);
  };
  const flat: Field = (x, y, z) => (abs(y - height(x, z)) - 0.004) * 0.84;
  const brim: Field = (x, y, z) => {
    const [across, up] = [hypot(x, z * 1.04) - 0.375, flat(x, y, z)];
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
  const whole = join(0.03, brim, crown);
  const WAYS = Array.from({ length: 28 }, (_, i) => (i / 28) * PI * 2);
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
    return band(whole, spots, { half: 0.018, thick: 0.008, isClosed: true, line: FOOT });
  };
  /** On top of its brim, so far out. */
  const ring = (out: number, by = 0) =>
    WAYS.map((angle) => {
      const [x, z] = [sin(angle) * out, (cos(angle) * out) / 1.04];
      return new THREE.Vector3(x, height(x, z) + by, z);
    });
  const EDGE_OUT = 0.388;
  /** Its brim has one even line below it, instead of its own from below, which has teeth. */
  const hat = () => {
    const geometry = sculptOnHead(whole, 0.0105);
    const [position, fold] = [geometry.getAttribute('position'), geometry.getAttribute('fold')];
    for (let i = 0; i < position.count; i++) {
      const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
      if (y < height(x, z) - 0.006 && hypot(x, z * 1.04) < EDGE_OUT - 0.008) fold.setX(i, NO_LINE);
    }
    return geometry;
  };
  Object.assign(covering, {
    bucket: {
      field: union(brim, crown),
      edge: [EDGE, SLOPE],
      // Its brim comes further down than others do
      ears: { ...ears, dog: { size: 0.9, down: 0.22 }, monkey: { size: 1, down: 0.08 } },
      pieces: (): THREE.BufferGeometry[] => [
        piece(hat(), 'printed'),
        inkBelow(ring(EDGE_OUT, -0.013), 0.014),
        piece(thinLine(ribbon(), 0.75), 'mark'),
        piece(
          thinLine(
            band(whole, ring(0.325, 0.021), { half: 0.0042, thick: 0.0025, isClosed: true, sink: 0.002 }),
            NO_LINE,
          ),
          'dark',
        ),
      ],
    },
  });
}
