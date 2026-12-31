import type { Button, Gesture } from '@/components/site/guide/prompt';

import { LIMITS } from './facts';
import type { Icon } from './facts';

export interface Step {
  title: string;
  text: string;
}

export interface ControlRow {
  action: string;
  /** The keys for it. Any one of them does it. */
  keys: readonly string[];
}

export interface ButtonRow {
  action: string;
  /** Which one of a controller. */
  button: Button;
}

/** What fingers do for it, or a button of the game, and where that is. */
export type TouchRow = { action: string; where: string } & (
  | { gesture: Gesture; /** Whether it's for the left hand. */ isLeft?: boolean }
  | { icon: Icon; /** What it looks like, for those who can't see it. */ look: string }
);

interface Table<Id extends string, Row> {
  id: Id;
  title: string;
  icon: Icon;
  rows: readonly Row[];
  note: string;
}
export type ControlTable = Table<'keyboard', ControlRow> | Table<'controller', ButtonRow> | Table<'phone', TouchRow>;

export interface Section {
  id: string;
  title: string;
  icon: Icon;
  text: string;
  steps: readonly string[];
}

export interface Mark {
  id: string;
  title: string;
  text: string;
  icon: Icon;
  color: 'blue' | 'ember' | 'green' | 'quiet';
}

/** Who can use a command, where it isn't everyone: the leader of a party, or whoever has a say at a camp. */
export type CommandRank = 'leader' | 'owner' | 'team';

export interface ChatWord {
  /** What to type after the command. */
  word: string;
  /** What comes after it. */
  needs?: string;
  about: string;
  /** Other names for it. */
  also?: readonly string[];
  rank?: CommandRank;
}

export interface ChatCommand {
  /** Its full name in the game, without the slash. */
  name: string;
  /** What comes after it. Those with words have it there. */
  needs?: string;
  about: string;
  /** Other names for it, without the slash. */
  also?: readonly string[];
  /** Who can change what it's about. */
  rank?: CommandRank;
  words?: readonly ChatWord[];
  /** Whether its words are commands of their own, such as /wave. */
  isOptional?: boolean;
}

export interface CommandGroup {
  id: string;
  title: string;
  text?: string;
  commands: readonly ChatCommand[];
}

export interface Tip {
  id: string;
  title: string;
  icon: Icon;
  tips: readonly string[];
}

/** From opening the page to sitting at the fire with a friend. */
export const FIRST_STEPS: readonly Step[] = [
  {
    title: 'Open the game',
    text: 'Go to pawfire.xyz and press Play now. It works on computers, phones and tablets. The first time takes a little longer to load.',
  },
  {
    title: 'Pick your animal',
    text: 'Press Play now in the menu, type a name and choose an animal. Not sure? Press "Surprise me". You can change all of it later.',
  },
  {
    title: "Join Everyone's camp",
    text: "That's the big island. You start close to its fire.",
  },
  {
    title: 'Walk around',
    text: 'On a computer, walk with W, A, S and D and look around with the mouse. On a phone, your left thumb walks and your right thumb looks.',
  },
  {
    title: 'Sit down at the fire',
    text: 'Go up to a log and press F, or tap Sit on a phone.',
  },
  {
    title: 'Bring a friend',
    text: 'Tell them to open pawfire.xyz and join the same camp. Then walk up to them, press E, or tap their name, and pick Hug.',
  },
];

