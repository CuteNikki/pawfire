import type { Look } from './looks';

/** How many friends someone can have, together with those they've asked. */
export const MOST_FRIENDS = 100;

/** Someone with an account, as others know them: by the character they last played. */
export interface Acquaintance {
  /** Of the two of them, not of the other's account. */
  id: string;
  name: string;
  /** Null before they have saved a character. */
  look: Look | null;
  /** Their id at the camp, while whoever asks is there too. */
  player: string | null;
}

export interface Friend extends Acquaintance {
  /** False as well for those who don't want it seen. */
  isOnline: boolean;
  /** Whether they are in the menu that the game opens with, and at no camp. */
  inMenu: boolean;
  /** Where they are, unless that camp is only for those with an invite, or they don't want it seen. */
  camp: { code: string | null; name: string } | null;
  /** Whether they've asked whoever asks to come there. */
  invites: boolean;
  /** Whether they are in the same party, or have been invited to it. */
  inParty: boolean;
  /** Their id in it, while they are in there. */
  member: string | null;
  /** Whether they want to be invited. */
  takesCampInvites: boolean;
  takesPartyInvites: boolean;
  takesWhispers: boolean;
}

/** Someone who can't come to a player's camp, ask to be friends or talk to them. */
export interface Blocked extends Acquaintance {
  /** Whether they play without an account, so that it only lasts a day. */
  isGuest: boolean;
}

/** What the server says about someone's friends. */
export interface FriendsAnswer {
  /** Those who are online first. */
  friends: Friend[];
  /** Who wants to be friends, and hasn't got an answer yet. */
  asking: Acquaintance[];
  /** Whom they've asked themselves. They don't hear about a no. */
  asked: Acquaintance[];
  blocked: Blocked[];
  /** Everyone at the same camp who is blocked, also if they came back as a guest: their ids, and that of the block. */
  unheard: Record<string, string>;
  /** Everyone whose voice they don't want to hear, by their ids at the same camp and in the same party. */
  muted: string[];
}

/** What came of asking someone. */
export type AskResult =
  | 'asked'
  /** They had asked as well, so now they are. */
  | 'friends'
  /** Already friends, or already asked. */
  | 'already'
  /** Not before they let them again themselves. */
  | 'blocked'
  /** They play without an account. */
  | 'guest'
  /** They aren't at the same camp anymore. */
  | 'gone'
  /** They don't want to be asked. */
  | 'closed'
  | 'full';

/** What came of blocking someone. For guests it lasts a day, and nobody can block those who look after the whole game. */
export type BlockResult = 'blocked' | 'guest' | 'gone' | 'staff';

/** What came of turning someone's voice off or on. Guests have none. */
export type MuteResult = 'done' | 'guest' | 'gone';

/** Something a friend, or someone who wants to be one, did. */
export interface FriendNews {
  kind: 'asked' | 'accepted' | 'online' | 'invited';
  name: string;
  look: Look | null;
  /** What they've invited to. */
  camp?: string;
}
