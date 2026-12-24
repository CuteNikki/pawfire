interface Someone {
  id: string;
  name: string;
}

/**
 * Reads "/w Mochi hello". Null for anything else, and `to` is null if nobody has that name. Names can have spaces,
 * so the longest one that fits is meant.
 */
export function readWhisper(typed: string, others: Someone[]): { to: Someone | null; text: string } | null {
  const rest = /^\s*\/w(?:\s+(.*))?$/is.exec(typed);
  if (!rest) return null;
  const words = (rest[1] ?? '').trimStart();
  const lower = words.toLowerCase();
  const to = others
    .filter(({ name }) => `${lower} `.startsWith(`${name.toLowerCase()} `))
    .reduce<Someone | null>((best, one) => (best && best.name.length >= one.name.length ? best : one), null);
  return { to, text: to ? words.slice(to.name.length).trim() : words };
}
