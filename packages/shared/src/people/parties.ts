import type { Look } from './looks';

/** How many can be in a party. */
export const PARTY_SIZE = 8;

/** Someone in the same party, who may be at another camp. */
export interface PartyMember {
  /** Only of this party, and what their voice goes by there. */
  id: string;
  name: string;
  look: Look;
  /** Their id at the camp, while whoever this is for is there too. */
  player: string | null;
  isOnline: boolean;
  /** Whether they are in the menu that the game opens with, and at no camp. */
  inMenu: boolean;
  /** Where they are, unless that camp is only for those with an invite, or they don't want it seen. */
  camp: { code: string | null; name: string } | null;
}

export interface Party {
  id: string;
  /** Which of the members this is for, and who takes the others along. */
  you: string;
  leader: string;
  members: PartyMember[];
  /** Whether anyone can join it without an invite. */
  isPublic: boolean;
  /** Whether the one this is for goes along when the leader goes to another camp. */
  comesAlong: boolean;
  /** Those who haven't answered yet, with their ids at the camp while whoever this is for is there too. */
  waiting: { name: string; player: string | null }[];
}

/** A party that anyone can join, as everyone sees it. */
export interface PublicParty {
  id: string;
  /** Who leads it. */
  name: string;
  look: Look;
  size: number;
}

export interface PartyInvite {
  /** Of the party. */
  id: string;
  /** Who asks. */
  name: string;
  look: Look;
  /** Their id at the camp, while whoever this is for is there too. */
  player: string | null;
  /** The id of the friendship, if they are friends. */
  friend?: string;
}

/** What came of inviting someone. */
export type PartyInviteResult =
  | 'invited'
  | 'already'
  | 'full'
  | 'gone'
  /** They don't want to be invited to parties, or not by them. */
  | 'closed';
/** What came of joining a party. It's `gone` as well if it isn't for them. */
export type PartyJoinResult = 'joined' | 'full' | 'gone';

/** Something that happened with a party. */
export interface PartyNews {
  kind: 'invited' | 'joined' | 'left' | 'declined' | 'removed' | 'promoted' | 'called' | 'public' | 'private' | 'ended';
  name: string;
  /** Of whoever has that name. */
  look: Look | null;
  /** Where the leader wants everyone. */
  camp?: string;
}
