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
  /** Where they are, unless that camp is only for those with an invite, or they don't want it seen. */
  camp: { code: string | null; name: string } | null;
}

export interface Party {
  id: string;
  /** Which of the members this is for, and who takes the others along. */
  you: string;
  leader: string;
  members: PartyMember[];
  /** Whether the one this is for goes along when the leader goes to another camp. */
  comesAlong: boolean;
  /** Those who haven't answered yet, with their ids at the camp while whoever this is for is there too. */
  waiting: { name: string; player: string | null }[];
}

export interface PartyInvite {
  /** Of the party. */
  id: string;
  /** Who asks. */
  name: string;
  look: Look;
}

/** What came of inviting someone. */
export type PartyInviteResult =
  | 'invited'
  | 'already'
  | 'full'
  | 'gone'
  /** They play without an account. */
  | 'guest'
  /** They don't want to be invited to parties, or not by them. */
  | 'closed';
/** What came of joining a party. */
export type PartyJoinResult = 'joined' | 'full' | 'gone';

/** Something that happened with a party. */
export interface PartyNews {
  kind: 'invited' | 'joined' | 'left' | 'declined' | 'removed' | 'promoted' | 'called';
  name: string;
  /** Where the leader wants everyone. */
  camp?: string;
}
