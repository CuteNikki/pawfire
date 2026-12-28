import {
  readLooks,
  type Acquaintance,
  type AskResult,
  type BlockResult,
  type FriendNews,
  type FriendsAnswer,
} from '@campfire/shared';

import { addAbout, addLine, isInMenu, useStore, whoIs, type Whispered } from './store';

const ADDRESS = '/api/friends';
export const FAILED = "That didn't work. Try again in a moment.";

/** What someone is to the player. */
export type Relation = 'friend' | 'asking' | 'asked' | 'blocked';
const KINDS: Record<Relation, Exclude<keyof FriendsAnswer, 'unheard' | 'muted'>> = {
  friend: 'friends',
  asking: 'asking',
  asked: 'asked',
  blocked: 'blocked',
};

/** What asking someone to be friends is called, and whether that's still to be done. */
export const ASKS: Record<Relation, { label: string; disabled: boolean }> = {
  friend: { label: 'Friends', disabled: true },
  asking: { label: 'Be friends', disabled: false },
  asked: { label: 'Asked', disabled: true },
  // Not before they are unblocked
  blocked: { label: 'Add friend', disabled: true },
};

/** What someone at the camp is to the player, if anything. */
export function relationTo(player: string, friends = useStore.getState().friends): Relation | null {
  if (friends?.unheard[player]) return 'blocked';
  const kinds = Object.keys(KINDS) as Relation[];
  return kinds.find((kind) => friends?.[KINDS[kind]].some((one) => one.player === player)) ?? null;
}

/** Everyone at the camp who is a friend, or in the player's party. */
export function closeOnes({ friends, party } = useStore.getState()): ReadonlySet<string> {
  const known = [...(friends?.friends ?? []), ...(party?.members ?? [])];
  return new Set(known.flatMap(({ player }) => player ?? []));
}

/** Someone at the camp to whisper to, who gets it anywhere if they are a friend. */
export function whispered(id: string, name: string, friends = useStore.getState().friends): Whispered {
  const friend = friends?.friends.find(({ player }) => player === id)?.id;
  return { id, name, ...(friend && { friend }) };
}

export async function send(method: string, address: string, body?: unknown, headers: Record<string, string> = {}) {
  try {
    const response = await fetch(address, {
      method,
      headers,
      ...(body !== undefined && { body: JSON.stringify(body) }),
    });
    return response.ok ? (JSON.parse(await response.text(), readLooks) as Record<string, unknown>) : null;
  } catch {
    return null;
  }
}

/** Why someone can't be blocked. */
const IS_STAFF = '{name} looks after the game, so nobody can block them. If they misuse that, report them';

/** The number of the last question, as an older answer may come later. */
let asked = 0;

/** Finds out who the player's friends are, and where. */
export async function readFriends() {
  if (useStore.getState().account !== 'signed-in') return;
  const number = ++asked;
  const answer = await send('GET', ADDRESS);
  if (!answer || number !== asked) return;
  const friends = answer as unknown as FriendsAnswer;
  useStore.setState({ friends, muted: Object.fromEntries(friends.muted.map((id) => [id, true])) });
}

/** Knows the player's friends from now on, whenever they are signed in. */
export function startFriends() {
  const check = () => {
    if (useStore.getState().account === 'signed-in') void readFriends();
    else {
      asked++;
      useStore.setState({ friends: null });
    }
  };
  useStore.subscribe(({ account }, before) => account !== before.account && check());
  check();
}

