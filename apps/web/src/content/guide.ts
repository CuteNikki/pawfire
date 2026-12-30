import { LIMITS } from './facts';
import type { Icon } from './facts';

export interface Step {
  title: string;
  text: string;
}

export interface ControlRow {
  action: string;
  /** The keys, buttons or gestures for it. Any one of them does it. */
  keys: readonly string[];
  /** What the same buttons are called on a PlayStation controller, where that's different. */
  playstation?: readonly string[];
}

export interface ControlTable {
  id: 'keyboard' | 'controller' | 'phone';
  title: string;
  icon: Icon;
  rows: readonly ControlRow[];
  note: string;
}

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

export interface ChatCommand {
  /** Its name in the game, without the slash. */
  name: string;
  /** What to type. */
  usage: string;
  about: string;
}

export interface CommandGroup {
  id: string;
  title: string;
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
    text: 'Tell them to open pawfire.xyz and join the same camp. Then walk up to them, press E and pick Hug.',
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
      { action: 'Walk', keys: ['Left stick'] },
      { action: 'Look around', keys: ['Right stick'] },
      { action: 'Run', keys: ['RT'], playstation: ['R2'] },
      { action: 'Jump, or get up', keys: ['A'], playstation: ['Cross'] },
      {
        action: 'Crouch, go back, or say yes to a hug or to food',
        keys: ['B'],
        playstation: ['Circle'],
      },
      { action: "Use what's in front of you", keys: ['X'], playstation: ['Square'] },
      { action: "Do something with who's next to you", keys: ['Y'], playstation: ['Triangle'] },
      { action: 'Emotes and dances', keys: ['LB'], playstation: ['L1'] },
      { action: 'Lantern or torch', keys: ['RB'], playstation: ['R1'] },
      { action: 'Talk to those nearby (hold)', keys: ['LT'], playstation: ['L2'] },
      { action: 'Talk to your party (hold)', keys: ['D-pad left'] },
      { action: 'Make a snowball, and throw it', keys: ['D-pad right'] },
      { action: 'Zoom', keys: ['D-pad up', 'D-pad down'] },
      { action: "See who's here", keys: ['View'], playstation: ['Create'] },
      { action: 'Menu', keys: ['Menu'], playstation: ['Options'] },
    ],
    note: 'Connect it and press any button. The game then shows the names of your own buttons.',
  },
  {
    id: 'phone',
    title: 'Phone and tablet',
    icon: 'Smartphone',
    rows: [
      { action: 'Walk', keys: ['Left thumb'] },
      { action: 'Run', keys: ['Push further'] },
      { action: 'Look around', keys: ['Right thumb'] },
      { action: 'Zoom', keys: ['Two fingers'] },
      { action: 'Do something with someone', keys: ['Tap their name'] },
      { action: 'Sit, fish, cook and more', keys: ['Tap what the game offers'] },
      { action: 'Jump', keys: ['Arrow up, bottom right'] },
      { action: 'Crouch (tap again to crawl)', keys: ['Arrow down, bottom right'] },
      { action: 'Make a snowball, and throw it', keys: ['Snowflake, bottom right'] },
      { action: 'Emotes and dances', keys: ['Smiley, top right'] },
      { action: 'Lantern or torch', keys: ['Flame, top right'] },
      { action: 'Microphone on or off', keys: ['Microphone, top right'] },
      { action: 'Chat', keys: ['Speech bubble, top right'] },
      { action: "See who's here", keys: ['Number of players, top right'] },
      { action: 'Menu', keys: ['Three lines, top right'] },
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
      `Press Escape > Camp > Copy invite, and send it to your friends. They can also type the code with ${LIMITS.codeLetters} letters and numbers under Camps > Join with a code.`,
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

/** The most useful ones for the chat. /help in the game shows all of them. */
export const COMMAND_GROUPS: readonly CommandGroup[] = [
  {
    id: 'people',
    title: 'People',
    commands: [
      { name: 'whisper', usage: '/w @name hi', about: 'Only they can read it. /msg does the same.' },
      { name: 'reply', usage: '/r hi', about: 'Answers the last whisper.' },
      { name: 'friend', usage: '/friend add @name', about: 'Asks someone to be friends.' },
      {
        name: 'party',
        usage: '/party invite @name',
        about:
          'Asks someone into your party. /party go takes you to its leader, and /party warp brings the others to you.',
      },
      { name: 'partychat', usage: '/pc hi', about: 'Only your party can read it.' },
      { name: 'volume', usage: '/volume @name 50', about: 'Makes their voice louder or quieter, from 0 to 200.' },
    ],
  },
  {
    id: 'fun',
    title: 'Fun',
    commands: [
      { name: 'wave', usage: '/wave', about: 'Works with every emote, such as /laugh or /sleep.' },
      { name: 'dance', usage: '/dance disco', about: 'Picks one of the dances.' },
      { name: 'hug', usage: '/hug @name', about: 'Opens your arms for someone close by.' },
      { name: 'me', usage: '/me looks at the stars', about: 'Tells everyone what you do.' },
      { name: 'roll', usage: '/roll', about: 'Rolls a die for everyone to see.' },
      { name: 'flip', usage: '/flip', about: 'Flips a coin.' },
      { name: 'afk', usage: '/afk', about: "Shows that you're away, until you move." },
    ],
  },
  {
    id: 'places',
    title: 'Camps and places',
    commands: [
      { name: 'invite', usage: '/invite', about: 'Copies the link to the camp you are at.' },
      { name: 'camp', usage: '/camp CODE', about: 'Goes to the camp with that code.' },
      { name: 'respawn', usage: '/respawn', about: 'Takes you back to the fire when you are stuck.' },
      { name: 'time', usage: '/time night', about: 'Changes the time at your own camp.' },
      { name: 'weather', usage: '/weather snow', about: 'Changes the weather at your own camp.' },
      { name: 'season', usage: '/season winter', about: 'Changes the season at your own camp.' },
    ],
  },
  {
    id: 'peace',
    title: 'Peace and quiet',
    commands: [
      { name: 'mute', usage: '/mute @name', about: "You don't hear their voice anymore." },
      { name: 'block', usage: '/block @name', about: 'Keeps them away from you. You need an account for it.' },
      { name: 'report', usage: '/report @name', about: 'Tells the game moderators about them.' },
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
