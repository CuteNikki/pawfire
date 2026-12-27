import {
  isLandSeed,
  LIMITS,
  newSeed,
  parseRule,
  placeOf,
  RULE_NAMES,
  RULE_OPTIONS,
  type Pace,
  type Role,
  type RuleChange,
  type RuleName,
  type Season,
  type TimeChange,
  type WeatherChange,
} from '@campfire/shared';

import { nameAtStart } from './mentions';
import { seasonWords } from './season-words';

export interface Someone {
  id: string;
  name: string;
  /** The id of the friendship, for writing to them wherever they go. */
  friend?: string;
}
/** Those the player has something to do with, wherever they are. */
export type Circle = Record<
  | 'friends'
  | 'asking'
  | 'blocked'
  /** Friends who are somewhere else. */
  | 'elsewhere'
  /** Those who want the player in their party. */
  | 'invites'
  | 'party',
  readonly Someone[]
> & {
  /** What the player is in their party, if they are in one. */
  role: 'leader' | 'member' | null;
  /** Whether the camp they are at is theirs. */
  owns: boolean;
  /** Whether they look after the whole game. */
  staff: Role | null;
  isPublic: boolean;
  /** Whether they aren't at a camp yet. */
  inMenu: boolean;
};
export const NOBODY: Circle = {
  friends: [],
  asking: [],
  blocked: [],
  elsewhere: [],
  invites: [],
  party: [],
  role: null,
  owns: false,
  staff: null,
  isPublic: false,
  inMenu: false,
};

/** What can be done about friends. */
export const FRIEND_WORDS = {
  add: 'Asks someone at the camp',
  accept: 'Says yes to someone who asks',
  decline: 'Says no, without telling them',
  remove: 'Ends it',
  list: 'Who is online, and where',
};
export type FriendWord = keyof typeof FRIEND_WORDS;

/** What can be done about parties. */
export const PARTY_WORDS = {
  create: 'Starts one',
  invite: 'Asks someone here, or a friend',
  join: "Goes into someone's party",
  decline: 'Says no to an invitation',
  leave: 'You go on without them',
  public: 'Anyone can join',
  private: 'Only for those with an invite',
  warp: 'Brings everyone to your camp',
  promote: 'Someone else leads',
  kick: 'Takes someone out',
  disband: 'Ends it for everyone',
  list: 'Who is in it, and where',
};
export type PartyWord = keyof typeof PARTY_WORDS;
/** Those that aren't about anyone. */
const ALONE = ['create', 'leave', 'public', 'private', 'warp', 'disband', 'list'] as const;
type Alone = (typeof ALONE)[number];
const isAlone = (word: PartyWord): word is Alone => (ALONE as readonly string[]).includes(word);

/** Other names for them. */
const PARTY_ALIASES: Partial<Record<string, PartyWord>> = { accept: 'join' };

/** Those that do something for whoever is in a party, leads one or is in none. */
function partyWordsFor({ role, isPublic, invites, inMenu }: Circle): PartyWord[] {
  if (role === 'leader') {
    const open = isPublic ? 'private' : 'public';
    return ['invite', open, ...(inMenu ? [] : (['warp'] as const)), 'promote', 'kick', 'leave', 'disband', 'list'];
  }
  const answers: PartyWord[] = invites.length ? ['join', 'decline'] : [];
  if (role === 'member') return ['invite', 'leave', ...answers, 'list'];
  return [...answers, 'create', 'invite', ...(invites.length ? [] : (['join'] as const)), 'list'];
}

