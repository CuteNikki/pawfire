import { KEPT_LOOKS, parseSave, parseSavedLook, randomLook, type Save } from '@campfire/shared';

/** What whoever plays without an account made theirs. */
const GUEST = 'campfire:look';
/** The account's save as this browser last had it. */
const ACCOUNT = 'campfire:account';

export interface AccountCopy {
  id: string;
  /** The server's save this goes on from, and what it was then: nothing, right after signing in for the first time. */
  revision: number;
  base: Save | null;
  /** What it is now. Whatever is different hasn't reached the server yet. */
  mine: Save;
}

function read(key: string): Record<string, unknown> {
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(key) ?? '{}');
    return typeof saved === 'object' && saved !== null ? (saved as Record<string, unknown>) : {};
  } catch {
    // Storage can be blocked, or hold something else
    return {};
  }
}
function write(key: string, value: unknown) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // Then it's only for this visit
  }
}

/** Someone new gets a character that stays the same while the page is open. */
const stranger = randomLook();

export function readGuest(): Save {
  const saved = read(GUEST);
  const look = parseSavedLook(saved['look']);
  // Whoever made a character before they could save any doesn't lose it to the first other one they try
  const kept = Array.isArray(saved['kept']) ? saved['kept'].map(parseSavedLook) : [look];
  return {
    name: typeof saved['name'] === 'string' ? saved['name'] : '',
    look: look ?? stranger,
    kept: kept.filter((one) => one !== null).slice(0, KEPT_LOOKS),
  };
}
export const writeGuest = (save: Save) => write(GUEST, save);

export function readAccount(): AccountCopy | null {
  const { id, revision, base, mine } = read(ACCOUNT);
  const [before, now] = [parseSave(base), parseSave(mine)];
  if (typeof id !== 'string' || typeof revision !== 'number' || !now) return null;
  return { id, revision, base: before, mine: now };
}
export function writeAccount(copy: AccountCopy | null) {
  if (copy) {
    write(ACCOUNT, copy);
    return;
  }
  try {
    localStorage.removeItem(ACCOUNT);
  } catch {
    // Then there was none either
  }
}
