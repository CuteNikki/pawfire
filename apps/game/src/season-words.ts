import { SEASONS, type Season } from '@campfire/shared';

interface Words {
  name: string;
  /** What it's like, for picking it in the chat. */
  about: string;
  /** What someone did who picked it. */
  turned: string;
  /** The news, when it came by itself. */
  began: string;
  /** The answer to which season it is. */
  now: string;
}

const inNature = (name: string, about: string): Words => ({
  name,
  about,
  turned: `turned it into ${name.toLowerCase()}`,
  began: `${name} is here`,
  now: `It's ${name.toLowerCase()}`,
});

/** Everything the game says about a season. */
export const SEASON_WORDS: Record<Season, Words> = {
  spring: inNature('Spring', 'Trees in blossom'),
  summer: inNature('Summer', 'Green all over'),
  fall: inNature('Fall', 'Orange trees, and fallen leaves'),
  winter: inNature('Winter', 'Snow everywhere'),
  valentines: {
    name: "Valentine's",
    about: 'Hearts and balloons in the snow',
    turned: "turned it into Valentine's Day",
    began: "Valentine's Day is here",
    now: "It's Valentine's Day",
  },
  easter: {
    name: 'Easter',
    about: 'A tree full of eggs, and more in the grass',
    turned: 'turned it into Easter',
    began: 'Easter is here',
    now: "It's Easter",
  },
  pride: {
    name: 'Pride',
    about: 'Rainbows everywhere',
    turned: 'turned it into Pride',
    began: 'Pride Month is here',
    now: "It's Pride Month",
  },
  halloween: {
    name: 'Halloween',
    about: 'Pumpkins, bats and a few ghosts',
    turned: 'turned it into Halloween',
    began: 'Halloween is here',
    now: "It's Halloween",
  },
  christmas: {
    name: 'Christmas',
    about: 'Winter with lights and a tree',
    turned: 'turned it into Christmas',
    began: 'Christmas time is here',
    now: "It's Christmas time",
  },
  newyear: {
    name: 'New Year',
    about: 'Christmas in gold, with fireworks at night',
    turned: "turned it into New Year's Eve",
    began: 'Happy New Year!',
    now: "It's New Year",
  },
};

/** One kind of those words for every season. */
export const seasonWords = (kind: keyof Words) =>
  Object.fromEntries(SEASONS.map((season) => [season, SEASON_WORDS[season][kind]])) as Record<Season, string>;
