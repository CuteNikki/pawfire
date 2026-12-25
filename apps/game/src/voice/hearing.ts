/** How far away someone can't be heard anymore, in metres. */
export const SILENT_AT = 20;
/** Up to where a voice is as loud as it gets. */
export const LOUD_UNTIL = 1.5;
/** From where voices are sent, a bit before they can be heard, and until where they stay. */
const SENT = { near: 23, far: 26 };

interface Point {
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

/** Who is close enough to talk with. Those who were get a little further away before they aren't. */
export function whoIsNear(ears: Point, others: Iterable<[id: string, at: Point]>, before: ReadonlySet<string>) {
  const near = new Set<string>();
  for (const [id, { x, y, z }] of others)
    if (Math.hypot(x - ears.x, y - ears.y, z - ears.z) < (before.has(id) ? SENT.far : SENT.near)) near.add(id);
  return near;
}
