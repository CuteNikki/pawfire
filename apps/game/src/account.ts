import {
  cleanText,
  joinCollections,
  joinKept,
  LOOKS_VERSION,
  MAX_NAME_LENGTH,
  mergeSaves,
  parseSave,
  sameCollection,
  sameSave,
  type AccountAnswer,
  type Save,
} from '@campfire/shared';

import { isSave, readAccount, readGuest, renewCounter, writeAccount, writeGuest, type AccountCopy } from './storage';
import { useStore } from './store';

/** How long nothing has to change before it's sent, in ms, as finding a look takes a few clicks. */
const SETTLED = 1000;
/** When to try again after the server couldn't be reached, in ms. */
const RETRY = 15_000;
const ADDRESS = '/api/account';
/** Everything that's stored about whoever is signed in, as a file. */
export const DATA = '/api/account/data';

/** Goes to Discord, which leads back here. */
export const signIn = () => location.assign('/api/auth/discord');

/** The account's save in this browser, while someone is signed in. */
let copy: AccountCopy | null = readAccount();
let timer: ReturnType<typeof setTimeout> | undefined;
let sending: Promise<void> | null = null;

const current = (): Save => {
  const { name, look, kept, catches } = useStore.getState();
  return { name: cleanText(name, MAX_NAME_LENGTH), look, kept, catches };
};
/** Shows a save, leaving alone what's the same. */
function show(save: Save) {
  if (!sameSave(save, current())) useStore.setState(save);
}
const ask = (method: string, address = ADDRESS, body?: unknown, options?: RequestInit) =>
  fetch(address, { method, ...(body !== undefined && { body: JSON.stringify(body) }), ...options });

/** Whether there's something the server doesn't have yet. */
const isNews = ({ base, mine }: AccountCopy) => !base || !sameSave(base, mine);
const bring = ({ base, mine }: AccountCopy, theirs: Save, newer: 'mine' | 'theirs') =>
  base
    ? mergeSaves(base, mine, theirs, newer)
    : {
        ...theirs,
        kept: joinKept(theirs.kept, mine.kept).kept,
        catches: joinCollections(theirs.catches, mine.catches),
      };

function change(next: AccountCopy) {
  copy = next;
  writeAccount(copy);
  if (isNews(copy)) schedule(SETTLED);
}
function stopTimer() {
  clearTimeout(timer);
  timer = undefined;
}
function schedule(delay: number) {
  stopTimer();
  timer = setTimeout(() => {
    timer = undefined;
    void send();
  }, delay);
}

/** Brings the server what's new. */
function send() {
  sending ??= sendNow().finally(() => {
    sending = null;
    // Something else may have changed meanwhile
    if (copy && isNews(copy) && !timer) schedule(SETTLED);
  });
  return sending;
}
async function sendNow() {
  if (!copy || !isNews(copy)) return;
  const { id, revision, mine } = copy;
  try {
    const response = await ask('PUT', ADDRESS, { revision, save: mine, looks: LOOKS_VERSION });
    // Signed out, or as someone else, while it was on its way
    if (copy?.id !== id) return;
    if (response.status === 401) {
      becomeGuest();
      return;
    }
    const answer = (await response.json()) as { revision?: number; save?: unknown };
    const theirs = parseSave(answer.save);
    if (response.ok && answer.revision) change({ ...copy, revision: answer.revision, base: mine });
    else if (response.status === 409 && answer.revision && theirs) {
      // Another device was faster. What was just changed here is newer
      const merged = bring(copy, theirs, 'mine');
      change({ id, revision: answer.revision, base: theirs, mine: merged });
      show(merged);
    } else schedule(RETRY);
  } catch {
    if (copy) schedule(RETRY);
  }
}

/** Puts what the account had into this browser, so nothing is lost with it. */
function becomeGuest() {
  stopTimer();
  if (copy) {
    const { mine } = copy;
    const guest = readGuest();
    writeGuest({
      ...mine,
      kept: joinKept(mine.kept, guest.kept).kept,
      catches: joinCollections(mine.catches, guest.catches),
    });
  }
  leaveAccount();
}
/** Goes back to what's in this browser. */
function leaveAccount() {
  stopTimer();
  copy = null;
  writeAccount(null);
  renewCounter();
  useStore.setState({ account: 'guest', person: null, accountRole: null, privacy: null });
  show(readGuest());
}

