import type { LandSeed } from '@campfire/shared';

/** What a map shows. */
export interface Mapped {
  island: LandSeed;
  /** For those of other sizes to be drawn in the same scale, with more of the sea around the smaller ones. */
  compares: boolean;
  /** Sharp enough to get closer to. */
  detailed?: boolean;
}

/** How many pixels wide a map is. */
export const MAP_WIDTH = { usual: 720, detailed: 2160 };
/** The last ones are kept, for going back and forth between them. */
const KEPT = 12;

const known = new Map<string, Promise<ImageBitmap>>();
let worker: Worker | null = null;

export const nameOf = ({ island: { size, seed }, compares, detailed = false }: Mapped) =>
  `${size} ${seed} ${compares} ${detailed}`;

/** A map of an island, drawn once somebody wants to see it. */
export function mapOf(mapped: Mapped) {
  const name = nameOf(mapped);
  const before = known.get(name);
  if (before) return before;
  const drawing = (worker ??= new Worker(new URL('./worker.ts', import.meta.url), { type: 'module' }));
  const map = new Promise<ImageBitmap>((resolve) => {
    const listen = ({ data }: MessageEvent<Mapped & { picture: ImageBitmap }>) => {
      if (nameOf(data) !== name) return;
      drawing.removeEventListener('message', listen);
      resolve(data.picture);
    };
    drawing.addEventListener('message', listen);
  });
  drawing.postMessage({ ...mapped, width: MAP_WIDTH[mapped.detailed ? 'detailed' : 'usual'] });
  known.set(name, map);
  const [oldest] = known.keys();
  if (known.size > KEPT && oldest) known.delete(oldest);
  return map;
}
