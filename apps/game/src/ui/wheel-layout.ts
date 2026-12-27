/** In the wheel's own pixels, from its middle. */
export interface Box {
  left: number;
  top: number;
  right: number;
  bottom: number;
}

/** The hole in the middle. */
export const INNER = 46;
/** What there should be between a name and the key beside it. */
const APART = 3;
/** How far a name moves for that, at most. */
const FARTHEST = 16;

const isNear = (a: Box, b: Box) =>
  a.left - APART < b.right && a.right + APART > b.left && a.top - APART < b.bottom && a.bottom + APART > b.top;

/** How far a box is from the middle. */
const distanceTo = ({ left, top, right, bottom }: Box) =>
  Math.hypot(Math.max(left, 0, -right), Math.max(top, 0, -bottom));

/** How far a slice's name has to go towards the middle so that it doesn't cover its key. `way` is where the slice is. */
export function closerFor(lines: readonly Box[], key: Box, [x, y]: readonly [number, number]) {
  for (let closer = 0; closer <= FARTHEST; closer++) {
    const moved = lines.map(({ left, top, right, bottom }) => ({
      left: left - x * closer,
      top: top - y * closer,
      right: right - x * closer,
      bottom: bottom - y * closer,
    }));
    if (moved.some((line) => distanceTo(line) < INNER)) return Math.max(0, closer - 1);
    if (!moved.some((line) => isNear(line, key))) return closer;
  }
  return FARTHEST;
}
