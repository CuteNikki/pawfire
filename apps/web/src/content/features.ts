import { LIMITS } from './facts';
import type { Film, Icon, Picture } from './facts';

export interface Point {
  title: string;
  text: string;
}

export interface Chapter {
  id: string;
  title: string;
  icon: Icon;
  text: string;
  points: readonly Point[];
  film?: Film;
  picture?: Picture;
}

/** The page 'The game'. */
export const CHAPTERS: readonly Chapter[] = [
  {
    id: 'island',
    title: 'One big island',
    icon: 'TreePalm',
    text: `Everyone starts at the same campfire. Around it lies an island with room for ${LIMITS.bigIsland} players, and nobody tells you what to do there. Sit down, or go and see what's behind the trees.`,
    points: [
      { title: 'Places to find', text: 'A hot spring, a flower field, a ring of old stones, a birch grove.' },
      { title: 'The lighthouse', text: 'It stands on a tiny island of its own. You need a floatie to get there.' },
      { title: 'Smaller camps', text: 'There are more fires further out, for when you want it quieter.' },
      { title: 'Animals around you', text: 'If you stand still near flowers, a butterfly may land on your head.' },
      { title: 'A map', text: 'It shows the whole island and where everyone is.' },
    ],
    picture: 'crowd',
  },
  {
    id: 'character',
    title: 'Your own animal',
    icon: 'PawPrint',
    text: `Pick one of ${LIMITS.animals} animals, from cat to axolotl, and give it any colors you like. Then dress it up, or press "Surprise me" and see who comes out.`,
    points: [
      { title: 'Things to wear', text: 'Hoodies, a dragon onesie, witch hats, glasses, wings, a backpack.' },
      { title: 'Faces', text: 'Eyes, mouth, cheeks, whiskers and the pattern of the fur are up to you.' },
      { title: 'More than one', text: `Keep up to ${LIMITS.characters} characters and switch between them.` },
      { title: 'All of it is free', text: 'Nothing is locked, and nothing costs money.' },
    ],
    film: 'dancing',
  },
  {
    id: 'together',
    title: 'Being together',
    icon: 'HeartHandshake',
    text: 'You can say a lot here without typing. Wave at someone, sit down next to them, or open your arms and see if they hug you back.',
    points: [
      { title: 'Hugs', text: 'You open your arms, and nothing happens until the other one says yes.' },
      { title: 'Pats', text: 'For anyone close by.' },
      { title: 'Dances', text: 'Seven moves. Join in with someone, and you both dance in step.' },
      { title: 'Feelings', text: 'Laugh, cry, gasp, be shy, be grumpy, blow a kiss.' },
      { title: 'Doing nothing', text: "Sit, stretch or lie down. If you don't move for a while, you doze off." },
    ],
    film: 'hug',
  },
  {
    id: 'things-to-do',
    title: 'Things to do',
    icon: 'FishSymbol',
    text: "There are no levels and no points. You do these things because they're nice, and nicer with someone next to you.",
    points: [
      {
        title: 'Fishing',
        text: `Wait for the bite, then be quick. There are ${LIMITS.catches} things to catch, some of them old shoes, and one is a secret.`,
      },
      {
        title: 'Cooking',
        text: 'Marshmallows, stick bread, corn, sausages, mushrooms or your own fish. Take it off before it burns, and share it.',
      },
      {
        title: 'Board games',
        text: 'Tic-tac-toe, connect four, checkers and chess, at the tables on the big island.',
      },
      { title: 'Snowballs', text: "When there's snow, you can throw it." },
      { title: 'Swimming', text: "Take a floatie from the rack, or you'll get tired and wash up on the beach." },
      { title: 'Hot springs', text: 'Sit in the warm water, best while it snows.' },
    ],
    film: 'fishing',
  },
  {
    id: 'sky',
    title: 'Sky and seasons',
    icon: 'CloudSun',
    text: `A day on the island takes ${LIMITS.dayMinutes} minutes. The seasons go by the real calendar, so when it's winter in the game, there's snow on the trees.`,
    points: [
      { title: 'Weather', text: 'Sun, clouds, fog, rain, thunderstorms, and snow in winter.' },
      { title: 'Nights', text: 'Take out your lantern. On some clear nights, there are northern lights.' },
      { title: 'Christmas', text: 'A big tree, lights, presents and a snowman, all through December.' },
      { title: 'More holidays', text: "New Year's fireworks, Valentine's Day, Easter, Pride and Halloween." },
      { title: 'Your own sky', text: 'Like it better at night? Pick a time and weather that only you see.' },
    ],
    film: 'christmas',
  },
  {
    id: 'camp',
    title: 'Your own camp',
    icon: 'Tent',
    text: 'Sign in with Discord and make a camp, on an island that is only yours. Send your friends the link, and they come straight to your fire.',
    points: [
      { title: 'Your island', text: 'Small, medium, large or huge. Try new ones until you like what you see.' },
      { title: 'Who can come', text: 'Only those you invite, or everyone.' },
      {
        title: 'Room for friends',
        text: `From ${LIMITS.campFrom} to ${LIMITS.campTo} players, you included.`,
      },
      { title: 'Your weather', text: 'Snow in July, or a sunset that never ends.' },
      { title: 'It stays', text: "Your camp waits for you, and friends can visit while you're away." },
    ],
    film: 'islands',
  },
  {
    id: 'talking',
    title: 'Talking',
    icon: 'MessageCircle',
    text: 'Write in the chat, or talk with your voice. Voices work like they do outside: whoever is close hears you well, and further away you get quieter.',
    points: [
      { title: 'Chat', text: 'What you write shows up above your head, for everyone at the camp.' },
      { title: 'Whispers', text: 'Messages that only one person can read.' },
      { title: 'Voice', text: 'Hold a key to talk. You need an account for it, but anyone can listen.' },
      {
        title: 'Parties',
        text: `Up to ${LIMITS.party} friends who move from camp to camp together and hear each other everywhere.`,
      },
    ],
    film: 'dock',
  },
  {
    id: 'safe',
    title: 'Feeling safe',
    icon: 'ShieldCheck',
    text: "You decide who gets close to you. And if someone is mean, you don't have to put up with it.",
    points: [
      { title: 'Mute', text: "You don't hear their voice anymore." },
      { title: 'Block', text: "They can't write to you, talk to you, hug you or come to your camp. They aren't told." },
      { title: 'Report', text: 'A game moderator looks at what happened.' },
      { title: 'Privacy', text: 'Choose who can whisper to you, invite you, or see where you are.' },
      { title: 'Only friends', text: 'At a camp with an invite, nobody walks in by chance.' },
    ],
  },
];
