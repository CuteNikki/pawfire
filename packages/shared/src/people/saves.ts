import { joinCollections, parseCollection, sameCollection, type Collection } from '../play/collection';
import { MAX_NAME_LENGTH } from '../protocol';
import { cleanText } from '../text';
import { FIRST_LOOKS, lookAt, LOOKS_VERSION, parseSavedLook, sameLook, withUnknown, type Look } from './looks';
import type { Role } from './moderation';
import type { Privacy } from './privacy';

/** How many characters a player can save. */
export const KEPT_LOOKS = 12;

/** What a player has made theirs, kept with their account or in their browser. */
export interface Save {
  name: string;
  look: Look;
  /** The characters they saved, to go back to. */
  kept: Look[];
  /** What they have caught. */
  catches: Collection;
}

/** Who someone is at Discord. */
export interface Person {
  name: string;
  /** The address of their picture. */
  picture: string;
}

/** What the server says about whoever asks. `steam` is there if it lets people in from Steam. */
export type AccountAnswer =
  /** This server has no accounts. */
  | { status: 'off' }
  | { status: 'guest'; steam?: true }
  /** Nothing is saved yet right after signing in for the first time. */
  | {
      status: 'signed-in';
      id: string;
      person: Person | null;
      /** Where they can sign in to it from. */
      connected: { discord: boolean; steam: boolean };
      /** Whether they look after the whole game. */
      role: Role | null;
      revision: number;
      save: Save | null;
      privacy: Privacy;
      steam?: true;
    };

const has = (looks: Look[], look: Look) => looks.some((other) => sameLook(other, look));

export function parseSave(value: unknown): Save | null {
  if (typeof value !== 'object' || value === null) return null;
  const { name, look, kept, catches } = value as Record<string, unknown>;
  const parsed = parseSavedLook(look);
  if (typeof name !== 'string' || !parsed || !Array.isArray(kept)) return null;
  const looks: Look[] = [];
  for (const one of kept.slice(0, KEPT_LOOKS)) {
    const another = parseSavedLook(one);
    if (another && !has(looks, another)) looks.push(another);
  }
  return { name: cleanText(name, MAX_NAME_LENGTH), look: parsed, kept: looks, catches: parseCollection(catches) };
}

const sameKept = (one: Look[], other: Look[]) =>
  one.length === other.length && one.every((look, i) => sameLook(look, other[i] as Look));

export const sameSave = (one: Save, other: Save) =>
  one.name === other.name &&
  sameLook(one.look, other.look) &&
  sameKept(one.kept, other.kept) &&
  sameCollection(one.catches, other.catches);

/**
 * What a game sent that only knows the looks of that version (see `LOOKS_VERSION`), with everything `stored` has that it couldn't
 * know. It would be lost otherwise, as soon as someone changes anything in a tab that has been open for longer.
 */
export function keepUnknown(stored: Save | null, sent: Save, version: unknown): Save {
  const knows = Number.isSafeInteger(version) ? (version as number) : FIRST_LOOKS;
  if (!stored || knows >= LOOKS_VERSION) return sent;
  const seenAs = (look: Look) => (one: Look) => sameLook(lookAt(knows, one), look);
  const kept: Look[] = [];
  for (const look of sent.kept) {
    // Two that only differ in what it doesn't know are one there
    const same = stored.kept.filter(seenAs(look));
    kept.push(...(same.length ? same : [look]).filter((one) => !has(kept, one)));
  }
  return {
    ...sent,
    look: [stored.look, ...stored.kept].find(seenAs(sent.look)) ?? withUnknown(knows, stored.look, sent.look),
    kept: kept.slice(0, KEPT_LOOKS),
  };
}

/** Both one after the other, without the same one twice. What doesn't fit is `left`. */
export function joinKept(first: Look[], second: Look[]) {
  const all = [...first, ...second.filter((look) => !has(first, look))];
  return { kept: all.slice(0, KEPT_LOOKS), left: all.slice(KEPT_LOOKS) };
}

/**
 * Brings together what two devices made of the same save, `base`. Where only one of them changed something, that counts. Where
 * both did, `newer` says whose it is.
 */
export function mergeSaves(base: Save, mine: Save, theirs: Save, newer: 'mine' | 'theirs'): Save {
  const pick = <T>(same: (one: T, other: T) => boolean, before: T, here: T, there: T) => {
    if (same(before, here)) return there;
    if (same(before, there)) return here;
    return newer === 'mine' ? here : there;
  };
  // Removed here, or added here
  const left = theirs.kept.filter((look) => has(mine.kept, look) || !has(base.kept, look));
  const added = mine.kept.filter((look) => !has(base.kept, look));
  return {
    name: pick((one, other) => one === other, base.name, mine.name, theirs.name),
    look: pick(sameLook, base.look, mine.look, theirs.look),
    kept: joinKept(left, added).kept,
    catches: joinCollections(mine.catches, theirs.catches),
  };
}
