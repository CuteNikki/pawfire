// What the scripts here have in common: Pawfire's own code, and where the expected values go for tests/*.gd
import { mkdirSync } from 'node:fs';

export const ROOT = new URL('../..', import.meta.url).pathname;
export const PAWFIRE = process.env.PAWFIRE ?? `${process.env.HOME}/Code/pawfire`;
export type Shared = typeof import('../../../pawfire/packages/shared/src/index');
export const shared: Shared = await import(`${PAWFIRE}/packages/shared/src/index.ts`);

export async function write(name: string, value: unknown) {
  mkdirSync(`${ROOT}/build/compare`, { recursive: true });
  await Bun.write(`${ROOT}/build/compare/${name}.json`, JSON.stringify(value));
}

/** The same picks every time. */
export function picker(seed: number) {
  const random = shared.createRandom(seed);
  const pick = <T>(all: readonly T[]) => all[Math.floor(random() * all.length)]!;
  return { random, pick };
}