/** What can be typed into the chat after a slash. */
export const COMMANDS = [
  { name: 'whisper', short: 'w', needs: '@name message', about: 'Only they can read it, and friends anywhere' },
  { name: 'friend', short: 'friends', needs: 'add @name', about: 'Who is online, or adds and removes someone' },
  { name: 'party', short: 'p', needs: 'invite @name', about: 'Stays together, across camps' },
  { name: 'partychat', short: 'pc', needs: 'message', about: 'Only your party can read it' },
  { name: 'mute', short: null, needs: '@name', about: "You don't hear their voice" },
  { name: 'unmute', short: null, needs: '@name', about: 'You hear them again' },
  { name: 'block', short: null, needs: '@name', about: "They can't come to your camp or talk to you" },
  { name: 'unblock', short: null, needs: 'name', about: 'Lets them again' },
  { name: 'report', short: null, needs: '@name', about: 'Tells the game moderators about them' },
  {
    name: 'camp-moderator',
    short: null,
    needs: '@name',
    about: 'They help with this camp only, or not anymore',
  },
  { name: 'time', short: null, needs: 'night, 18:30, Berlin', about: 'What time it is, or changes it' },
  { name: 'weather', short: null, needs: 'rain, aurora, stop, go', about: 'What the weather is, or changes it' },
  { name: 'season', short: null, needs: 'fall, winter, stop, go', about: 'Which season it is, or changes it' },
  { name: 'gamerules', short: 'gamerule', needs: 'dayMinutes 40', about: 'What changes by itself, and how fast' },
  { name: 'seed', short: null, needs: 'new, 123456', about: 'Which island this is, or goes to another one' },
  { name: 'respawn', short: 'stuck', needs: null, about: 'Takes you back to the fire' },
  { name: 'help', short: null, needs: null, about: 'Shows this list' },
  { name: 'fly', short: null, needs: null, about: 'Starts or stops flying' },
  { name: 'vanish', short: null, needs: null, about: 'Nobody sees you, or everyone again' },
  { name: 'goto', short: 'tp', needs: '@name', about: 'Takes you to them' },
  { name: 'bring', short: null, needs: '@name', about: 'Brings them to you' },
  { name: 'moderate', short: null, needs: '@name', about: 'Warns, kicks or bans them from the whole game' },
  { name: 'announce', short: null, needs: 'message', about: 'Everyone who plays reads it' },
] as const;
export type Command = (typeof COMMANDS)[number];
/** Those only for who looks after the game, and the least it takes. */
const STAFF: Partial<Record<Command['name'], Role>> = {
  fly: 'moderator',
  vanish: 'moderator',
  goto: 'moderator',
  bring: 'moderator',
  moderate: 'moderator',
  announce: 'developer',
};
/** What works in the menu too, as it isn't about a camp. */
const ANYWHERE: readonly Command['name'][] = ['whisper', 'friend', 'party', 'partychat', 'unblock', 'help'];
/** All that someone can use. */
export const commandsFor = ({ staff, inMenu, owns }: Pick<Circle, 'staff' | 'inMenu' | 'owns'>) =>
  COMMANDS.filter(({ name }) => {
    const least = STAFF[name];
    if (inMenu && !ANYWHERE.includes(name)) return false;
    if (name === 'camp-moderator') return owns;
    return !least || staff === 'developer' || staff === least;
  });

/** What can be said instead of an hour, and what it does. */
export const TIMES = {
  sunrise: { change: { hour: 6 }, about: '6:00' },
  day: { change: { hour: 12 }, about: '12:00' },
  sunset: { change: { hour: 19.5 }, about: '19:30' },
  night: { change: { hour: 23 }, about: '23:00' },
  here: {
    change: { zone: new Intl.DateTimeFormat().resolvedOptions().timeZone },
    about: 'Your own time zone, for everyone',
  },
  stop: { change: { moves: false }, about: 'It stays what it is' },
  go: { change: { moves: true }, about: 'It goes on' },
} as const satisfies Record<string, { change: TimeChange; about: string }>;
export type TimeWord = keyof typeof TIMES;
const isTimeWord = (word: string): word is TimeWord => Object.hasOwn(TIMES, word);

