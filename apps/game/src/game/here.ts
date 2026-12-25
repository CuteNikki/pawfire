import { EVERYONES_CAMP, Extras, Land, landOf, type LandSeed, type Point } from '@campfire/shared';
import { readIsland, writeIsland } from '@/storage';

/** The island around the player. Whatever is on it reads it from here, as they move to another one now and then. */
export let land = new Land(readIsland() ?? landOf(EVERYONES_CAMP));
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

export const isHere = ({ kind, seed }: LandSeed) => land.kind === kind && land.seed === seed;

/** Goes to another island. Everything that stands on the old one has to be made anew. */
export function moveTo({ kind, seed }: LandSeed) {
  land = new Land({ kind, seed });
  extras = new Extras(land);
  lit.clear();
  writeIsland({ kind, seed });
}
