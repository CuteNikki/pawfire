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

/** What there are pictures of for each of them. */
export const OUTFITS = [0, 1, 2, 3] as const;
export type Outfit = (typeof OUTFITS)[number];

export const pictureOf = (animal: Animal, outfit: Outfit) => ({
  src: `/pictures/animals/${animal}-${outfit}.webp`,
  width: 1080,
  height: 1260,
});
