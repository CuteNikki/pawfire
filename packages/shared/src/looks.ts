/** Everything a player can pick for their cat. The client decides what each looks like. */

export const COATS = [
  'snow',
  'cream',
  'honey',
  'ginger',
  'rose',
  'cinnamon',
  'cocoa',
  'smoke',
  'slate',
  'midnight',
] as const;
export type Coat = (typeof COATS)[number];

export const PATTERNS = ['plain', 'socks', 'tabby', 'flame', 'patches', 'points'] as const;
export type Pattern = (typeof PATTERNS)[number];

export const EYES = ['ink', 'amber', 'leaf', 'sea', 'violet', 'berry'] as const;
export type Eyes = (typeof EYES)[number];

export const NOSES = ['pink', 'coral', 'mauve', 'cocoa', 'ink'] as const;
export type Nose = (typeof NOSES)[number];

export const CHEEKS = ['blush', 'freckles', 'whiskers', 'none'] as const;
export type Cheeks = (typeof CHEEKS)[number];

export const NECKWEAR = ['none', 'collar', 'bandana', 'scarf', 'bow'] as const;
export type Neckwear = (typeof NECKWEAR)[number];

export const CLOTHS = [
  'cherry',
  'pumpkin',
  'sun',
  'pine',
  'lagoon',
  'denim',
  'plum',
  'petal',
  'chalk',
  'coal',
] as const;
export type Cloth = (typeof CLOTHS)[number];

export const CLOTH_PATTERNS = ['plain', 'stripes', 'dots'] as const;
export type ClothPattern = (typeof CLOTH_PATTERNS)[number];

export interface Look {
  coat: Coat;
  pattern: Pattern;
  /** The color of the pattern. */
  mark: Coat;
  eyes: Eyes;
  nose: Nose;
  cheeks: Cheeks;
  neck: Neckwear;
  neckColor: Cloth;
  neckPattern: ClothPattern;
}

const OPTIONS: { [Part in keyof Look]: readonly Look[Part][] } = {
  coat: COATS,
  pattern: PATTERNS,
  mark: COATS,
  eyes: EYES,
  nose: NOSES,
  cheeks: CHEEKS,
  neck: NECKWEAR,
  neckColor: CLOTHS,
  neckPattern: CLOTH_PATTERNS,
};
const PARTS = Object.keys(OPTIONS) as (keyof Look)[];

/** Reads a look someone sent or saved, or returns null if any part of it isn't one of the options. */
export function parseLook(value: unknown): Look | null {
  if (typeof value !== 'object' || value === null) return null;
  const given = value as Record<string, unknown>;
  if (!PARTS.every((part) => (OPTIONS[part] as readonly unknown[]).includes(given[part]))) return null;
  return Object.fromEntries(PARTS.map((part) => [part, given[part]])) as unknown as Look;
}

/** A surprise, with a pattern that can be told from the coat. */
export function randomLook(random: () => number = Math.random): Look {
  const pick = <T>(options: readonly T[]) => options[Math.floor(random() * options.length)] as T;
  const coat = pick(COATS);
  return {
    coat,
    pattern: pick(PATTERNS),
    mark: pick(COATS.filter((color) => color !== coat)),
    eyes: pick(EYES),
    nose: pick(NOSES),
    cheeks: pick(CHEEKS),
    neck: pick(NECKWEAR),
    neckColor: pick(CLOTHS),
    neckPattern: pick(CLOTH_PATTERNS),
  };
}

/** The emotes there are to pick from. */
export const EMOTES = ['wave', 'cheer', 'laugh', 'dance', 'sit', 'lie'] as const;
/** On the belly, the left side, the back and the right side: the order in which a cat rolls over. */
export const LYING = ['lie', 'lieLeft', 'lieBack', 'lieRight'] as const;
export type Lying = (typeof LYING)[number];
export type PickedEmote = (typeof EMOTES)[number];
/** What takes two: a pat on the head, and a hug, which one offers with open arms and the other accepts. */
export const TOUCHES = ['pat', 'hug'] as const;
export type Touch = (typeof TOUCHES)[number];
export type Emote = PickedEmote | Lying | 'openArms' | Touch;

/** How long an emote plays, in seconds. The ones without a time go on until the player moves. */
export const EMOTE_SECONDS: Record<Emote, number | null> = {
  wave: 2.2,
  cheer: 2.2,
  laugh: 2.4,
  dance: null,
  sit: null,
  lie: null,
  lieLeft: null,
  lieBack: null,
  lieRight: null,
  openArms: null,
  pat: 3,
  hug: 4.2,
};

export const isEmote = (value: unknown): value is Emote =>
  typeof value === 'string' && Object.hasOwn(EMOTE_SECONDS, value);

export const isLying = (emote: Emote | null): emote is Lying => (LYING as readonly unknown[]).includes(emote);

export const isTouch = (emote: unknown): emote is Touch => (TOUCHES as readonly unknown[]).includes(emote);

/** Whether an emote goes on until the player ends it. */
export const isLasting = (emote: Emote | null) => emote !== null && EMOTE_SECONDS[emote] === null;

/** What a cat does when it's asked to lie down: whoever already lies rolls over. */
export function lieDown(current: Emote | null): Lying {
  return LYING[(LYING.indexOf(current as Lying) + 1) % LYING.length] ?? 'lie';
}
