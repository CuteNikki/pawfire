import type { ChatLine } from './store';

/** What someone wrote in one go, which only needs their name and their picture once. */
export interface ChatGroup {
  key: number;
  lines: ChatLine[];
}

const isSameSender = (a: ChatLine, b: ChatLine) =>
  a.from !== null &&
  b.from !== null &&
  a.from.player === b.from.player &&
  a.from.name === b.from.name &&
  a.title === b.title &&
  a.tone === b.tone;

/** Puts lines together that follow one another from the same person to the same people. What the game says stays apart. */
export function groupLines(lines: readonly ChatLine[]) {
  const groups: ChatGroup[] = [];
  for (const line of lines) {
    const last = groups.at(-1);
    const before = last?.lines.at(-1);
    if (last && before && isSameSender(before, line)) last.lines.push(line);
    else groups.push({ key: line.key, lines: [line] });
  }
  return groups;
}
