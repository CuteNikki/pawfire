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
} as const;

export type Film = keyof typeof FILMS;
