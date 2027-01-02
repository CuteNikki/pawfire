import type { icons } from 'lucide-react';

/** The name of an icon in lucide-react. */
export type Icon = keyof typeof icons;

/** Numbers from the rules of the game. content.test.ts compares them with those in packages/shared. */
export const LIMITS = {
  /** At a camp of one's own, the owner included. */
  campFrom: 2,
  campTo: 50,
  /** On the big island. */
  bigIsland: 100,
  party: 8,
  friends: 100,
  characters: 12,
  animals: 13,
  catches: 12,
  codeLetters: 6,
  /** How long a day in the game lasts. */
  dayMinutes: 20,
};

export const CONTACT = 'contact@pawfire.xyz';

/** The films in public/pictures, each as .av1.mp4, .mp4 and a still as .webp, and what they show for those who can't see them. */
export const FILMS = {
  dancing: 'A fox, a sheep, a monkey, a panda and a deer dancing side by side',
  hug: 'A bunny and a bear hugging by the campfire',
  islands: 'Islands from above, one after the other, from a small one to a huge one',
  fishing: 'An axolotl on the dock pulling a fish out of the water, next to a cat and a mouse',
  cooking: 'A raccoon at the campfire handing a golden marshmallow to a red panda, who eats it',
  talking:
    'An otter, a cat, a bear and a red panda sitting by the campfire and talking, each with a microphone next to their name',
  christmas: 'Three friends in winter clothes waving in front of the Christmas tree while it snows',
  crowd: 'Many animals around a big campfire, sitting on logs, dancing and waving',
  dock: 'A cat with a lantern and a fox sitting at the end of the dock under the northern lights',
  pier: 'A cat with a lantern and a fox sitting on the side of the dock, looking at northern lights over the sea',
  phone:
    'The game on a phone: a fox walks up to two friends at the campfire with the stick on the screen, and sits down with them',
  'sea-weather':
    'A fox and a cat on the dock while the weather changes over the sea: clouds, rain, lightning, fog and snow, until the sun is back',
  swimming:
    'A dog jumping off the dock as a cannonball, a bear and a bunny holding up signs for it, an otter floating on its back and a red panda swimming',
  'fishing-fight': 'A raccoon pulling on a bent fishing rod until a big tuna comes out of the water',
  river: 'Ten friends with floaties in a long row, drifting down the river from under a bridge and waving',
  'campfire-evening':
    'Friends by the campfire in the evening: one blows on the embers until it burns, then they turn marshmallows over it and drink from mugs',
  valentines: 'A bunny and a bear in front of a large heart of balloons, with small hearts floating up around them',
  easter: 'A bunny, a lamb and a mouse below a large pink tree full of painted eggs',
  pride: 'Four friends by an arch of balloons in the colors of the rainbow, with a real one in the sky',
  halloween: 'A fox in a witch hat, a black cat and a raccoon by a tree with a glowing grin, with ghosts around it',
  newyear: 'Three friends at the end of the dock, seen from behind, looking up at fireworks over the sea',
  wardrobe:
    'Five friends in new clothes: a mouse in a dress, a fox in a festival robe, a bear in pajamas, a dog as a dragon and a bunny with wings',
} as const;

export type Film = keyof typeof FILMS;

/** Those that are there twice, as `name-day` for light pages and as `name-night` for dark ones. */
export const BY_DAY_AND_NIGHT: readonly Film[] = ['sea-weather', 'swimming', 'fishing-fight', 'river'];