function signedIn({ id, person, role, revision, save, privacy }: Extract<AccountAnswer, { status: 'signed-in' }>) {
  // Someone else's, whose session ended
  if (copy && copy.id !== id) leaveAccount();
  const theirs = parseSave(save);
  if (copy) {
    // It goes on here. What reached the server is newer than what stayed behind in this browser
    change(theirs ? { id, revision, base: theirs, mine: bring(copy, theirs, 'theirs') } : { ...copy, revision });
  } else {
    // For the first time in this browser: what was caught here moves into the account, and so do the characters saved
    // here, as far as there's room
    const guest = readGuest();
    const { kept, left } = joinKept(theirs?.kept ?? [], guest.kept);
    change({
      id,
      revision,
      base: theirs,
      mine: { ...(theirs ?? guest), kept, catches: joinCollections(theirs?.catches ?? {}, guest.catches) },
    });
    writeGuest({ ...guest, kept: left, catches: {} });
    renewCounter();
  }
  useStore.setState({ account: 'signed-in', person, accountRole: role, privacy });
  if (copy) show(copy.mine);
}

/** Finds out who plays, and keeps what they make theirs from now on. */
export function startAccount() {
  const { searchParams, pathname, hash } = new URL(location.href);
  if (searchParams.get('sign-in') === 'failed') {
    useStore.setState({ signInFailed: true });
    history.replaceState(null, '', pathname + hash);
  }

  useStore.subscribe((state, before) => {
    const { name, look, kept, catches } = state;
    if (name === before.name && look === before.look && kept === before.kept && catches === before.catches) return;
    if (!copy) writeGuest({ name, look, kept, catches });
    else if (!sameSave(copy.mine, current())) change({ ...copy, mine: current() });
  });

  // What was caught in another window, or the next change here would write over it
  window.addEventListener('storage', ({ key }) => {
    if (!isSave(key)) return;
    const other = readAccount();
    const there = copy ? other?.id === copy.id && other.mine.catches : !other && readGuest().catches;
    if (!there) return;
    const { catches } = useStore.getState();
    const all = joinCollections(catches, there);
    if (!sameCollection(all, catches)) useStore.setState({ catches: all });
  });

  // Whoever closes the page right after a change. The answer won't be heard, so it's compared the next time
  window.addEventListener('pagehide', () => {
    if (!copy || !isNews(copy)) return;
    void ask(
      'PUT',
      ADDRESS,
      { revision: copy.revision, save: copy.mine, looks: LOOKS_VERSION },
      { keepalive: true },
    ).catch(() => {});
  });
  window.addEventListener('online', () => void check());
  void check();
}

async function check() {
  try {
    const response = await ask('GET');
    if (!response.ok) throw new Error(`The server answered ${response.status}`);
    const answer = (await response.json()) as AccountAnswer;
    if (answer.status === 'signed-in') signedIn(answer);
    else if (answer.status === 'guest' && copy) becomeGuest();
    else if (answer.status === 'guest') useStore.setState({ account: 'guest' });
  } catch {
    // It goes on with what's in this browser
    if (!copy) return;
    useStore.setState({ account: 'signed-in' });
    schedule(RETRY);
  }
}

/** Leaves the account's characters to the account, and goes back to the ones in this browser. False when it didn't work. */
export async function signOut() {
  // Twice, as something may have changed while it was on its way
  await send();
  await send();
  const response = await ask('POST', '/api/sign-out').catch(() => null);
  if (!response?.ok) return false;
  // What the account didn't get stays here rather than nowhere
  if (copy && isNews(copy)) {
    becomeGuest();
    return true;
  }
  leaveAccount();
  return true;
}

/** Deletes the account everywhere. The characters stay in this browser. False when it didn't work. */
export async function deleteAccount() {
  const response = await ask('DELETE').catch(() => null);
  if (!response?.ok) return false;
  becomeGuest();
  return true;
}
