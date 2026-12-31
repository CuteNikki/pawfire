import { HUB, isIslandSize, isLandSeed, type IslandSize, type LandSeed } from '../land/land';
import type { Sky } from '../sky/sky';
import { cleanText } from '../text';

/** How many a new camp has room for, until its owner decides otherwise. */
export const USUAL_PLAYERS = 12;
/** The same for the island in the middle, which belongs to everyone. */
export const HUB_PLAYERS = 100;
/** How many a camp can be made for. */
export const CAMP_SIZES = [2, 4, 6, 8, USUAL_PLAYERS, 20, 30, 50] as const;
export type CampSize = (typeof CAMP_SIZES)[number];
/** The same for everyone's camp, which developers can make smaller for a while. */
export const HUB_SIZES = [20, 30, 50, HUB_PLAYERS] as const;
export const MAX_CAMP_NAME_LENGTH = 24;
/** What kind of camp it is, for others to find the right one. */
export const TAGS = ['chill', 'newcomers', 'talkative', 'quiet', 'fishing', 'roleplay'] as const;
export type Tag = (typeof TAGS)[number];
export const MOST_TAGS = 3;

/** What its owner decides about a camp. */
export interface CampDetails {
  name: string;
  /** Whether it's on the list for everyone, or only for those who have its code. */
  isPublic: boolean;
  /** Whether guests have to stay out, as they can only be blocked for a day. */
  accountsOnly: boolean;
  /** Whether those close to each other can talk there. Parties always can, as only they hear it. */
  voice: boolean;
  /** One of `CAMP_SIZES`, or of `HUB_SIZES` at everyone's camp. */
  size: number;
  tags: Tag[];
  /** How big its island is. */
  island: IslandSize;
  /** What the island is made out of: the same one makes the same island. */
  seed: number;
}

export interface CampAbout extends CampDetails {
  /** What others join it with. Null for the camp that belongs to nobody, which is always there. */
  code: string | null;
}

/** On the list of camps. */
export interface CampListing extends CampAbout {
  players: number;
}

/** What the server says about its camps. */
export interface CampsAnswer {
  /** Everyone's camp first, and then those with the most players. */
  camps: CampListing[];
  /** The one of whoever asks, if they are signed in and have one. */
  mine: CampListing | null;
}

/** Everything about someone's own camp, for them to change it from anywhere. */
export interface OwnCamp {
  camp: CampListing;
  /** Its times are on the calendar's clock, as the server has it: `now`, in ms. */
  sky: Sky;
  now: number;
  /** That it can have camp moderators and a history. Older servers know neither. */
  hasTeam?: true;
}

export const EVERYONES_CAMP: CampAbout = {
  code: null,
  name: "Everyone's camp",
  isPublic: true,
  accountsOnly: false,
  voice: true,
  size: HUB_PLAYERS,
  tags: [],
  island: HUB.size,
  seed: HUB.seed,
};

/** Whether it's everyone's, on the big island. */
export const isHub = ({ code }: Pick<CampAbout, 'code'>) => code === null;

/** What it takes to make a camp's island. */
export const landOf = ({ island, seed }: Pick<CampDetails, 'island' | 'seed'>): LandSeed => ({ size: island, seed });

/** For an island that nobody has seen yet. */
export const newSeed = () => crypto.getRandomValues(new Uint32Array(1))[0] ?? 0;

/** Without vowels, for no words to come up, and without what looks the same as something else. */
const CODE_LETTERS = 'BCDFGHJKMNPQRTVWXZ2346789';
export const CODE_LENGTH = 6;
/** The largest byte that doesn't make some letters come up more often than others. */
const FAIR = 256 - (256 % CODE_LETTERS.length);

export function newCode() {
  let code = '';
  while (code.length < CODE_LENGTH) {
    for (const byte of crypto.getRandomValues(new Uint8Array(CODE_LENGTH))) {
      if (byte < FAIR && code.length < CODE_LENGTH) code += CODE_LETTERS[byte % CODE_LETTERS.length];
    }
  }
  return code;
}

/** Reads a code however it's written, or returns null if it can't be one. */
export function parseCode(value: unknown): string | null {
  if (typeof value !== 'string' || value.length > CODE_LENGTH * 4) return null;
  const code = value.replace(/[\s-]/g, '').toUpperCase();
  return code.length === CODE_LENGTH && [...code].every((letter) => CODE_LETTERS.includes(letter)) ? code : null;
}

const isTag = (value: unknown): value is Tag => TAGS.includes(value as Tag);

/** Whether a camp can have room for so many. */
export const isSizeFor = (about: Pick<CampAbout, 'code'>, size: number) =>
  (isHub(about) ? HUB_SIZES : CAMP_SIZES).some((one) => one === size);

/** Reads what someone wants their camp to be like, or returns null if something is wrong with it. */
export function parseDetails(value: unknown, sizes: readonly number[] = CAMP_SIZES): CampDetails | null {
  if (typeof value !== 'object' || value === null) return null;
  const {
    name,
    isPublic,
    accountsOnly = false,
    voice = true,
    size,
    tags,
    island,
    seed,
  } = value as Record<string, unknown>;
  if (
    typeof name !== 'string' ||
    typeof isPublic !== 'boolean' ||
    typeof accountsOnly !== 'boolean' ||
    typeof voice !== 'boolean' ||
    !Array.isArray(tags) ||
    !isIslandSize(island) ||
    !isLandSeed(seed)
  )
    return null;
  const cleaned = cleanText(name, MAX_CAMP_NAME_LENGTH);
  if (!cleaned || !sizes.some((one) => one === size)) return null;
  // Always in the same order, and none of them twice
  const found = TAGS.filter((tag) => tags.filter(isTag).includes(tag));
  if (found.length > MOST_TAGS) return null;
  return { name: cleaned, isPublic, accountsOnly, voice, size: Number(size), tags: found, island, seed };
}

const DETAILS = ['name', 'isPublic', 'accountsOnly', 'voice', 'size', 'tags', 'island', 'seed'] as const;
export type CampDetail = (typeof DETAILS)[number];

/**
 * Reads which of the details someone changed, as they send all of them, and the rest may be older than what the camp is like by
 * now. Null from games that don't say it.
 */
export function parseChanged(value: unknown): CampDetail[] | null {
  const changed = (value as { changed?: unknown } | null | undefined)?.changed;
  return Array.isArray(changed) ? DETAILS.filter((detail) => changed.includes(detail)) : null;
}
