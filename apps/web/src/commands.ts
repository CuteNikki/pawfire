import { type Pace, type Season, type TimeChange, type Weather } from '@campfire/shared';

import { nameAtStart } from './mentions';

export interface Someone {
  id: string;
  name: string;
}

/** What can be typed into the chat after a slash. */
export const COMMANDS = [
  { name: 'whisper', short: 'w', needs: '@name message', about: 'Only they can read it' },
  { name: 'time', short: null, needs: 'night, 18:30, stop, go', about: 'What time it is, or changes it' },
  { name: 'weather', short: null, needs: 'rain, snow, stop, go', about: 'What the weather is, or changes it' },
  { name: 'season', short: null, needs: 'fall, winter, stop, go', about: 'Which season it is, or changes it' },
  { name: 'help', short: null, needs: null, about: 'Shows this list' },
] as const;
export type Command = (typeof COMMANDS)[number];

/** What can be said instead of an hour, and what it does. */
export const TIMES = {
  sunrise: { change: { hour: 6 }, about: '6:00' },
  day: { change: { hour: 12 }, about: '12:00' },
  sunset: { change: { hour: 19.5 }, about: '19:30' },
  night: { change: { hour: 23 }, about: '23:00' },
  aurora: { change: { hour: 23, aurora: true }, about: 'A night with northern lights' },
  stop: { change: { moves: false }, about: 'It stays what it is' },
  go: { change: { moves: true }, about: 'It goes on' },
} as const satisfies Record<string, { change: TimeChange; about: string }>;
export type TimeWord = keyof typeof TIMES;
const isTimeWord = (word: string): word is TimeWord => Object.hasOwn(TIMES, word);

/** What the weather can be, and whether it changes by itself. */
export const SKIES = {
  clear: 'Sun, or stars',
  cloudy: 'Mostly clouds',
  rain: 'Better get into a tent',
  storm: 'Rain and lightning',
  fog: "Can't see far",
  snow: 'It settles on everything',
  stop: 'It stays what it is',
  go: 'It comes and goes by itself',
} as const satisfies Record<Weather | Pace, string>;

/** The same for the season. */
export const YEAR = {
  spring: 'Trees in blossom',
  summer: 'Green all over',
  fall: 'Orange trees, and fallen leaves',
  winter: 'Snow everywhere',
  christmas: 'Winter with lights and a tree',
  stop: 'It stays what it is',
  go: 'It follows the calendar',
} as const satisfies Record<Season | Pace, string>;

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
      : YEAR[picked.word];

/** A word for a time, or one as on a clock, such as 18 or 18:30. */
function readTime(typed: string): TimeChange | null {
  if (isTimeWord(typed)) return TIMES[typed].change;
  const [, hours, minutes = 0] = (/^(\d{1,2})(?::(\d{2}))?$/.exec(typed) ?? []).map(Number);
  if (hours === undefined || hours > 23 || !(minutes < 60 || Number.isNaN(minutes))) return null;
  return { hour: hours + (minutes || 0) / 60 };
}

/** How to write a command. */
export const usageOf = ({ name, needs }: Command) => (needs ? `/${name} ${needs}` : `/${name}`);

/** What a typed line asks for. Null for a plain message: whatever starts with a slash is never one. */
export type Asked =
  | { name: 'help' }
  /** Without a change, it only asks what time it is. */
  | { name: 'time'; change: TimeChange | null }
  /** The same. */
  | { name: 'weather'; change: ChangeOf<'weather'> | null }
  | { name: 'season'; change: ChangeOf<'season'> | null }
  | { name: 'whisper'; to: Someone; text: string }
  | { error: string };

export function readCommand(line: string, others: readonly Someone[]): Asked | null {
  const [, typed, rest = ''] = /^\s*\/(\S*)\s*(.*)$/s.exec(line) ?? [];
  if (typed === undefined) return null;
  const command = COMMANDS.find(({ name, short }) => [name, short].includes(typed.toLowerCase() as Command['name']));
  if (!command) return { error: `${typed ? `There is no /${typed}. ` : ''}Type /help to see what there is.` };
  if (command.name === 'help') return { name: 'help' };
  if (command.name === 'time') {
    const typed = rest.trim().toLowerCase();
    if (!typed) return { name: 'time', change: null };
    const change = readTime(typed);
    return change
      ? { name: 'time', change }
      : { error: `Try /time with one of these: ${Object.keys(TIMES).join(', ')}, or a time such as 18:30` };
  }
  if (command.name === 'weather' || command.name === 'season') {
    const typed = rest.trim().toLowerCase();
    if (!typed) return { name: command.name, change: null };
    if (command.name === 'weather' && isOneOf(SKIES, typed)) return { name: 'weather', change: typed };
    if (command.name === 'season' && isOneOf(YEAR, typed)) return { name: 'season', change: typed };
    return { error: `Try /${command.name} with one of these: ${Object.keys(WORDS[command.name]).join(', ')}` };
  }
  const words = rest.replace(/^@/, '');
  if (!words) return { error: `Write it like this: ${usageOf(command)}` };
  const to = nameAtStart(words, others);
  if (!to) return { error: 'Nobody else here has that name' };
  return { name: 'whisper', to, text: words.slice(to.name.length).trim() };
}

/** One way to finish what is being typed. */
export type Suggestion =
  | { kind: 'command'; command: Command }
  | { kind: 'time'; word: TimeWord }
  | { kind: 'weather'; word: ChangeOf<'weather'> }
  | { kind: 'season'; word: ChangeOf<'season'> }
  /** Someone to whisper to. */
  | { kind: 'whisper'; someone: Someone }
  /** Someone's name in a message, in place of what was typed since `from`. */
  | { kind: 'mention'; someone: Someone; from: number; whole: boolean };

/** What the text in front of the cursor could become. */
export function suggest(typed: string, others: readonly Someone[]): Suggestion[] {
  const start = /^\/(\p{L}*)$/u.exec(typed)?.[1]?.toLowerCase();
  if (start !== undefined) {
    return COMMANDS.filter(({ name, short }) => name.startsWith(start) || short === start).map((command) => ({
      kind: 'command',
      command,
    }));
  }
  const [, asked, begun = ''] = /^\/(time|weather|season)\s+(\p{L}*)$/iu.exec(typed.toLowerCase()) ?? [];
  if (asked) {
    const words = asked === 'time' ? TIMES : WORDS[asked as Changed];
    return Object.keys(words)
      .filter((word) => word.startsWith(begun))
      .map((word) => ({ kind: asked, word }) as Suggestion);
  }
  const named = (part: string) => {
    const lower = part.toLowerCase();
    const found = others.filter(({ name }) => name.toLowerCase().startsWith(lower));
    // Whoever is called exactly that comes before those whose names go on
    const isWhole = ({ name }: Someone) => name.toLowerCase() === lower;
    return [...found.filter(isWhole), ...found.filter((one) => !isWhole(one))];
  };
  const whisper = /^\/w(?:hisper)?\s+@?(.*)$/isu.exec(typed)?.[1];
  const to = whisper === undefined ? [] : named(whisper);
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
