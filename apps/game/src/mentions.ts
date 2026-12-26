/** A piece of a message: plain text, or someone's name, with an @ in front where someone wrote it. */
export interface Part {
  text: string;
  mention: boolean;
}

/** The longest of the names that `text` begins with, as names can have spaces and begin with one another. */
export function nameAtStart<T extends { name: string }>(text: string, people: readonly T[]): T | null {
  const lower = text.toLowerCase();
  let best: T | null = null;
  for (const one of people) {
    const { length } = one.name;
    if (!lower.startsWith(one.name.toLowerCase()) || length <= (best?.name.length ?? 0)) continue;
    // "@Mo" isn't meant in "@Mochi"
    if (!/^[\p{L}\p{N}]/u.test(text.slice(length))) best = one;
  }
  return best;
}

/** Finds the names in a message, and writes them the way their owners do. */
export function splitMentions(text: string, people: readonly { name: string }[]): Part[] {
  const parts: Part[] = [];
  let done = 0;
  for (const { index } of text.matchAll(/(?<!\S)@/g)) {
    const someone = index < done ? null : nameAtStart(text.slice(index + 1), people);
    if (!someone) continue;
    if (index > done) parts.push({ text: text.slice(done, index), mention: false });
    parts.push({ text: `@${someone.name}`, mention: true });
    done = index + 1 + someone.name.length;
  }
  if (done < text.length) parts.push({ text: text.slice(done), mention: false });
  return parts;
}

/** What the game says about someone, with their name wherever the text has `{name}`. */
export const withName = (text: string, name: string): Part[] =>
  text
    .split(/(\{name\})/)
    .filter((piece) => piece !== '')
    .map((piece) => (piece === '{name}' ? { text: name, mention: true } : { text: piece, mention: false }));
