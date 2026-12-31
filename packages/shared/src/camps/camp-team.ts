import type { Look } from '../people/looks';
import type { Sky } from '../sky/sky';
import { clockTime, hourAt } from '../sky/time';
import { weatherAt } from '../sky/weather';
import type { CampAbout, CampDetails } from './camps';
import { rulesOf, type RuleName } from './rules';

/** How many a camp's owner can pick to help with it. */
export const MOST_CAMP_MODERATORS = 10;

/** What someone is at one camp, besides one who came to visit. It has nothing to do with a `Role`, which is about the whole game. */
export type CampRank = 'owner' | 'camp-moderator';

/** Whether someone can send someone else out of a camp: owners anyone, and those who help them only visitors. */
export const mayAct = (mine: CampRank | null, theirs: CampRank | null) =>
  mine === 'owner' ? theirs !== 'owner' : mine === 'camp-moderator' && theirs === null;

/** What the owner's helpers can change about a camp. Everything else stays as it is. */
export const changedByHelper = (about: CampAbout, { name, tags }: CampDetails): CampAbout => ({ ...about, name, tags });

/** What developers can change about everyone's camp. Its island is made for the tables and all that's there, and anyone can come. */
export const changedAtHub = (
  about: CampAbout,
  { name, accountsOnly, voice, size, tags }: Omit<CampDetails, 'isPublic' | 'island' | 'seed'>,
): CampAbout => ({ ...about, name, accountsOnly, voice, size, tags });

/** What came of picking someone. Guests have no account to remember, and there can be only so many. */
export type PickResult = 'done' | 'gone' | 'guest' | 'full';

/** Someone who helps with a camp. */
export interface CampModerator {
  id: string;
  name: string;
  look: Look | null;
}

/** Everything about a camp that can be changed. The `hour` is as on a clock, and the `zone` that of a real place. */
export type CampPart = keyof CampDetails | 'hour' | 'zone' | 'weather' | 'season' | RuleName;
export type PartValue = string | number | boolean | null | string[];
export interface CampEdit {
  what: CampPart;
  before: PartValue;
  after: PartValue;
}

/** What a camp is like at a moment, part by part. */
export function partsOf(about: CampDetails, { time, weather, season }: Sky, now: number): Record<CampPart, PartValue> {
  const { name, isPublic, accountsOnly, voice, size, tags, island, seed } = about;
  return {
    name,
    isPublic,
    accountsOnly,
    voice,
    size,
    tags,
    island,
    seed,
    hour: clockTime(hourAt(time, now)),
    zone: time.zone,
    weather: weatherAt(weather, season.season, now),
    season: season.season,
    ...rulesOf(time, weather, season),
  };
}

const isSame = (one: PartValue, other: PartValue) => JSON.stringify(one) === JSON.stringify(other);

/** What is different, in the order of the parts. */
export function editsBetween(before: Record<CampPart, PartValue>, after: Record<CampPart, PartValue>): CampEdit[] {
  return (Object.keys(after) as CampPart[])
    .filter((what) => !isSame(before[what], after[what]))
    .map((what) => ({ what, before: before[what], after: after[what] }));
}

/** What the owner of a camp and those who help do there. */
export type CampAction =
  'edit' | 'new-code' | 'send-out' | 'keep-out' | 'let-in' | 'pick-camp-moderator' | 'drop-camp-moderator';

/** Something that was done at a camp. */
export interface CampEvent {
  id: string;
  at: number;
  action: CampAction;
  /** By the names they have now. Someone who deleted their account has none anymore. */
  by: { name: string; look: Look | null };
  whom: { name: string; look: Look | null; isGuest: boolean } | null;
  /** What was changed, for `edit`, one after the other. The same part may be in there again, also as it was before. */
  edits: CampEdit[];
}

/** The last things first. With `more`, there are older ones to ask for. */
export interface CampHistoryAnswer {
  events: CampEvent[];
  more: boolean;
}