/** Big cities that no time zone is named after, with the one they're in. */
const OTHER_PLACES: Record<string, string> = {
  Barcelona: 'Europe/Madrid',
  Beijing: 'Asia/Shanghai',
  Boston: 'America/New_York',
  Cologne: 'Europe/Berlin',
  Delhi: 'Asia/Kolkata',
  Edinburgh: 'Europe/London',
  Frankfurt: 'Europe/Berlin',
  Hamburg: 'Europe/Berlin',
  Kyoto: 'Asia/Tokyo',
  Kyiv: 'Europe/Kiev',
  'Las Vegas': 'America/Los_Angeles',
  Manchester: 'Europe/London',
  Miami: 'America/New_York',
  Milan: 'Europe/Rome',
  Montreal: 'America/Toronto',
  Mumbai: 'Asia/Kolkata',
  Munich: 'Europe/Berlin',
  Osaka: 'Asia/Tokyo',
  'Rio de Janeiro': 'America/Sao_Paulo',
  'San Francisco': 'America/Los_Angeles',
  Seattle: 'America/Los_Angeles',
  Washington: 'America/New_York',
};
/** Every place whose time can be picked, with its time zone, from A to Z. */
const PLACES = Object.entries({
  ...Object.fromEntries(Intl.supportedValuesOf('timeZone').map((zone) => [placeOf(zone), zone])),
  ...OTHER_PLACES,
})
  .map(([place, zone]) => ({ place, zone }))
  .sort((a, b) => a.place.localeCompare(b.place));

/** What the weather can be, and whether it changes by itself. */
export const SKIES = {
  clear: 'Sun, or stars',
  cloudy: 'Mostly clouds',
  rain: 'Better get into a tent',
  storm: 'Rain and lightning',
  fog: "Can't see far",
  snow: 'It settles on everything',
  blizzard: 'Snow, and a storm that howls',
  aurora: 'A clear night with northern lights',
  stop: 'It stays what it is',
  go: 'It comes and goes by itself',
} as const satisfies Record<WeatherChange, string>;

/** The same for the season. */
export const YEAR = {
  ...seasonWords('about'),
  stop: 'It stays what it is',
  go: 'It changes by itself',
} as const satisfies Record<Season | Pace, string>;

const SWITCH = { on: 'It changes by itself', off: 'It stays what it is' };
/** What each rule is about, and what it can be. Other numbers work too. */
export const RULES: Record<RuleName, { about: string; values: Record<string, string> }> = {
  timeCycle: { about: 'Whether time goes on', values: SWITCH },
  dayMinutes: {
    about: 'How long a day takes',
    values: { 10: 'Quick', 20: 'The usual', 60: 'An hour', 1440: 'As long as a real one' },
  },
  weatherCycle: { about: 'Whether the weather changes', values: SWITCH },
  weatherMinutes: {
    about: 'How long weather lasts',
    values: { 2: 'Quick', 5: 'The usual', 20: 'As long as a usual day' },
  },
  seasonCycle: { about: 'Whether seasons change', values: SWITCH },
  seasonDays: {
    about: 'How many days a season has',
    values: { calendar: 'The same as outside', 1: 'A new one every day', 3: 'Quick', 7: 'A week at the camp' },
  },
  auroras: {
    about: 'How often there are northern lights',
    values: { rare: 'On some clear nights', always: 'Every night, in any weather', never: 'None at all' },
  },
};
/** A rule's value the way it's typed. */
export const ruleText = (value: RuleChange['value']) =>
  value === null ? 'calendar' : typeof value === 'boolean' ? (value ? 'on' : 'off') : String(value);
const RULE_WORDS: Record<string, boolean | null> = { on: true, true: true, off: false, false: false, calendar: null };

function readRule(typed: string): Asked {
  const [name = '', word] = typed.toLowerCase().split(/\s+/);
  if (!name) return { name: 'rule', rule: null, change: null };
  const rule = RULE_NAMES.find((one) => one.toLowerCase() === name);
  if (!rule) return { error: `Try /gamerules with one of these: ${RULE_NAMES.join(', ')}` };
  if (!word) return { name: 'rule', rule, change: null };
  const change = parseRule(
    rule,
    rule in RULE_OPTIONS ? word : Object.hasOwn(RULE_WORDS, word) ? RULE_WORDS[word] : Number(word),
  );
  if (change) return { name: 'rule', rule, change };
  if (rule === 'auroras') return { error: `${rule} can be ${RULE_OPTIONS[rule].join(', ')}` };
  if (!(rule in LIMITS)) return { error: `${rule} can be on or off` };
  const [least, most] = LIMITS[rule as keyof typeof LIMITS];
  return { error: `${rule} can be from ${least} to ${most}${rule === 'seasonDays' ? ', or calendar' : ''}` };
}

