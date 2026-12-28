import * as THREE from 'three';

import { SKULL } from '../cat-shapes';
import { ball, cut, join, stick, type Field } from '../sculpt';
import { grow, piece, sculptOnHead, thinLine, union } from '../sewing';
import { abs, atan2, hypot, max, min, NO_LINE, sin } from './kit';

/** DRAFTS: a bucket hat, which covers the head as the game's own caps do. */
export function addCovering(covering: object, ears: object) {
  const [EDGE, SLOPE] = [0.205, 0.24];
  /** Its brim hangs down softly all around, a little wavy. */
  const height = (x: number, z: number) => {
    const out = hypot(x, z * 1.04);
    return EDGE + z * SLOPE - max(0, out - 0.2) * 0.62 + sin(atan2(x, z) * 5) * 0.03 * max(0, out - 0.26);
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
  const on = (by: number, only: Field) => cut(0.008, grow(whole, by), (x, y, z) => -only(x, y, z));
  const band = on(0.009, (_, y, z) => abs(y - EDGE - z * SLOPE - 0.055) - 0.019);
  const stitches = [0.3, 0.338].map((out) =>
    on(0.0055, (x, y, z) => max(abs(hypot(x, z * 1.04) - out) - 0.004, height(x, z) - y)),
  );
  Object.assign(covering, {
    bucket: {
      field: union(brim, crown),
      edge: [EDGE, SLOPE],
      // Its brim comes further down than others do
      ears: { ...ears, dog: { size: 0.95, down: 0.17 }, monkey: { size: 1, down: 0.08 } },
      pieces: (): THREE.BufferGeometry[] => [
        piece(sculptOnHead(whole, 0.0105), 'printed'),
        piece(thinLine(sculptOnHead(band, 0.0105), 0.6), 'mark'),
        ...stitches.map((one) => piece(thinLine(sculptOnHead(one, 0.0065), NO_LINE), 'dark')),
      ],
    },
  });
}
