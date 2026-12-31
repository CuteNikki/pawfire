/** Between 0 and 1 for a whole number of cells, always the same for the same seed. */
function hash(seed: number, x: number, z: number) {
  let h = Math.imul(x, 0x27d4eb2d) ^ Math.imul(z, 0x165667b1) ^ seed;
  h = Math.imul(h ^ (h >>> 15), 0x2c1b3c6d);
  h = Math.imul(h ^ (h >>> 12), 0x297a2d39);
  return ((h ^ (h >>> 15)) >>> 0) / 4294967296;
}

/** Soft bumps between 0 and 1, about one a metre. */
export function makeNoise(seed: number) {
  return (x: number, z: number) => {
    const [cellX, cellZ] = [Math.floor(x), Math.floor(z)];
    let [fx, fz] = [x - cellX, z - cellZ];
    fx = fx * fx * (3 - 2 * fx);
    fz = fz * fz * (3 - 2 * fz);
    const near = hash(seed, cellX, cellZ) * (1 - fx) + hash(seed, cellX + 1, cellZ) * fx;
    const far = hash(seed, cellX, cellZ + 1) * (1 - fx) + hash(seed, cellX + 1, cellZ + 1) * fx;
    return near * (1 - fz) + far * fz;
  };
}
export type Noise = ReturnType<typeof makeNoise>;