/** The commands that take one word out of a few. */
const WORDS = { weather: SKIES, season: YEAR };
export type Changed = keyof typeof WORDS;
export type ChangeOf<Name extends Changed> = keyof (typeof WORDS)[Name];
const isOneOf = <Word extends string>(words: Record<Word, string>, word: string): word is Word =>
  Object.hasOwn(words, word);
/** What a word does. */
export const aboutWord = (picked: Extract<Suggestion, { word: string }>): string =>
  picked.kind === 'time'
    ? TIMES[picked.word].about
    : picked.kind === 'weather'
      ? SKIES[picked.word]
      : picked.kind === 'friend'
        ? FRIEND_WORDS[picked.word]
        : picked.kind === 'party'
          ? PARTY_WORDS[picked.word]
          : YEAR[picked.word];

/** A word for a time, or one as on a clock, such as 18 or 18:30. */
function readTime(typed: string): TimeChange | null {
  if (isTimeWord(typed)) return TIMES[typed].change;
  const found = PLACES.find(({ place }) => place.toLowerCase() === typed);
  if (found) return { zone: found.zone };
  const [, hours, minutes = 0] = (/^(\d{1,2})(?::(\d{2}))?$/.exec(typed) ?? []).map(Number);
  if (hours === undefined || hours > 23 || !(minutes < 60 || Number.isNaN(minutes))) return null;
  return { hour: hours + (minutes || 0) / 60 };
}

/** How to write a command. */
export const usageOf = ({ name, needs }: Command) => (needs ? `/${name} ${needs}` : `/${name}`);

/** What a typed line asks for. Null for a plain message: whatever starts with a slash is never one. */
export type Asked =
  | { name: 'help' }
  /** Without a seed, it only asks for the one of this island. */
  | { name: 'seed'; seed: number | null }
  /** Without a change, it only asks what time it is. */
  | { name: 'time'; change: TimeChange | null }
  /** The same. */
  | { name: 'weather'; change: ChangeOf<'weather'> | null }
  | { name: 'season'; change: ChangeOf<'season'> | null }
  /** Without a rule it asks for all of them, and without a change for that one. */
  | { name: 'rule'; rule: RuleName | null; change: RuleChange | null }
  | { name: 'whisper'; to: Someone; text: string }
  | { name: 'friend'; action: 'list' }
  | { name: 'friend'; action: Exclude<FriendWord, 'list'>; to: Someone }
  | { name: 'party'; action: Alone }
  | { name: 'party'; action: Exclude<PartyWord, Alone>; to: Someone }
  /** Without a text, all that's written from now on goes to the party. */
  | { name: 'partychat'; text: string }
  | { name: 'block' | 'unblock'; to: Someone }
  | { name: 'respawn' }
  | { name: 'fly' }
  | { name: 'vanish' }
  | { name: 'goto'; to: Someone }
  | { name: 'bring'; to: Someone }
  | { name: 'moderate'; to: Someone }
  | { name: 'report'; to: Someone }
  | { name: 'camp-moderator'; to: Someone }
  | { name: 'announce'; text: string }
  | { name: 'mute'; to: Someone }
  | { name: 'unmute'; to: Someone }
  | { error: string };

/** Whom a command can be about, and what to say if it's nobody. */
function peopleFor(command: string, others: readonly Someone[], { friends, asking, blocked, elsewhere }: Circle) {
  if (command === 'accept' || command === 'decline') return { people: asking, nobody: 'Nobody with that name asks' };
  if (command === 'remove') return { people: friends, nobody: 'You have no friend with that name' };
  if (command === 'whisper')
    return { people: [...others, ...elsewhere], nobody: 'Nobody here and no friend who is online has that name' };
  if (command === 'unblock') return { people: blocked, nobody: "You haven't blocked anyone with that name" };
  return { people: others, nobody: 'Nobody else here has that name' };
}

const AT_CAMP = 'That only works at a camp';

