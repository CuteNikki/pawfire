import { shapesWaiting } from '@/game/detail';
import { isMakingShapes } from '@/game/shape-maker';

import type { Loading } from './report';

/** How often to look whether all shapes are made, and for how long, in ms. */
const LOOKS = { every: 50, most: 20_000 };
const MEGABYTE = 1024 ** 2;

export const waits = (ms: number) => new Promise((done) => setTimeout(done, ms));

/**
 * Follows how the game loads: `scripts` is when the first one of its own ran, `world` how long it took to build the
 * island, and `ready` settles with the first picture.
 */
export async function watchLoading(scripts: number, world: number, ready: Promise<void>): Promise<Loading> {
  await ready;
  const picture = performance.now();
  while ((isMakingShapes() || shapesWaiting()) && performance.now() - picture < LOOKS.most) await waits(LOOKS.every);
  const files = performance.getEntriesByType('resource') as PerformanceResourceTiming[];
  const [page] = performance.getEntriesByType('navigation') as PerformanceNavigationTiming[];
  return {
    page: page?.responseEnd ?? 0,
    scripts,
    world,
    picture,
    shapes: isMakingShapes() || shapesWaiting() ? null : performance.now(),
    files: files.length,
    loaded: files.reduce((total, { transferSize }) => total + transferSize, 0) / MEGABYTE,
  };
}
