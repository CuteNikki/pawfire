import { EVERYONES_CAMP, Extras, Land, landOf, type LandSeed, type Point } from '@campfire/shared';
import { isBenchmark } from '@/benchmark/address';
import { readIsland, writeIsland } from '@/storage';

/** The benchmark always begins on the same island, and doesn't change which one the player was on last. */
const isKept = !isBenchmark();
/** The island around the player. Whatever is on it reads it from here, as they move to another one now and then. */
export let land = new Land((isKept ? readIsland() : null) ?? landOf(EVERYONES_CAMP));
/** What stands on it for part of the year. */
export let extras = new Extras(land);

/** Which of the smaller fires burn. The one in the middle always does. */
const lit = new Set<number>();
export function setLit(fire: number, on: boolean) {
  if (on) lit.add(fire);
  else lit.delete(fire);
}
export const isLit = (fire: number) => fire === 0 || lit.has(fire);
/** The closest campfire, and whether it burns. */
export function fireNear(x: number, z: number): Point & { burns: boolean } {
  const fire = land.fireNear(x, z);
  return { x: fire.x, z: fire.z, burns: isLit(land.fires.indexOf(fire)) };
}
/** The closest one that burns. */
export function burningNear(x: number, z: number): Point {
  const away = (fire: Point) => Math.hypot(x - fire.x, z - fire.z);
  return land.fires.filter((_, i) => isLit(i)).reduce((best, fire) => (away(fire) < away(best) ? fire : best));
}

export const isHere = ({ size, seed }: LandSeed) => land.size === size && land.seed === seed;

/** Goes to another island. Everything that stands on the old one has to be made anew. */
export function moveTo({ size, seed }: LandSeed) {
  land = new Land({ size, seed });
  extras = new Extras(land);
  lit.clear();
  if (isKept) writeIsland({ size, seed });
}
