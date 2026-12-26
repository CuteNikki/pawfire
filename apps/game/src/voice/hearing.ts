/** Up to where a voice is as loud as it gets. */
export const LOUD_UNTIL = 1.5;
/** From where the player gets voices, a bit before they can hear them, and until where those stay, further out than they hear. */
export const GETS = { from: 3, until: 6 };
/** The same for who gets theirs. Nobody does any earlier than they want. */
export const SENDS = { from: 0, until: 1 };

export interface Point {
  x: number;
  y: number;
  z: number;
}

/** Where the player listens from, and which way the camera is turned. */
export interface Ears extends Point {
  yaw: number;
}

/** From the quietest to the loudest a voice usually is, in decibels below the most there can be. */
const VOICES = { quiet: -45, loud: -14 };

/** How far a loudness fills up a meter, from 0 to 1, evenly for how loud it seems. */
export function fillFor(loudness: number) {
  const decibels = 20 * Math.log10(loudness);
  return Math.min(1, Math.max(0, (decibels - VOICES.quiet) / (VOICES.loud - VOICES.quiet)));
}

/** Where a voice comes from as the player sees it: to the right, up, and behind them. */
export function around({ x, y, z, yaw }: Ears, voice: Point): Point {
  const [dx, dz] = [voice.x - x, voice.z - z];
  const [sin, cos] = [Math.sin(yaw), Math.cos(yaw)];
  return { x: dx * cos - dz * sin, y: voice.y - y, z: dx * sin + dz * cos };
}

/** So many of the closest ones. */
export function closest(ears: Point, others: Iterable<readonly [id: string, at: Point]>, count: number) {
  const away = ({ x, y, z }: Point) => Math.hypot(x - ears.x, y - ears.y, z - ears.z);
  const all = [...others].toSorted(([, a], [, b]) => away(a) - away(b));
  return new Set(all.slice(0, count).map(([id]) => id));
}

/** Who is closer than `distance`, and a `margin`. Those who were get a little further away before they aren't. */
export function whoIsNear(
  ears: Point,
  others: Iterable<[id: string, at: Point]>,
  before: ReadonlySet<string>,
  distance: number,
  margin: typeof GETS,
) {
  const near = new Set<string>();
  for (const [id, { x, y, z }] of others)
    if (Math.hypot(x - ears.x, y - ears.y, z - ears.z) < distance + (before.has(id) ? margin.until : margin.from))
      near.add(id);
  return near;
}