function readFriend(typed: string, others: readonly Someone[], circle: Circle): Asked {
  const [, word = '', name = ''] = /^(\S*)\s*@?(.*)$/s.exec(typed) ?? [];
  const action = word.toLowerCase();
  if (!action || action === 'list') return { name: 'friend', action: 'list' };
  if (!isOneOf(FRIEND_WORDS, action) || action === 'list')
    return { error: `Try /friend with one of these: ${Object.keys(FRIEND_WORDS).join(', ')}` };
  if (action === 'add' && circle.inMenu) return { error: AT_CAMP };
  if (!name) return { error: `Write it like this: /friend ${action} @name` };
  const { people, nobody } = peopleFor(action, others, circle);
  const to = nameAtStart(name, people);
  return to ? { name: 'friend', action, to } : { error: nobody };
}

/** Whom something about a party can be about. */
function peopleForParty(action: string, others: readonly Someone[], { elsewhere, invites, party }: Circle) {
  if (action === 'invite')
    return { people: [...others, ...elsewhere], nobody: 'Nobody here and no friend of yours has that name' };
  if (action === 'promote' || action === 'kick') return { people: party, nobody: 'Nobody in your party has that name' };
  if (action === 'join') {
    const rest = [...others, ...elsewhere].filter(({ name }) => !invites.some((invite) => invite.name === name));
    return {
      people: [...invites, ...rest],
      nobody: 'Nobody here and no friend of yours has that name',
    };
  }
  return { people: invites, nobody: 'Nobody with that name invites you' };
}

function readParty(typed: string, others: readonly Someone[], circle: Circle): Asked {
  const [, word = '', name = ''] = /^(\S*)\s*@?(.*)$/s.exec(typed) ?? [];
  const said = word.toLowerCase() || 'list';
  const action = PARTY_ALIASES[said] ?? said;
  if (!isOneOf(PARTY_WORDS, action))
    return { error: `Try /party with one of these: ${Object.keys(PARTY_WORDS).join(', ')}` };
  if (action === 'warp' && circle.inMenu) return { error: AT_CAMP };
  if (isAlone(action)) return { name: 'party', action };
  const { people, nobody } = peopleForParty(action, others, circle);
  // There's mostly only one to answer
  const only =
    (action === 'join' || action === 'decline') && circle.invites.length === 1 ? circle.invites[0] : undefined;
  if (!name && !only) return { error: `Write it like this: /party ${action} @name` };
  const to = name ? nameAtStart(name, people) : only;
  return to ? { name: 'party', action, to } : { error: nobody };
}

export function readCommand(line: string, others: readonly Someone[], circle = NOBODY): Asked | null {
  const [, typed, rest = ''] = /^\s*\/(\S*)\s*(.*)$/s.exec(line) ?? [];
  if (typed === undefined) return null;
  const isMeant = ({ name, short }: Command) => [name, short].includes(typed.toLowerCase() as Command['name']);
  const command = commandsFor(circle).find(isMeant);
  if (!command && commandsFor({ ...circle, inMenu: false }).some(isMeant)) return { error: AT_CAMP };
  if (!command) return { error: `${typed ? `There is no /${typed}. ` : ''}Type /help to see what there is.` };
  if (command.name === 'help' || command.name === 'respawn' || command.name === 'fly' || command.name === 'vanish')
    return { name: command.name };
  if (command.name === 'announce') {
    const text = rest.trim();
    return text ? { name: 'announce', text } : { error: `Write it like this: ${usageOf(command)}` };
  }
  if (command.name === 'time') {
    const typed = rest.trim().toLowerCase();
    if (!typed) return { name: 'time', change: null };
    const change = readTime(typed);
    return change
      ? { name: 'time', change }
      : { error: `Try /time with one of these: ${Object.keys(TIMES).join(', ')}, a time such as 18:30, or a big city` };
  }
  if (command.name === 'weather' || command.name === 'season') {
    const typed = rest.trim().toLowerCase();
    if (!typed) return { name: command.name, change: null };
    if (command.name === 'weather' && isOneOf(SKIES, typed)) return { name: 'weather', change: typed };
    if (command.name === 'season' && isOneOf(YEAR, typed)) return { name: 'season', change: typed };
    return { error: `Try /${command.name} with one of these: ${Object.keys(WORDS[command.name]).join(', ')}` };
  }
  if (command.name === 'seed') {
    const word = rest.trim().toLowerCase();
    if (!word) return { name: 'seed', seed: null };
    const seed = word === 'new' ? newSeed() : /^\d+$/.test(word) ? Number(word) : NaN;
    return isLandSeed(seed)
      ? { name: 'seed', seed }
      : { error: 'Try /seed new, or /seed with the number of another island' };
  }
  if (command.name === 'gamerules') return readRule(rest.trim());
  if (command.name === 'friend') return readFriend(rest.trim(), others, circle);
  if (command.name === 'party') return readParty(rest.trim(), others, circle);
  if (command.name === 'partychat') return { name: 'partychat', text: rest.trim() };
  const words = rest.replace(/^@/, '');
  if (!words) return { error: `Write it like this: ${usageOf(command)}` };
  const { people, nobody } = peopleFor(command.name, others, circle);
  const to = nameAtStart(words, people);
  if (!to) return { error: nobody };
  if (command.name !== 'whisper') return { name: command.name, to };
  return { name: 'whisper', to, text: words.slice(to.name.length).trim() };
}

