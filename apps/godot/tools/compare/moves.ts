// Packets with where everyone is, for tests/moves.gd
import { picker, shared, write } from './write';

const { random } = picker(3);
const packets = Array.from({ length: 60 }, (_, i) => {
  const moves = Array.from({ length: i % 7 }, (): [number, any] => [
    Math.floor(random() * 256),
    {
      x: (random() - 0.5) * 300,
      y: random() * 20 - 4,
      z: (random() - 0.5) * 300,
      yaw: (random() - 0.5) * 20,
      speed: random() * 12,
      grounded: random() < 0.5,
      ...(random() < 0.6 && { gait: 1 + Math.floor(random() * shared.GAITS) }),
      ...(random() < 0.3 && { flies: true, y: random() * 200 }),
      ...(random() < 0.4 ? { low: 1 + Math.floor(random() * 2) } : random() < 0.3 && { dozes: true }),
    },
  ]);
  const time = Math.floor(random() * 1e9) + 0.25;
  const packed = shared.packMoves({ time, moves });
  const bytes = new Uint8Array(packed);
  return {
    time,
    moves,
    bytes: Buffer.from(bytes).toString('hex'),
    read: shared.readMoves(bytes.buffer as ArrayBuffer),
  };
});
const turns = [0, 33.9, 34, 34.1, 75, 75.1, 500].map((far) => [far, shared.turnsAt(far)]);
await write('moves', { packets, turns });
