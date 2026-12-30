// Where there are fish and snow on two islands, which tests/spots.gd compares
import { shared, write } from './write';

const { Land, hasFish, hasSnow } = shared;
const islands = (
  [
    { size: 'small', seed: 77 },
    { size: 'medium', seed: 4242 },
  ] as const
).map((island) => {
  const land = new Land(island);
  const spots = [];
  for (let i = 0; i < 1500; i++) {
    // Around the middle in a spiral, a little further out than the coast
    const [turn, far] = [i * 2.4, Math.sqrt(i / 1500) * land.half];
    const [x, z] = [Math.round(Math.sin(turn) * far * 8) / 8, Math.round(Math.cos(turn) * far * 8) / 8];
    // Not where it's a matter of the last digits
    const y = Math.round(land.terrainHeight(x, z) * 1024) / 1024 + (i % 7 ? 0 : 0.25);
    spots.push([
      x,
      y,
      z,
      hasFish(land, { x, z }),
      hasSnow(land, 'christmas', { x, y, z }),
      hasSnow(land, 'fall', { x, y, z }),
    ]);
  }
  return { ...island, spots };
});
await write('spots', islands);
