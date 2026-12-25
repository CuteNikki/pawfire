import {
  BROWSER_BYTES,
  COUNTER_LENGTH,
  isLandSeed,
  KEPT_LOOKS,
  parseCollection,
  parseSave,
  parseSavedLook,
  randomLook,
  type LandSeed,
  type Save,
} from '@campfire/shared';

/** What whoever plays without an account made theirs. */
const GUEST = 'campfire:look';
/** The account's save as this browser last had it. */
const ACCOUNT = 'campfire:account';
/** What this browser counts catches under. */
const COUNTER = 'campfire:counter';
/** What the server knows this browser by. */
const BROWSER = 'campfire:browser';
/** The island that was last seen, for it to be there right away the next time. */
const ISLAND = 'campfire:island';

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
    catches: parseCollection(saved['catches']),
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

const newCounter = () =>
  Array.from(crypto.getRandomValues(new Uint8Array(COUNTER_LENGTH)), (byte) => (byte % 36).toString(36)).join('');
let counter = newCounter();
/** Starts counting anew, as what was counted so far now belongs to someone else. */
export function renewCounter() {
  counter = newCounter();
  write(COUNTER, { counter });
}
/** The same for all windows of this browser. */
export function readCounter() {
  const saved = read(COUNTER)['counter'];
  if (typeof saved === 'string' && saved.length === COUNTER_LENGTH) counter = saved;
  else write(COUNTER, { counter });
  return counter;
}
const newBrowser = Array.from(crypto.getRandomValues(new Uint8Array(BROWSER_BYTES)), (byte) =>
  byte.toString(16).padStart(2, '0'),
).join('');
/** A random id that stays the same for this browser. It's only good for keeping blocked guests out. */
export function readBrowser() {
  const { id } = read(BROWSER);
  if (typeof id === 'string') return id;
  write(BROWSER, { id: newBrowser });
  return newBrowser;
}

export function readIsland(): LandSeed | null {
  const { kind, seed } = read(ISLAND);
  return (kind === 'camp' || kind === 'hub') && isLandSeed(seed) ? { kind, seed } : null;
}
export const writeIsland = (island: LandSeed) => write(ISLAND, island);

/** Whether something else was saved by another window, going by the name of what it changed. */
export const isSave = (key: string | null) => key === GUEST || key === ACCOUNT;