/** Whether a line is a whole question, such as what time it is, and more would only change that. */
export function isQuestion(line: string) {
  const [, asked, rest = ''] =
    /^\/(time|weather|season|seed|gamerules?|friends?|p(?:arty)?)\s*(\w*)\s*$/i.exec(line) ?? [];
  if (!asked) return false;
  return (
    !rest ||
    (asked.toLowerCase().startsWith('gamerule') && RULE_NAMES.some((rule) => rule.toLowerCase() === rest.toLowerCase()))
  );
}

/** One way to finish what is being typed. */
export type Suggestion =
  | { kind: 'command'; command: Command }
  | { kind: 'time'; word: TimeWord }
  /** A place whose real time the camp's can follow. */
  | { kind: 'zone'; place: string; zone: string }
  | { kind: 'weather'; word: ChangeOf<'weather'> }
  | { kind: 'season'; word: ChangeOf<'season'> }
  | { kind: 'friend'; word: FriendWord }
  | { kind: 'party'; word: PartyWord }
  /** Whom a command is about, which is written before their name. */
  | { kind: 'person'; command: string; someone: Someone; whole: boolean }
  | { kind: 'rule'; rule: RuleName }
  /** What to set a rule to. */
  | { kind: 'value'; rule: RuleName; value: string }
  /** Someone to whisper to. */
  | { kind: 'whisper'; someone: Someone }
  /** Or the whole party. */
  | { kind: 'to-party' }
  /** Someone's name in a message, in place of what was typed since `from`. */
  | { kind: 'mention'; someone: Someone; from: number; whole: boolean };

/** Whoever can be written to from the menu, where nobody else is there: the party, and friends by their names. */
export function suggestReaders(typed: string, { party, elsewhere }: Circle): Suggestion[] {
  const start = typed.trim().replace(/^@/, '').toLowerCase();
  return [
    ...(party.length && 'party'.startsWith(start) ? [{ kind: 'to-party' } as const] : []),
    ...elsewhere
      .filter(({ name }) => name.toLowerCase().startsWith(start))
      .map((someone) => ({ kind: 'whisper', someone }) as const),
  ];
}

