import { GAITS, SEND_RATE, type Low, type Pose, type ServerEvent } from '../protocol';

/** How far away, in metres, others move as smoothly as they can, or a little less so, and how many turns the rest waits. */
const EVERY = [
  { within: 34, turns: 1 },
  { within: 75, turns: 4 },
  { within: Infinity, turns: SEND_RATE },
] as const;

/** Only every so many turns someone hears where another player is who is this far away. */
export const turnsAt = (distance: number) => EVERY.find(({ within }) => distance <= within)?.turns ?? 1;

type Moves = Extract<ServerEvent, { type: 'moves' }>;

/** The time, and then every player's number and where they are. */
const HEAD = 8;
const EACH = 11;
/** What someone is up to, as bits. */
const GROUNDED = 1;
const FLIES = 2;
/** Two of them are how far down they are, or 0 for those who stand. What's left of them is for those who doze. */
const LOW = 4;
const DOZES = 3;
/** The upper half of them is in which way they walk, or 0 for those whose game doesn't say. */
const GAIT = 16;
/** Steps per metre, per turn and per metre a second. */
const FINE = { flat: 128, up: 256, turn: 65_536 / (Math.PI * 2), speed: 20 };
/** Whoever flies is higher up and faster than those would reach, so they are coarser for them. */
const FLYING = { ...FINE, up: 128, speed: 5 };

const rounded = (value: number, low: number, high: number) => Math.min(high, Math.max(low, Math.round(value)));
const short = (value: number) => rounded(value, -32_768, 32_767);

/** What is sent most by far, so it takes up as little as possible. */
export function packMoves({ time, moves }: Omit<Moves, 'type'>) {
  const view = new DataView(new ArrayBuffer(HEAD + moves.length * EACH));
  view.setFloat64(0, time);
  moves.forEach(([number, { x, y, z, yaw, speed, grounded, flies, gait = 0, low = 0, dozes }], i) => {
    const at = HEAD + i * EACH;
    const { flat, up, turn, speed: pace } = flies ? FLYING : FINE;
    view.setUint8(at, number);
    view.setUint8(
      at + 1,
      (grounded ? GROUNDED : 0) | (flies ? FLIES : 0) | ((dozes ? DOZES : low) * LOW) | (gait * GAIT),
    );
    view.setInt16(at + 2, short(x * flat));
    view.setInt16(at + 4, short(y * up));
    view.setInt16(at + 6, short(z * flat));
    // Goes around by itself
    view.setInt16(at + 8, Math.round(yaw * turn));
    view.setUint8(at + 10, rounded(speed * pace, 0, 255));
  });
  return new Uint8Array(view.buffer);
}

export function readMoves(buffer: ArrayBuffer): Moves {
  const view = new DataView(buffer);
  const moves: [number, Pose][] = [];
  for (let at = HEAD; at + EACH <= buffer.byteLength; at += EACH) {
    const doing = view.getUint8(at + 1);
    const flies = (doing & FLIES) > 0;
    const gait = Math.floor(doing / GAIT) & GAITS;
    const low = (Math.floor(doing / LOW) & 3) as 0 | Low | typeof DOZES;
    const { flat, up, turn, speed } = flies ? FLYING : FINE;
    moves.push([
      view.getUint8(at),
      {
        x: view.getInt16(at + 2) / flat,
        y: view.getInt16(at + 4) / up,
        z: view.getInt16(at + 6) / flat,
        yaw: view.getInt16(at + 8) / turn,
        speed: view.getUint8(at + 10) / speed,
        grounded: (doing & GROUNDED) > 0,
        ...(flies && { flies }),
        ...(gait > 0 && { gait }),
        ...(low === DOZES ? { dozes: true } : low !== 0 && { low }),
      },
    ]);
  }
  return { type: 'moves', time: view.getFloat64(0), moves };
}
