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
  isOnline: boolean;
  /** Where they are, unless that camp is only for those with an invite. */
  camp: { code: string | null; name: string } | null;
  /** Whether they've asked whoever asks to come there. */
  invites: boolean;
}

/** What the server says about someone's friends. */
export interface FriendsAnswer {
  /** Those who are online first. */
  friends: Friend[];
  /** Who wants to be friends, and hasn't got an answer yet. */
  asking: Acquaintance[];
  /** Whom they've asked themselves. They don't hear about a no. */
  asked: Acquaintance[];
  /** Who can't come to their camp, ask to be friends or talk to them. */
  blocked: Acquaintance[];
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
  | 'full';

/** What came of blocking someone. Guests have to leave the camp of whoever does, but could come back. */
export type BlockResult = 'blocked' | 'guest' | 'gone';

/** Something a friend, or someone who wants to be one, did. */
export interface FriendNews {
  kind: 'asked' | 'accepted' | 'online' | 'invited';
  name: string;
  /** What they've invited to. */
  camp?: string;
}