export const CONTROLS: readonly ControlTable[] = [
  {
    id: 'keyboard',
    title: 'Keyboard and mouse',
    icon: 'Keyboard',
    rows: [
      { action: 'Walk', keys: ['W', 'A', 'S', 'D', 'Arrow keys'] },
      { action: 'Run', keys: ['Shift'] },
      { action: 'Look around', keys: ['Mouse'] },
      { action: 'Zoom', keys: ['Mouse wheel'] },
      { action: 'Jump, or get up', keys: ['Space'] },
      { action: 'Crouch (press again to crawl)', keys: ['C'] },
      { action: "Use what's in front of you: sit, fish, cook", keys: ['F'] },
      { action: "Do something with who's next to you: hug, pat, add as a friend", keys: ['E'] },
      { action: 'Say yes to a hug or to food', keys: ['R'] },
      { action: 'Emotes and dances', keys: ['Q'] },
      { action: 'Quick emotes', keys: ['1 to 6'] },
      { action: 'Lantern or torch', keys: ['T'] },
      { action: 'Make a snowball, and throw it', keys: ['X'] },
      { action: 'Chat', keys: ['Enter'] },
      { action: 'Talk to those nearby (hold)', keys: ['V'] },
      { action: 'Talk to your party (hold)', keys: ['B'] },
      { action: "See who's here", keys: ['Tab'] },
      { action: 'Map', keys: ['M'] },
      { action: 'Hide everything for a picture', keys: ['P'] },
      { action: 'Menu', keys: ['Escape'] },
    ],
    note: 'You can change the keys in Settings > Controls.',
  },
  {
    id: 'controller',
    title: 'Controller',
    icon: 'Gamepad2',
    rows: [
      { action: 'Walk', button: 'left_stick' },
      { action: 'Look around', button: 'right_stick' },
      { action: 'Run', button: 'r2' },
      { action: 'Jump, or get up', button: 'south' },
      { action: 'Crouch, go back, or say yes to a hug or to food', button: 'east' },
      { action: "Use what's in front of you", button: 'west' },
      { action: "Do something with who's next to you", button: 'north' },
      { action: 'Emotes and dances', button: 'l1' },
      { action: 'Lantern or torch', button: 'r1' },
      { action: 'Talk to those nearby (hold)', button: 'l2' },
      { action: 'Talk to your party (hold)', button: 'left' },
      { action: 'Make a snowball, and throw it', button: 'right' },
      { action: 'Zoom', button: 'up_down' },
      { action: "See who's here", button: 'view' },
      { action: 'Menu', button: 'menu' },
    ],
    note: 'Connect it and press any button. The game then shows the buttons of yours, also those of Nintendo and Steam.',
  },
  {
    id: 'phone',
    title: 'Phone and tablet',
    icon: 'Smartphone',
    rows: [
      { action: 'Walk', gesture: 'drag', isLeft: true, where: 'Left thumb' },
      { action: 'Run', gesture: 'drag', isLeft: true, where: 'Push further' },
      { action: 'Look around', gesture: 'drag', where: 'Right thumb' },
      { action: 'Zoom', gesture: 'pinch', where: 'Two fingers' },
      { action: 'Do something with someone', gesture: 'tap', where: 'Tap their name' },
      { action: 'Sit, fish, cook and more', gesture: 'tap', where: 'Tap what the game offers' },
      { action: 'Jump', icon: 'ChevronsUp', look: 'Arrow up', where: 'Bottom right' },
      { action: 'Crouch (tap again to crawl)', icon: 'ChevronsDown', look: 'Arrow down', where: 'Bottom right' },
      { action: 'Make a snowball, and throw it', icon: 'Snowflake', look: 'Snowflake', where: 'Bottom right' },
      { action: 'Emotes and dances', icon: 'FaceSlightlySmiling', look: 'Smiley', where: 'Top right' },
      { action: 'Lantern or torch', icon: 'Flame', look: 'Flame', where: 'Top right' },
      { action: 'Microphone on or off', icon: 'Mic', look: 'Microphone', where: 'Top right' },
      { action: 'Chat', icon: 'MessageCircle', look: 'Speech bubble', where: 'Top right' },
      { action: "See who's here", icon: 'Users', look: 'Number of players', where: 'Top right' },
      { action: 'Menu', icon: 'Menu', look: 'Three lines', where: 'Top right' },
    ],
    note: 'Left-handed? In Settings > Controls, you can swap the thumbs and make the buttons bigger.',
  },
];

export const SECTIONS: readonly Section[] = [
  {
    id: 'camp',
    title: 'Make your own camp',
    icon: 'Tent',
    text: 'You need to sign in with Discord for this. Your friends only need the link.',
    steps: [
      'Open "Your camp" in the menu.',
      `Give it a name, and choose who can come and for how many there is room. Up to ${LIMITS.campTo} fit in.`,
      'Pick an island, and the time and weather if you like.',
      'Press "Make camp and join".',
      `Open the menu with Escape, or with the three lines on a phone, and press Camp > Copy invite. Send that to your friends. They can also type the code with ${LIMITS.codeLetters} letters and numbers under Camps > Join with a code. If the code got around too far, get a new one right below it.`,
    ],
  },
  {
    id: 'parties',
    title: 'Start a party',
    icon: 'PartyPopper',
    text: `Up to ${LIMITS.party} of you stay together: when the leader goes to another camp, everyone comes along. No account needed.`,
    steps: [
      'Open the menu with Escape, or with the three lines on a phone, and press Party > Create a party.',
      'Invite someone at your camp, or a friend anywhere.',
      'Hold B to talk to your party, wherever each of you is. On a phone, tap the headset.',
    ],
  },
  {
    id: 'voice',
    title: 'Talk with your voice',
    icon: 'Mic',
    text: 'You need to sign in with Discord to talk. Listening works without it.',
    steps: [
      'Hold V and talk. On a phone, tap the microphone, and tap it again when you are done.',
      'Your browser asks for the microphone the first time. Say yes.',
      "Whoever is close hears you well. From further away, you're quieter, and at some point not there at all.",
      'Rather not hold a key? Choose "Always on" in Settings > Audio.',
      'Someone is too loud? Press Tab, or tap the number of players on a phone. Find their name and turn them down.',
    ],
  },
];

