import NAMES from './outfits.json';
import { newest } from './pictures';

export const ANIMALS = {
  cat: 'Cat',
  dog: 'Dog',
  fox: 'Fox',
  bunny: 'Bunny',
  bear: 'Bear',
  redPanda: 'Red panda',
  raccoon: 'Raccoon',
  monkey: 'Monkey',
  mouse: 'Mouse',
  otter: 'Otter',
  deer: 'Deer',
  sheep: 'Sheep',
  axolotl: 'Axolotl',
};
export type Animal = keyof typeof ANIMALS;

/** What each of them can wear, by its number: tools/film/film.ts of the game films them all, and writes down their names. */
export const OUTFITS = NAMES.cat.map((_, i) => i);
export const nameOf = (animal: Animal, outfit: number) => NAMES[animal][outfit]!;

const fileOf = (animal: Animal, outfit: number) => `/pictures/animals/${animal}-${outfit}`;
export const pictureOf = (animal: Animal, outfit: number) => ({
  src: newest(`${fileOf(animal, outfit)}.webp`),
  width: 810,
  height: 946,
});
/** The same, but moving, over and over. It begins with that picture. */
export const filmOf = (animal: Animal, outfit: number) => newest(`${fileOf(animal, outfit)}.avif`);
