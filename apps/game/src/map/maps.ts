import type { LandSeed } from '@campfire/shared';

/** How many pixels wide a map is. */
export const MAP_WIDTH = 720;
/** The last ones are kept, for going back and forth between them. */
const KEPT = 12;

const known = new Map<string, Promise<ImageBitmap>>();
let worker: Worker | null = null;

const nameOf = ({ kind, seed }: LandSeed) => `${kind} ${seed}`;

/** A map of an island, drawn once somebody wants to see it. */
export function mapOf(island: LandSeed) {
  const name = nameOf(island);
  const before = known.get(name);
  if (before) return before;
  const drawing = (worker ??= new Worker(new URL('./worker.ts', import.meta.url), { type: 'module' }));
  const map = new Promise<ImageBitmap>((resolve) => {
    const listen = ({ data }: MessageEvent<{ island: LandSeed; picture: ImageBitmap }>) => {
      if (nameOf(data.island) !== name) return;
      drawing.removeEventListener('message', listen);
      resolve(data.picture);
    };
    drawing.addEventListener('message', listen);
  });
  drawing.postMessage({ island, width: MAP_WIDTH });
  known.set(name, map);
  const [oldest] = known.keys();
  if (known.size > KEPT && oldest) known.delete(oldest);
  return map;
}