/** Every command that players have, the same as in the game. Those for whoever looks after the whole game are left out. */
export const COMMAND_GROUPS: readonly CommandGroup[] = [
  {
    id: 'people',
    title: 'People',
    commands: [
      {
        name: 'whisper',
        needs: '@name message',
        about: 'Only they can read it. Friends get it at any camp.',
        also: ['w', 'msg', 'tell', 'dm', 'message'],
      },
      { name: 'reply', needs: 'message', about: 'Answers whoever whispered to you last.', also: ['r'] },
      {
        name: 'party',
        about: 'Keeps you together, across camps.',
        also: ['p'],
        words: [
          { word: 'create', about: 'Starts a party.' },
          { word: 'invite', needs: '@name', about: 'Asks someone at your camp, or a friend anywhere.' },
          { word: 'join', needs: '@name', about: 'Goes into their party.', also: ['accept'] },
          { word: 'decline', needs: '@name', about: 'Says no to their invitation.' },
          { word: 'leave', about: 'You go on without them.' },
          { word: 'go', about: "Brings you to the camp where your party's leader is." },
          { word: 'list', about: 'Shows who is in your party, and where they are.' },
          { word: 'warp', about: 'Brings everyone to your camp.', rank: 'leader' },
          { word: 'public', about: 'Anyone can join.', rank: 'leader' },
          { word: 'private', about: 'Only those with an invitation can join.', rank: 'leader' },
          { word: 'promote', needs: '@name', about: 'Makes them the leader.', rank: 'leader' },
          { word: 'kick', needs: '@name', about: 'Takes them out of the party.', rank: 'leader' },
          { word: 'disband', about: 'Ends the party for everyone.', rank: 'leader' },
        ],
      },
      { name: 'partychat', needs: 'message', about: 'Only your party can read it.', also: ['pc'] },
      {
        name: 'friend',
        about: 'Looks after your friends. Needs an account.',
        also: ['friends'],
        words: [
          { word: 'add', needs: '@name', about: 'Asks someone at your camp to be friends.' },
          { word: 'accept', needs: '@name', about: 'Says yes to someone who asks.' },
          { word: 'decline', needs: '@name', about: 'Says no, without telling them.' },
          { word: 'remove', needs: '@name', about: 'Ends the friendship.' },
          { word: 'list', about: 'Shows who is online, and where they are.' },
        ],
      },
      { name: 'players', about: 'Shows who is at the camp.' },
    ],
  },
  {
    id: 'fun',
    title: 'Fun',
    commands: [
      {
        name: 'emote',
        about: 'Shows how you feel. Each one is a command of its own, too.',
        isOptional: true,
        words: [
          { word: 'wave', about: 'Says hello.' },
          { word: 'bow', about: 'Very polite.' },
          { word: 'yes', about: 'Nods.' },
          { word: 'no', about: 'Shakes your head.' },
          { word: 'shrug', about: 'Who knows.' },
          { word: 'kiss', about: 'Blows a kiss.' },
          { word: 'cheer', about: 'Hooray.' },
          { word: 'laugh', about: 'That was funny.' },
          { word: 'love', about: 'Your heart beats faster.' },
          { word: 'shy', about: 'Hides a little.' },
          { word: 'gasp', about: 'What a surprise.' },
          { word: 'cry', about: 'So sad.' },
          { word: 'grumpy', about: 'Not amused.' },
          { word: 'sit', about: 'Takes a seat, or gets up.' },
          { word: 'lie', about: 'Lies down, or rolls over.' },
          { word: 'sleep', about: 'Good night, or good morning.' },
          { word: 'stretch', about: 'Long and slow.' },
        ],
      },
      {
        name: 'dance',
        about: 'Dances a mix, or one move.',
        words: [
          { word: 'sidestep', about: 'From side to side.' },
          { word: 'groove', about: 'Nice and easy.' },
          { word: 'kick', about: 'Legs up.', also: ['kicks'] },
          { word: 'arms', about: 'Paws up.', also: ['paws'] },
          { word: 'disco', about: 'Points at the stars.' },
          { word: 'hips', about: 'Swings them.' },
          { word: 'twist', about: 'Round and round.' },
        ],
      },
      { name: 'hug', needs: '@name', about: 'Opens your arms for them, or hugs them back.' },
      { name: 'pat', needs: '@name', about: 'Pats someone close by.' },
      { name: 'me', needs: 'looks at the stars', about: 'Tells everyone at the camp what you do.' },
      { name: 'afk', about: "Shows that you're away, until you move.", also: ['away'] },
      { name: 'roll', about: 'Rolls a die, for everyone to see.', also: ['dice'] },
      { name: 'flip', about: 'Flips a coin, for everyone to see.', also: ['coin'] },
      { name: 'snowball', about: 'Makes a snowball, or throws it.' },
      {
        name: 'cook',
        about: 'Cooks something at a fire that burns.',
        words: [
          { word: 'marshmallow', about: 'Sweet, and gone in no time.' },
          { word: 'bread', about: 'Dough around a stick.' },
          { word: 'sausage', about: 'Hearty.' },
          { word: 'corn', about: 'Straight from the cob.' },
          { word: 'mushroom', about: 'From the forest.' },
        ],
      },
      {
        name: 'light',
        about: 'Takes out your lantern or torch, or puts it away.',
        also: ['lantern', 'torch', 'lamp'],
      },
      { name: 'floatie', about: 'Puts on your floatie, or takes it off.' },
      { name: 'photo', about: 'Hides everything for a picture.' },
    ],
  },
  {
    id: 'places',
    title: 'Getting around',
    commands: [
      {
        name: 'camp',
        needs: 'code',
        about: 'Goes to the camp with that code. Without one, it tells which camp this is.',
      },
      { name: 'invite', about: "Copies the link to the camp you're at." },
      { name: 'map', about: 'Shows the island.' },
      { name: 'respawn', about: "Takes you back to the fire when you're stuck.", also: ['stuck'] },
      {
        name: 'help',
        needs: 'word',
        about: 'Shows what there is, by groups, or whatever has to do with that word.',
        also: ['commands', '?'],
      },
    ],
  },
  {
    id: 'own-camp',
    title: 'At your own camp',
    text: 'To change something, you need a camp of your own, or to help at one. Typed alone, such as /time, they tell anyone how it is right now.',
    commands: [
      {
        name: 'time',
        about: 'Changes the time for everyone.',
        rank: 'team',
        words: [
          { word: 'sunrise', about: 'Makes it 6:00.' },
          { word: 'day', about: 'Makes it 12:00.' },
          { word: 'sunset', about: 'Makes it 19:30.' },
          { word: 'night', about: 'Makes it 23:00.' },
          { word: '18:30', about: 'Any other time works, too.' },
          { word: 'here', about: 'The real time where you are, for everyone.' },
          { word: 'Berlin', about: 'The real time in a big city.' },
          { word: 'stop', about: 'It stays what it is.' },
          { word: 'go', about: 'It goes on.' },
        ],
      },
      {
        name: 'weather',
        about: 'Changes the weather for everyone.',
        rank: 'team',
        words: [
          { word: 'clear', about: 'Sun, or stars.' },
          { word: 'cloudy', about: 'Mostly clouds.' },
          { word: 'rain', about: 'Better get into a tent.' },
          { word: 'storm', about: 'Rain and lightning.' },
          { word: 'fog', about: "You can't see far." },
          { word: 'snow', about: 'It settles on everything.' },
          { word: 'blizzard', about: 'Snow, and a storm that howls.' },
          { word: 'aurora', about: 'A clear night with northern lights.' },
          { word: 'stop', about: 'It stays what it is.' },
          { word: 'go', about: 'It comes and goes by itself.' },
        ],
      },
      {
        name: 'season',
        about: 'Changes the season for everyone.',
        rank: 'team',
        words: [
          { word: 'spring', about: 'Trees in blossom.' },
          { word: 'summer', about: 'Green all over.' },
          { word: 'fall', about: 'Orange trees, and fallen leaves.' },
          { word: 'winter', about: 'Snow everywhere.' },
          { word: 'valentines', about: 'Hearts and balloons.' },
          { word: 'easter', about: 'A tree full of eggs, and more in the grass.' },
          { word: 'pride', about: 'Rainbows everywhere.' },
          { word: 'halloween', about: 'Pumpkins, bats and a few ghosts.' },
          { word: 'christmas', about: 'Winter with lights and a tree.' },
          { word: 'newyear', about: 'Christmas in gold, with fireworks at night.' },
          { word: 'stop', about: 'It stays what it is.' },
          { word: 'go', about: 'It changes by itself.' },
        ],
      },
      {
        name: 'gamerules',
        about: 'Decides what changes by itself, and how fast.',
        also: ['gamerule'],
        rank: 'team',
        words: [
          { word: 'timeCycle', needs: 'off', about: 'Lets time go on by itself: on or off.' },
          { word: 'dayMinutes', needs: '40', about: 'How many minutes a day takes, from 1 to 1440.' },
          { word: 'weatherCycle', needs: 'off', about: 'Lets the weather change by itself: on or off.' },
          { word: 'weatherMinutes', needs: '20', about: 'How many minutes weather lasts, from 1 to 1440.' },
          { word: 'seasonCycle', needs: 'off', about: 'Lets the seasons change by themselves: on or off.' },
          {
            word: 'seasonDays',
            needs: '7',
            about: "How many of the camp's days a season has, from 1 to 100. With calendar, it's the same as outside.",
          },
          { word: 'auroras', needs: 'always', about: 'How often there are northern lights: rare, always or never.' },
        ],
      },
      {
        name: 'seed',
        about: 'Puts the camp on another island. Each one has a number.',
        rank: 'owner',
        words: [
          { word: 'new', about: 'Any new island.' },
          { word: '123456', about: 'The island with that number.' },
        ],
      },
      {
        name: 'camp-moderator',
        needs: '@name',
        about: 'Makes them a moderator of this camp, or ends it.',
        rank: 'owner',
      },
    ],
  },
  {
    id: 'peace',
    title: 'Peace and quiet',
    commands: [
      { name: 'mute', needs: '@name', about: "You don't hear their voice anymore." },
      { name: 'unmute', needs: '@name', about: 'You hear them again.' },
      { name: 'volume', needs: '@name 50', about: 'Makes their voice louder or quieter, from 0 to 200.' },
      { name: 'block', needs: '@name', about: 'Keeps them away from you. You need an account for it.' },
      { name: 'unblock', needs: '@name', about: 'Lets them come near you again.' },
      { name: 'report', needs: '@name', about: 'Tells the game moderators about them.' },
    ],
  },
];