/** What the text in front of the cursor could become. */
export function suggest(typed: string, others: readonly Someone[], circle = NOBODY): Suggestion[] {
  const start = /^\/([\p{L}-]*)$/u.exec(typed)?.[1]?.toLowerCase();
  if (start !== undefined) {
    return commandsFor(circle)
      .filter(({ name, short }) => name.startsWith(start) || short === start)
      .map((command) => ({
        kind: 'command',
        command,
      }));
  }
  const place = /^\/time\s+(\p{L}[\p{L} '-]*)$/iu.exec(typed.toLowerCase())?.[1];
  const places = PLACES.filter((one) => place && one.place.toLowerCase().startsWith(place));
  const zones = places.map((one): Suggestion => ({ kind: 'zone', ...one }));
  const [, asked, begun = ''] = /^\/(time|weather|season)\s+(\p{L}*)$/iu.exec(typed.toLowerCase()) ?? [];
  if (asked) {
    const words = asked === 'time' ? TIMES : WORDS[asked as Changed];
    const found = Object.keys(words)
      .filter((word) => word.startsWith(begun))
      .map((word) => ({ kind: asked, word }) as Suggestion);
    return [...found, ...zones];
  }
  if (zones.length) return zones;
  const [, ruled, set] = /^\/gamerules?\s+(\p{L}*)(?:\s+(\w*))?$/iu.exec(typed.toLowerCase()) ?? [];
  if (ruled !== undefined) {
    const rules = RULE_NAMES.filter((rule) => rule.toLowerCase().startsWith(ruled));
    if (set === undefined) return rules.map((rule) => ({ kind: 'rule', rule }));
    const rule = rules.find((one) => one.toLowerCase() === ruled);
    const values = rule ? Object.keys(RULES[rule].values).filter((value) => value.startsWith(set)) : [];
    return rule ? values.map((value) => ({ kind: 'value', rule, value })) : [];
  }
  const named = (part: string, people = others) => {
    const lower = part.toLowerCase();
    const found = people.filter(({ name }) => name.toLowerCase().startsWith(lower));
    // Whoever is called exactly that comes before those whose names go on
    const isWhole = ({ name }: Someone) => name.toLowerCase() === lower;
    return [...found.filter(isWhole), ...found.filter((one) => !isWhole(one))];
  };
  const word = /^\/friends?\s+(\p{L}*)$/iu.exec(typed)?.[1]?.toLowerCase();
  if (word !== undefined) {
    const words = Object.keys(FRIEND_WORDS) as FriendWord[];
    const isThere = (one: FriendWord) => one !== 'add' || !circle.inMenu;
    return words.filter((one) => isThere(one) && one.startsWith(word)).map((one) => ({ kind: 'friend', word: one }));
  }
  const partyWord = /^\/p(?:arty)?\s+(\p{L}*)$/iu.exec(typed)?.[1]?.toLowerCase();
  if (partyWord !== undefined) {
    return partyWordsFor(circle)
      .filter((one) => one.startsWith(partyWord))
      .map((one) => ({ kind: 'party', word: one }));
  }
  const [, partyCommand, partyAction = '', partyName = ''] =
    /^(\/p(?:arty)?\s+(invite|join|accept|decline|promote|kick)\s+)@?(.*)$/isu.exec(typed) ?? [];
  if (partyCommand)
    return named(partyName, peopleForParty(partyAction.toLowerCase(), others, circle).people).map((someone) => ({
      kind: 'person',
      command: partyCommand,
      someone,
      whole: someone.name.toLowerCase() === partyName.toLowerCase(),
    }));
  const [, command, action, block, name = ''] =
    /^(\/friends?\s+(add|accept|decline|remove)\s+|\/(block|unblock|mute|unmute|report|camp-moderator|goto|tp|bring|moderate)\s+)@?(.*)$/isu.exec(
      typed,
    ) ?? [];
  if (command) {
    const { people } = peopleFor((action ?? block ?? '').toLowerCase(), others, circle);
    return named(name, people).map((someone) => ({
      kind: 'person',
      command,
      someone,
      whole: someone.name.toLowerCase() === name.toLowerCase(),
    }));
  }
  const whisper = /^\/w(?:hisper)?\s+@?(.*)$/isu.exec(typed)?.[1];
  const to = whisper === undefined ? [] : named(whisper, peopleFor('whisper', others, circle).people);
  if (to.length) return to.map((someone) => ({ kind: 'whisper', someone }));

  const from = typed.search(/(?<!\S)@[^@]*$/);
  if (from < 0) return [];
  const part = typed.slice(from + 1);
  return named(part).map((someone) => ({
    kind: 'mention',
    someone,
    from,
    whole: someone.name.toLowerCase() === part.toLowerCase(),
  }));
}
