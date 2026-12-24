/** Where something is on the screen, in pixels. */
export type Box = Pick<DOMRect, 'left' | 'right' | 'top' | 'bottom'>;

export type Direction = 'up' | 'down' | 'left' | 'right';

/** How much worse it is to be off to the side than to be further away. */
const ASIDE = 3;

/** Which of the boxes is the next one in a direction, or -1 if there is none. */
export function nearest(from: Box, boxes: readonly Box[], direction: Direction) {
  // Turned until the direction is to the right
  const turned = ({ left, right, top, bottom }: Box) => {
    switch (direction) {
      case 'right':
        return { near: left, far: right, low: top, high: bottom };
      case 'left':
        return { near: -right, far: -left, low: top, high: bottom };
      case 'down':
        return { near: top, far: bottom, low: left, high: right };
      case 'up':
        return { near: -bottom, far: -top, low: left, high: right };
    }
  };
  const start = turned(from);
  let best = -1;
  let least = Infinity;
  boxes.forEach((box, i) => {
    const { near, far, low, high } = turned(box);
    // Only what's past the middle of where we are
    if (near + far <= start.near + start.far + 1 || near < (start.near + start.far) / 2) return;
    const ahead = Math.max(0, near - start.far);
    const aside = Math.max(0, low - start.high, start.low - high);
    const middles = Math.abs(low + high - start.low - start.high) / 2;
    const cost = ahead + aside * ASIDE + middles * 0.1;
    if (cost >= least) return;
    least = cost;
    best = i;
  });
  return best;
}