/** What can stand next to a name in the game. */
export const MARKS: readonly Mark[] = [
  {
    id: 'official',
    title: 'Official camp',
    text: "Everyone's camp, the big island that we look after. It's always at the top of the list.",
    icon: 'BadgeCheck',
    color: 'blue',
  },
  {
    id: 'developer',
    title: 'Developer',
    text: 'Makes Pawfire and looks after the whole game.',
    icon: 'ShieldCheck',
    color: 'blue',
  },
  {
    id: 'game-moderator',
    title: 'Game moderator',
    text: 'Reads the reports, and steps in at any camp if someone breaks the rules.',
    icon: 'Shield',
    color: 'blue',
  },
  {
    id: 'owner',
    title: 'Owner',
    text: 'The camp is theirs. In the list of your party, it shows who leads it.',
    icon: 'Crown',
    color: 'ember',
  },
  {
    id: 'camp-moderator',
    title: 'Camp moderator',
    text: 'Helps the owner, but only at this one camp. They can send someone out or change the weather.',
    icon: 'Tent',
    color: 'green',
  },
  {
    id: 'away',
    title: 'Away',
    text: "Still at the camp, but not looking at the game. They'll be back.",
    icon: 'Moon',
    color: 'quiet',
  },
];

export const TIPS: readonly Tip[] = [
  {
    id: 'slow',
    title: 'It runs slowly',
    icon: 'Gauge',
    tips: [
      'Set Settings > Graphics > Quality to Low. A lower resolution there helps too.',
      'On a computer, get the program from the Download page. It runs best.',
      'Close other tabs and programs, especially videos.',
      'Look in the settings of your browser if hardware acceleration is on. Without it, everything is slow.',
      'Phone getting warm? Limit the frame rate in Settings > Graphics. That saves battery, too.',
    ],
  },
  {
    id: 'sound',
    title: "I don't hear anything",
    icon: 'VolumeX',
    tips: [
      'Look at the volumes in Settings > Audio.',
      "Check that the tab isn't muted in your browser, and that the right speakers or headphones are picked.",
      'The game gets quiet while you look at another tab. That can be changed in Settings > Audio.',
      "Don't hear someone talk? Go closer to them. Some camps also have the voice chat turned off.",
    ],
  },
  {
    id: 'microphone',
    title: 'Nobody hears me',
    icon: 'MicOff',
    tips: [
      'Sign in with Discord. Guests can only listen.',
      'Allow the microphone for pawfire.xyz in the settings of your browser.',
      'Pick the right microphone in Settings > Audio. The test there shows if it hears you.',
      'Hold V while you talk, or tap the microphone on a phone.',
    ],
  },
];
