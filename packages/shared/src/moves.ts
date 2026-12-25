import { SEND_RATE, type Pose, type ServerEvent } from './protocol';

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
/** Steps per metre, per turn and per metre a second. */
const FINE = { flat: 128, up: 256, turn: 65_536 / (Math.PI * 2), speed: 20 };

const rounded = (value: number, low: number, high: number) => Math.min(high, Math.max(low, Math.round(value)));
const short = (value: number) => rounded(value, -32_768, 32_767);

/** What is sent most by far, so it takes up as little as possible. */
export function packMoves({ time, moves }: Omit<Moves, 'type'>) {
  const view = new DataView(new ArrayBuffer(HEAD + moves.length * EACH));
  view.setFloat64(0, time);
  moves.forEach(([number, { x, y, z, yaw, speed, grounded }], i) => {
    const at = HEAD + i * EACH;
    view.setUint8(at, number);
    view.setUint8(at + 1, Number(grounded));
    view.setInt16(at + 2, short(x * FINE.flat));
    view.setInt16(at + 4, short(y * FINE.up));
    view.setInt16(at + 6, short(z * FINE.flat));
    // Goes around by itself
    view.setInt16(at + 8, Math.round(yaw * FINE.turn));
    view.setUint8(at + 10, rounded(speed * FINE.speed, 0, 255));
  });
  return new Uint8Array(view.buffer);
}

export function readMoves(buffer: ArrayBuffer): Moves {
  const view = new DataView(buffer);
  const moves: [number, Pose][] = [];
  for (let at = HEAD; at + EACH <= buffer.byteLength; at += EACH) {
    moves.push([
      view.getUint8(at),
      {
        x: view.getInt16(at + 2) / FINE.flat,
        y: view.getInt16(at + 4) / FINE.up,
        z: view.getInt16(at + 6) / FINE.flat,
        yaw: view.getInt16(at + 8) / FINE.turn,
        speed: view.getUint8(at + 10) / FINE.speed,
        grounded: view.getUint8(at + 1) === 1,
      },
    ]);
  }
  return { type: 'moves', time: view.getFloat64(0), moves };
}
