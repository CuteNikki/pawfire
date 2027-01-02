import { LIMITS } from './facts';
import type { Film, Icon } from './facts';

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
    film: 'crowd',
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
    id: 'talking',
    title: 'Talk out loud',
    icon: 'Mic',
    text: 'Hold a key and talk with your voice. It works like outside: whoever sits next to you hears you well, and the further away someone is, the quieter you get.',
    points: [
      { title: 'Voice', text: 'You need an account to talk, but anyone can listen.' },
      {
        title: 'Parties',
        text: `Up to ${LIMITS.party} friends who go from camp to camp together and hear each other everywhere.`,
      },
      { title: 'Chat', text: 'Rather not talk? What you write shows up above your head.' },
      { title: 'Whispers', text: 'Messages that only one person can read.' },
    ],
    film: 'talking',
  },
  {
    id: 'water',
    title: 'In the water',
    icon: 'WavesHorizontal',
    text: 'The sea, the river and the docks are there for everyone. Swim out a little, or sit at the end of the dock and see who jumps in.',
    points: [
      {
        title: 'Swimming',
        text: "Float on your back, or swim a round. Without a floatie, you'll get tired and wash up on the beach.",
      },
      {
        title: 'Cannonballs',
        text: 'Run, jump and curl up. Your friends hold up signs with paw prints.',
      },
      {
        title: 'Down the river',
        text: 'Take a floatie from the rack and let the water carry you. Whoever comes up behind you holds on.',
      },
      { title: 'Hot springs', text: 'Sit in the warm water, best while it snows.' },
    ],
    film: 'swimming',
  },
  {
    id: 'fishing',
    title: 'Fishing',
    icon: 'FishSymbol',
    text: `Cast your line and watch the water. A shadow swims up, looks at the bobber, and then it bites. There are ${LIMITS.catches} things to catch, some of them old shoes, and one is a secret.`,
    points: [
      { title: 'Big ones fight', text: "Let go when they swim off, and pull when they're tired." },
      { title: 'Show it around', text: 'Carry your catch with you, roast it over the fire, or let it go again.' },
      { title: 'Your collection', text: 'It remembers everything you ever caught, and your biggest of each.' },
      { title: 'Different water', text: 'The river, the shore and the open sea each have their own fish.' },
    ],
    film: 'fishing-fight',
  },
  {
    id: 'fire',
    title: 'Around the fire',
    icon: 'Flame',
    text: "There are no levels and no points. You do these things because they're nice, and nicer with someone next to you.",
    points: [
      {
        title: 'Embers',
        text: 'When one of the small fires is out, kneel down and blow on the embers until it burns.',
      },
      {
        title: 'Cooking',
        text: 'Marshmallows, stick bread, corn, sausages, mushrooms or your own fish. Turn it, and take it off before it burns.',
      },
      { title: 'Something warm', text: "Fill a mug from the pot. If there's soup, take a bowl." },
      { title: 'Board games', text: 'Tic-tac-toe, connect four, checkers and chess, at the tables on the big island.' },
      { title: 'Snowballs', text: "When there's snow, you can throw it." },
      { title: 'A picture together', text: 'Everyone gets a few seconds to look at the camera.' },
    ],
    film: 'cooking',
  },
  {
    id: 'sky',
    title: 'Sky and seasons',
    icon: 'CloudSun',
    text: `A day on the island takes ${LIMITS.dayMinutes} minutes. The seasons go by the real calendar, so when it's winter in the game, there's snow on the trees.`,
    points: [
      {
        title: 'Weather',
        text: 'Sun, clouds, fog, rain, thunderstorms, and snow in winter. You see it on the sea first.',
      },
      { title: 'Nights', text: 'Take out your lantern. On some clear nights, there are northern lights.' },
      { title: 'Christmas', text: 'A big tree, lights, presents and a snowman, all through December.' },
      { title: 'More holidays', text: "New Year's fireworks, Valentine's Day, Easter, Pride and Halloween." },
      { title: 'Your own sky', text: 'Like it better at night? Pick a time and weather that only you see.' },
    ],
    film: 'sea-weather',
  },
  {
    id: 'camp',
    title: 'Your own camp',
    icon: 'Tent',
    text: 'Sign in with Discord and make a camp, on an island you like. Send your friends the link, and they come straight to your fire.',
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
