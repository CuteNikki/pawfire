import type { Film } from './facts';

export interface NewsEntry {
  id: string;
  /** YYYY-MM-DD. */
  date: string;
  title: string;
  text: string;
  film?: Film;
}

/** What players got, the newest first. */
export const NEWS: readonly NewsEntry[] = [
  {
    id: 'easier-chat',
    date: '2027-01-01',
    title: 'Easier to chat',
    text: "The chat now says what comes next in a command and asks what you meant after a typo. Arrow up brings back what you sent before. And if your camp's code got around, you can get a new one: everyone who's there stays.",
  },
  {
    id: 'mac',
    date: '2026-12-30',
    title: 'Pawfire for your Mac',
    text: "There's a program for Macs now, too, with the same camps and friends as everywhere else. It's brand new, so if something doesn't work, write to us and keep playing in your browser until it's fixed. You'll find it on the Download page.",
  },
  {
    id: 'discord-status',
    date: '2026-12-30',
    title: 'Hello, Discord',
    text: "With the program, your Discord profile now shows that you're at Pawfire: your animal, the camp and what you're doing there. With a button, friends come right to you. In Settings > Privacy, you choose what others see, or turn it off. Signing in got quicker, too: no more codes, only one click in your browser.",
  },
  {
    id: 'rebuilt',
    date: '2026-12-30',
    title: 'Pawfire, built anew',
    text: "We built the whole game again. It runs more smoothly, and longer on phones without getting slow. Fire, water and snow look nicer, and your animal swims with real strokes and dozes off if you don't move for a while. Your characters, catches, friends and camp are all still there.",
    film: 'dock',
  },
  {
    id: 'program',
    date: '2026-12-30',
    title: 'Pawfire for your computer',
    text: 'You can now have Pawfire as a program for Windows and Linux. It uses your graphics card much better than a browser can, so it runs more smoothly and is ready within seconds. It also keeps itself up to date.',
  },
  {
    id: 'wardrobe',
    date: '2026-12-30',
    title: 'A bigger wardrobe',
    text: 'New clothes: a hoodie, pajamas, a dress, a festival robe, a dragon onesie and more. You can put on wings, a cape or a backpack, and a sleep mask, a fox mask or a flower on your face. Everything comes in any color.',
    film: 'dancing',
  },
  {
    id: 'hats',
    date: '2026-12-28',
    title: 'Hats and glasses',
    text: 'A party hat, a crown, a witch hat, antennae, a little sprout and more, and five pairs of glasses. There are six new mouths, too. And while someone writes, you see three dots above their head.',
  },
  {
    id: 'camp-moderators',
    date: '2026-12-28',
    title: 'Help for your camp',
    text: 'You can now pick friends who look after your camp with you. They can send someone out, and change the time and the weather. A history shows you who did what.',
  },
  {
    id: 'holidays',
    date: '2026-12-26',
    title: 'Holidays all year',
    text: "Next to Christmas, the island now celebrates Valentine's Day, Easter, Pride, Halloween and New Year. Each comes by itself when it's time. On December 31, look up after dark.",
    film: 'christmas',
  },
  {
    id: 'online',
    date: '2026-12-26',
    title: 'The fire is lit',
    text: 'Pawfire is online. There are 13 animals, a big island for everyone, camps of your own, fishing, cooking and four board games. Come and sit down.',
    film: 'crowd',
  },
];