/** Does something about a friend, and shows what came of it. False when it didn't work. */
async function change(method: string, address: string) {
  const answer = await send(method, address);
  await readFriends();
  return answer !== null;
}
export const acceptFriend = ({ id }: Pick<Acquaintance, 'id'>) => change('PUT', `${ADDRESS}/${id}`);
/** Ends it, says no, or takes asking back. */
export const dropFriend = ({ id }: Pick<Acquaintance, 'id'>) => change('DELETE', `${ADDRESS}/${id}`);
/** To the camp the player is at. */
export const inviteFriend = ({ id }: Pick<Acquaintance, 'id'>) => change('POST', `${ADDRESS}/${id}/invite`);
export async function blockFriend({ id, name, look }: Pick<Acquaintance, 'id' | 'name' | 'look'>) {
  const answer = await send('POST', `${ADDRESS}/${id}/block`);
  await readFriends();
  if (answer?.['result'] === 'staff') addAbout(whoIs(null, name, look), IS_STAFF, 'error');
  return answer !== null && answer['result'] !== 'staff';
}
export const unblock = ({ id }: Pick<Acquaintance, 'id'>) => change('DELETE', `/api/blocks/${id}`);

/** Whether the player has an account. Tells them if they need one. */
export function hasAccount() {
  const { account } = useStore.getState();
  if (account === 'signed-in') return true;
  addLine(null, account ? 'Sign in first, under Menu > Account' : 'There are no accounts on this server', 'error');
  return false;
}

/** Asks someone at the camp to be friends, or says yes if they had asked, and tells in the chat how it went. */
export async function askFriend(player: string, name: string) {
  if (!hasAccount()) return;
  const relation = relationTo(player);
  const who = whoIs(player, name);
  const answer = await send('POST', ADDRESS, { player });
  void readFriends();
  if (!answer) {
    addLine(null, FAILED, 'error');
    return;
  }
  const result = answer['result'] as AskResult;
  if (result === 'asked') addAbout(who, 'You asked {name} to be friends');
  else if (result === 'friends') addAbout(who, 'You and {name} are friends now');
  else {
    const problems = {
      already: relation === 'friend' ? '{name} is your friend already' : "{name} hasn't answered yet",
      blocked: 'You blocked {name}. Unblock them first',
      guest: '{name} plays without an account, and needs one to be friends',
      gone: "{name} isn't here anymore",
      closed: "{name} doesn't take friend requests",
      full: 'There is no room for more friends',
    };
    addAbout(who, problems[result], 'error');
  }
}

/** Blocks someone at the camp, and tells in the chat how it went. */
export async function blockPlayer(player: string, name: string) {
  if (!hasAccount()) return;
  const who = whoIs(player, name);
  const answer = await send('POST', '/api/blocks', { player });
  void readFriends();
  const result = answer?.['result'] as BlockResult | undefined;
  // Whatever they were writing to them
  if ((result === 'blocked' || result === 'guest') && useStore.getState().whisperTo?.id === player)
    useStore.setState({ whisperTo: null });
  if (result === 'blocked') addAbout(who, 'You blocked {name}');
  else if (result === 'guest') addAbout(who, 'You blocked {name} for a day, as they play without an account');
  else if (result === 'staff') addAbout(who, IS_STAFF, 'error');
  else addAbout(who, result ? "{name} isn't here anymore" : FAILED, 'error');
}

/** Lets someone at the camp again, and tells in the chat how it went. */
export async function unblockPlayer(player: string, name: string) {
  const who = whoIs(player, name);
  const id = useStore.getState().friends?.unheard[player];
  const worked = id !== undefined && (await unblock({ id }));
  addAbout(who, worked ? 'You unblocked {name}' : FAILED, worked ? undefined : 'error');
}

/** The server told about a friend. */
export function hear(news: FriendNews | null) {
  void readFriends();
  if (!news) return;
  const { kind, name, look, camp } = news;
  const lines = {
    asked: `{name} wants to be friends. Answer ${isInMenu() ? 'under Friends' : 'in the list of players'}`,
    accepted: 'You and {name} are friends now',
    online: '{name} is online',
    invited: `{name} invites you to ${camp}. Join under ${isInMenu() ? '' : 'Menu > '}Friends`,
  };
  addAbout(whoIs(null, name, look), lines[kind]);
}
