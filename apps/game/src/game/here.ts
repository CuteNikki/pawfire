import { EVERYONES_CAMP, Extras, Land, landOf, type LandSeed } from '@campfire/shared';
import { readIsland, writeIsland } from '@/storage';

/** The island around the player. Whatever is on it reads it from here, as they move to another one now and then. */
export let land = new Land(readIsland() ?? landOf(EVERYONES_CAMP));
/** What stands on it for part of the year. */
export let extras = new Extras(land);

export const isHere = ({ kind, seed }: LandSeed) => land.kind === kind && land.seed === seed;

/** Goes to another island. Everything that stands on the old one has to be made anew. */
export function moveTo({ kind, seed }: LandSeed) {
  land = new Land({ kind, seed });
  extras = new Extras(land);
  writeIsland({ kind, seed });
}
