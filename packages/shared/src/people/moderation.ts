import type { CampEdit } from '../camps/camp-team';
import type { CampAbout } from '../camps/camps';
import { MAX_NAME_LENGTH } from '../protocol';
import { cleanText } from '../text';
import type { Look } from './looks';

/** Who looks after the whole game, besides the owners of camps after theirs. The later ones can do more. */
export const ROLES = ['moderator', 'developer'] as const;
export type Role = (typeof ROLES)[number];

/** Whether someone can do something about someone else: only about those below them. */
export const outranks = (role: Role | null, other: Role | null) =>
  role !== null && ROLES.indexOf(role) > (other === null ? -1 : ROLES.indexOf(other));

/** What keeps someone from something for a while, or for good: writing, talking, or playing at all. */
export const BANS = ['chat', 'voice', 'game'] as const;
export type Ban = (typeof BANS)[number];
/** Everything that can be done about someone, from the mildest on. */
export const MEASURES = ['warn', 'kick', ...BANS] as const;
export type Measure = (typeof MEASURES)[number];
export const isBan = (measure: Measure): measure is Ban => BANS.some((one) => one === measure);

/** How long a ban can last, in hours, or null for good. */
export const BAN_HOURS = [1, 24, 24 * 7, 24 * 30, null] as const;
export type BanHours = (typeof BAN_HOURS)[number];

/** What a report or a measure can be about. */
export const REASONS = ['insults', 'harassment', 'spam', 'voice', 'name', 'cheating', 'other'] as const;
export type Reason = (typeof REASONS)[number];
const isReason = (value: unknown): value is Reason => REASONS.some((one) => one === value);
export const MAX_NOTE_LENGTH = 160;

/** Why something was done, as the one it's about gets to know. */
export interface Because {
  reason: Reason;
  /** In someone's own words. May be empty. */
  note: string;
}

/** What someone can't do right now, and until when, in ms on the calendar's clock. Null if it's for good. */
export interface Bar extends Because {
  until: number | null;
}
export type Bars = Partial<Record<Ban, Bar>>;

/** What someone wants to do about someone else. */
export interface MeasureAsked extends Because {
  measure: Measure;
  hours: BanHours;
}

function readBecause({ reason, note }: Record<string, unknown>): Because | null {
  return isReason(reason) ? { reason, note: typeof note === 'string' ? cleanText(note, MAX_NOTE_LENGTH) : '' } : null;
}

/** Reads what someone reports, or returns null if something is wrong with it. */
export const parseReport = readBecause;

/** The same for a measure. */
export function parseMeasure(sent: Record<string, unknown>): MeasureAsked | null {
  const because = readBecause(sent);
  const measure = MEASURES.find((one) => one === sent['measure']);
  const hours = BAN_HOURS.find((one) => one === sent['hours']);
  return because && measure && hours !== undefined ? { ...because, measure, hours } : null;
}

/** What came of it. */
export type MeasureResult =
  | 'done'
  /** They aren't playing anymore. */
  | 'gone'
  /** They look after the game too. */
  | 'staff'
  /** They play without an account, so they can't talk anyway. */
  | 'guest';
export type ReportResult = 'done' | 'gone' | 'often';

type Place = Pick<CampAbout, 'code' | 'name'>;

/** Someone who plays right now, for those who look after the game. */
export interface Playing {
  /** Their id at the camp. */
  player: string;
  name: string;
  look: Look;
  role: Role | null;
  isGuest: boolean;
  camp: Place;
  bars: Bars;
  /** Since when they have an account, for developers to tell apart whom they pick to look after the game. */
  since?: number;
}

/** Something that was done about someone. */
export interface MeasureTaken extends Bar {
  id: string;
  measure: Measure;
  name: string;
  look: Look | null;
  isGuest: boolean;
  /** Who did it, by the name they had. */
  by: string;
  at: number;
  /** Who ended it early. */
  liftedBy: string | null;
  /** Whether it still keeps them from something. */
  isOn: boolean;
  /** What they tried to write, if the server did it by itself for a word that isn't allowed. Nobody got that. */
  tried: string | null;
}

/** Someone was reported, and nobody has looked at it yet. */
export interface Report extends Because {
  id: string;
  name: string;
  look: Look | null;
  isGuest: boolean;
  by: string;
  at: number;
  camp: string;
  /** What they had written, as far as whoever reported them could read it. */
  lines: string[];
  /** Their id at the camp, while they still play. */
  player: string | null;
  /** What was done about them before. */
  before: number;
  /**
   * For reports about someone's voice, whether there's what they said a minute before and after it. That's only there
   * once the minute is over. Null for all others.
   */
  sound: 'soon' | 'there' | 'nothing' | null;
}

/** What those who look after the game see. */
export interface ModerationAnswer {
  playing: Playing[];
  reports: Report[];
  /** The last ones first. */
  measures: MeasureTaken[];
  /** Only for developers, who pick them. */
  moderators: { id: string; name: string; look: Look | null }[];
}

/** What there is in the history of those who look after the game, and how it can be narrowed down. */
export const STAFF_ACTIONS = {
  players: ['measure', 'lift'],
  reports: ['report'],
  unseen: ['unseen', 'look-into'],
  others: ['pick-game-moderator', 'drop-game-moderator', 'announce', 'edit'],
} as const;
export type StaffKind = keyof typeof STAFF_ACTIONS;
export const STAFF_KINDS = Object.keys(STAFF_ACTIONS) as StaffKind[];
export type StaffAction = (typeof STAFF_ACTIONS)[StaffKind][number];

/** Something that one of them did. */
export interface StaffEvent {
  id: string;
  at: number;
  action: StaffAction;
  /** By the name they had. */
  by: string;
  /** What was done about someone, and until when, for `measure` and `lift`. */
  measure: Measure | null;
  until: number | null;
  /** Whom it was about, by the name they had. */
  whom: { name: string; look: Look | null; isGuest: boolean } | null;
  reason: Reason | null;
  /** Or what was announced. */
  note: string;
  /** Where they were unseen, or what was reported happened. */
  camp: string | null;
  /** What was changed about everyone's camp. */
  edits: CampEdit[];
}

/** The last things first. `next` is what to ask for the older ones with, if there are any. */
export interface StaffHistoryAnswer {
  events: StaffEvent[];
  next: string | null;
}

/** Whether someone was called by their name, however it's written. It has to be typed to have them look after the whole game. */
export const isNameOf = (name: string, typed: string) =>
  typed.trim() !== '' && cleanText(typed, MAX_NAME_LENGTH).toLowerCase() === name.trim().toLowerCase();

/** What came of having someone look after the whole game: `name` if that's not what they are called. */
export type PickGameModeratorResult = 'done' | 'gone' | 'guest' | 'name' | 'forbidden';

/** What came of someone being sent out of a camp. Those who help the owner can't do that to each other: `team`. */
export type SendOutResult = 'done' | 'gone' | 'staff' | 'team';
/** Someone who can't come to a camp. */
export interface KeptOut {
  id: string;
  name: string;
  look: Look | null;
  /** So it only lasts a day. */
  isGuest: boolean;
}
