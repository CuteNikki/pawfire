// The whole benchmark, from its first scene to its last one, for whoever wants to know which shaders all of that takes: record.ts and prove.ts.

/** How long it takes at most until it's done, in seconds. */
const LASTS = 540;
/** How long it takes until the camp is there with everything, in ms. */
const SETTLES = 6000;

/** Every kind of picture there is: what phones begin with, and all that a computer can show. The benchmark goes through each quality in both. */
export const BENCHMARKS = [
  { isPhone: true, settings: { auto_quality: true } },
  { isPhone: false, settings: { auto_quality: false, shadows: 'fine', resolution: 'full', smoothing: '8' } },
];

export async function runBenchmark(page: any, sleep: (ms: number) => Promise<unknown>) {
  const act = (what: string) => page.evaluate((text: string) => (window as any).puppet(text), JSON.stringify({ quiet: true, do: what }));
  await page.until(/^ARRIVED/, 120);
  await sleep(SETTLES);
  await act('world.open_benchmark()');
  await sleep(1000);
  await act('world.get_node("Benchmark").start()');
  await page.until(/^BENCHMARK done/, LASTS);
}
