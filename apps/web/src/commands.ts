import { nameAtStart } from './mentions';

export interface Someone {
  id: string;
  name: string;
}

/** What can be typed into the chat after a slash. */
export const COMMANDS = [
  { name: 'whisper', short: 'w', needs: '@name message', about: 'Only they can read it' },
  { name: 'help', short: null, needs: null, about: 'Shows this list' },
] as const;
export type Command = (typeof COMMANDS)[number];

/** How to write a command. */
export const usageOf = ({ name, needs }: Command) => (needs ? `/${name} ${needs}` : `/${name}`);

/** What a typed line asks for. Null for a plain message: whatever starts with a slash is never one. */
export type Asked = { name: 'help' } | { name: 'whisper'; to: Someone; text: string } | { error: string };

export function readCommand(line: string, others: readonly Someone[]): Asked | null {
  const [, typed, rest = ''] = /^\s*\/(\S*)\s*(.*)$/s.exec(line) ?? [];
  if (typed === undefined) return null;
  const command = COMMANDS.find(({ name, short }) => [name, short].includes(typed.toLowerCase() as Command['name']));
  if (!command) return { error: `${typed ? `There is no /${typed}. ` : ''}Type /help to see what there is.` };
  if (command.name === 'help') return { name: 'help' };
  const words = rest.replace(/^@/, '');
  if (!words) return { error: `Write it like this: ${usageOf(command)}` };
  const to = nameAtStart(words, others);
  if (!to) return { error: 'Nobody else here has that name' };
  return { name: 'whisper', to, text: words.slice(to.name.length).trim() };
}

/** One way to finish what is being typed. */
export type Suggestion =
  | { kind: 'command'; command: Command }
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
