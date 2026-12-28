/** Everything a player can pick for their character. The client decides what each looks like. */

/** A color that has no name here: `#` and six small hexadecimal digits. Every part with a color takes any of them. */
export type OwnColor = `#${string}`;
const OWN_COLOR = /^#[\da-f]{6}$/;
export const isOwnColor = (value: unknown): value is OwnColor => typeof value === 'string' && OWN_COLOR.test(value);
const namesOf = <Name extends string>(colors: Record<Name, OwnColor>) => Object.keys(colors) as Name[];

export const SPECIES = [
  'cat',
  'dog',
  'fox',
  'bunny',
  'bear',
  'redPanda',
  'raccoon',
  'monkey',
  'mouse',
  'otter',
  'deer',
  'sheep',
  'axolotl',
] as const;
export type Species = (typeof SPECIES)[number];

export const COAT_COLORS = {
  snow: '#fbf6ee',
  cream: '#f3dcb8',
  honey: '#e5b36c',
  ginger: '#ea8f48',
  rose: '#eeb0b4',
  cinnamon: '#b8693f',
  cocoa: '#7b5142',
  smoke: '#a9adb8',
  slate: '#6b7183',
  midnight: '#413d50',
} as const;
/** The other ones there are to pick, next to those that the player makes. */
export const MORE_COATS: readonly OwnColor[] = [
  '#f4b183',
  '#99472f',
  '#5b3a30',
  '#25222c',
  '#9cc3e0',
  '#a9d8b8',
  '#c3aede',
  '#f08bb4',
  '#f5e08a',
];
export const COATS = namesOf(COAT_COLORS);
export type Coat = (typeof COATS)[number] | OwnColor;

export const PATTERNS = ['plain', 'socks', 'tabby', 'flame', 'patches', 'points', 'mittens', 'mask'] as const;
export type Pattern = (typeof PATTERNS)[number];

export const EYE_COLORS = {
  ink: '#4a3540',
  amber: '#d98a2b',
  leaf: '#6a9f45',
  sea: '#3f8fc4',
  violet: '#8d6bc9',
  berry: '#c4517a',
} as const;
export const MORE_EYES: readonly OwnColor[] = [
  '#e9b93c',
  '#b55a34',
  '#8c7a3a',
  '#2f8f6b',
  '#62c2a4',
  '#6db7ea',
  '#35508f',
  '#b49be8',
  '#ec7fa5',
  '#c23b3f',
  '#7b4a35',
  '#8f9bab',
  '#26222b',
];
export const EYES = namesOf(EYE_COLORS);
export type Eyes = (typeof EYES)[number] | OwnColor;

export const NOSE_COLORS = {
  pink: '#e58a94',
  coral: '#d9635c',
  mauve: '#a8708c',
  cocoa: '#7a4a3c',
  ink: '#3a2a33',
} as const;
export const MORE_NOSES: readonly OwnColor[] = ['#f0a987', '#c4517a', '#6b7183', '#1f1a22'];
export const NOSES = namesOf(NOSE_COLORS);
export type Nose = (typeof NOSES)[number] | OwnColor;

export const EYE_SHAPES = [
  'round',
  'almond',
  'dreamy',
  'button',
  'slit',
  'sparkly',
  'shiny',
  'tilted',
  'droopy',
  'tired',
  'fierce',
  'cartoon',
  'tiny',
  'heart',
  'star',
  'swirl',
] as const;
export type EyeShape = (typeof EYE_SHAPES)[number];

export const LASHES = ['none', 'short', 'long', 'winged', 'curled', 'full', 'lower', 'doll'] as const;
export type Lashes = (typeof LASHES)[number];

export const BROWS = [
  'none',
  'dots',
  'lines',
  'thick',
  'bushy',
  'arched',
  'worried',
  'cross',
  'raised',
  'notched',
  'wavy',
] as const;
export type Brows = (typeof BROWS)[number];

export const MOUTHS = [
  'cat',
  'smile',
  'fang',
  'smirk',
  'tiny',
  'tongue',
  'fangs',
  'grin',
  'underbite',
  'blep',
  'wobbly',
  'pout',
] as const;
export type Mouth = (typeof MOUTHS)[number];

export const CHEEKS = ['none', 'blush', 'rosy', 'freckles', 'hearts', 'lines'] as const;
export type Cheeks = (typeof CHEEKS)[number];

export const BLUSH_COLORS = {
  pink: '#f0696e',
  peach: '#f58a4e',
  berry: '#d14b86',
  lilac: '#a06fd0',
} as const;
export const MORE_BLUSHES: readonly OwnColor[] = ['#f7a3b5', '#e0483f', '#f0b23c', '#6cc5a1', '#6bb3e6'];
export const BLUSHES = namesOf(BLUSH_COLORS);
export type Blush = (typeof BLUSHES)[number] | OwnColor;

export const WHISKERS = [
  'none',
  'short',
  'long',
  'curly',
  'droopy',
  'dots',
  'wide',
  'wavy',
  'bent',
  'single',
  'bushy',
  'moustache',
  'walrus',
] as const;
export type Whiskers = (typeof WHISKERS)[number];

export const NECKWEAR = ['none', 'collar', 'bandana', 'scarf', 'bow'] as const;
export type Neckwear = (typeof NECKWEAR)[number];

export const CLOTH_COLORS = {
  cherry: '#d14b4b',
  pumpkin: '#e8833a',
  sun: '#f2c14e',
  pine: '#4f8a5b',
  lagoon: '#4aa3a0',
  denim: '#4d75b3',
  plum: '#8a5a9e',
  petal: '#ee9dae',
  chalk: '#f5efe4',
  coal: '#46414b',
} as const;
export const MORE_CLOTHS: readonly OwnColor[] = [
  '#7d2f3d',
  '#a8553a',
  '#a5c14a',
  '#a6dcc0',
  '#8fc3ea',
  '#2e3f69',
  '#b9a2dc',
  '#c8447c',
  '#7a523f',
];
export const CLOTHS = namesOf(CLOTH_COLORS);
export type Cloth = (typeof CLOTHS)[number] | OwnColor;

export const CLOTH_PATTERNS = ['plain', 'stripes', 'dots'] as const;
export type ClothPattern = (typeof CLOTH_PATTERNS)[number];

export const HATS = [
  'none',
  'beanie',
  'santa',
  'straw',
  'flowers',
  'frog',
  'mushroom',
  'party',
  'crown',
  'witch',
  'antennae',
  'sprout',
  'ribbon',
  'tiara',
  'bucket',
  'headphones',
  'earmuffs',
  'chef',
] as const;
export type Hat = (typeof HATS)[number];

/** Worn together with any hat. */
export const GLASSES = ['none', 'round', 'square', 'hearts', 'stars', 'shades'] as const;
export type Glasses = (typeof GLASSES)[number];

/** On the face or over it, together with any hat. */
export const FACES = ['none', 'sleepmask', 'foxmask', 'eyepatch', 'snorkel', 'plaster', 'blossom', 'bandit'] as const;
export type FaceWear = (typeof FACES)[number];

export const CLOTHES = [
  'none',
  'shirt',
  'sweater',
  'raincoat',
  'overalls',
  'pinafore',
  'hoodie',
  'pyjamas',
  'vest',
  'robe',
  'dragon',
  'sailor',
  'coat',
] as const;
export type Clothes = (typeof CLOTHES)[number];

/** On their back, over any clothes. */
export const BACKS = ['none', 'backpack', 'wings', 'cape'] as const;
export type BackWear = (typeof BACKS)[number];

export const LIGHTS = ['lantern', 'torch'] as const;
export type Light = (typeof LIGHTS)[number];

export interface Look {
  species: Species;
  coat: Coat;
  pattern: Pattern;
  /** The color of the pattern. */
  mark: Coat;
  eyes: Eyes;
  /** The color of the eye on its left, which is the same for most cats. */
  otherEye: Eyes;
  eyeShape: EyeShape;
  lashes: Lashes;
  brows: Brows;
  nose: Nose;
  mouth: Mouth;
  /** The color of the soft parts under the paws and in the ears. */
  beans: Nose;
  cheeks: Cheeks;
  blush: Blush;
  whiskers: Whiskers;
  neck: Neckwear;
  neckColor: Cloth;
  neckPattern: ClothPattern;
  /** The color of what's printed on it. */
  neckMark: Cloth;
  hat: Hat;
  hatColor: Cloth;
  hatPattern: ClothPattern;
  hatMark: Cloth;
  glasses: Glasses;
  glassesColor: Cloth;
  face: FaceWear;
  faceColor: Cloth;
  clothes: Clothes;
  clothesColor: Cloth;
  clothesPattern: ClothPattern;
  clothesMark: Cloth;
  back: BackWear;
  backColor: Cloth;
  backPattern: ClothPattern;
  backMark: Cloth;
  /** The color of the floatie they get when they take one. */
  floatie: Cloth;
  /** What they hold when they want some light. */
  light: Light;
  lightColor: Cloth;
}

const OPTIONS: { [Part in keyof Look]: readonly Look[Part][] } = {
  species: SPECIES,
  coat: COATS,
  pattern: PATTERNS,
  mark: COATS,
  eyes: EYES,
  otherEye: EYES,
  eyeShape: EYE_SHAPES,
  lashes: LASHES,
  brows: BROWS,
  nose: NOSES,
  mouth: MOUTHS,
  beans: NOSES,
  cheeks: CHEEKS,
  blush: BLUSHES,
  whiskers: WHISKERS,
  neck: NECKWEAR,
  neckColor: CLOTHS,
  neckPattern: CLOTH_PATTERNS,
  neckMark: CLOTHS,
  hat: HATS,
  hatColor: CLOTHS,
  hatPattern: CLOTH_PATTERNS,
  hatMark: CLOTHS,
  glasses: GLASSES,
  glassesColor: CLOTHS,
  face: FACES,
  faceColor: CLOTHS,
  clothes: CLOTHES,
  clothesColor: CLOTHS,
  clothesPattern: CLOTH_PATTERNS,
  clothesMark: CLOTHS,
  back: BACKS,
  backColor: CLOTHS,
  backPattern: CLOTH_PATTERNS,
  backMark: CLOTHS,
  floatie: CLOTHS,
  light: LIGHTS,
  lightColor: CLOTHS,
};
/** The parts that are a color, with those that have a name. */
const COLORS: { [Part in keyof Look]?: Record<string, OwnColor> } = {
  coat: COAT_COLORS,
  mark: COAT_COLORS,
  eyes: EYE_COLORS,
  otherEye: EYE_COLORS,
  nose: NOSE_COLORS,
  beans: NOSE_COLORS,
  blush: BLUSH_COLORS,
  neckColor: CLOTH_COLORS,
  neckMark: CLOTH_COLORS,
  hatColor: CLOTH_COLORS,
  hatMark: CLOTH_COLORS,
  glassesColor: CLOTH_COLORS,
  faceColor: CLOTH_COLORS,
  clothesColor: CLOTH_COLORS,
  clothesMark: CLOTH_COLORS,
  backColor: CLOTH_COLORS,
  backMark: CLOTH_COLORS,
  floatie: CLOTH_COLORS,
  lightColor: CLOTH_COLORS,
};
/** The one with a name that's closest to another color. */
function closest(colors: Record<string, OwnColor>, color: OwnColor): string {
  const parts = (one: OwnColor) => [1, 3, 5].map((at) => Number.parseInt(one.slice(at, at + 2), 16));
  const wanted = parts(color);
  const away = (one: OwnColor) => parts(one).reduce((sum, part, i) => sum + (part - (wanted[i] as number)) ** 2, 0);
  const names = Object.keys(colors);
  const distances = names.map((name) => away(colors[name] as OwnColor));
  return names[distances.indexOf(Math.min(...distances))] as string;
}
const PARTS = Object.keys(OPTIONS) as (keyof Look)[];

/** What came later. Looks from before then, and games and servers from before then, don't have it. */
const LATER: Partial<Look> = {
  glasses: 'none',
  glassesColor: 'coal',
  face: 'none',
  faceColor: 'lagoon',
  back: 'none',
  backColor: 'pine',
  backPattern: 'plain',
  backMark: 'sun',
};

/**
 * A look that another version of the game made, as far as this one knows it: without anything that only comes later, and with what
 * there wasn't yet. Everything that a server says goes through this, see `readLooks`.
 */
export const knownLook = (value: object): Look =>
  Object.fromEntries(
    PARTS.map((part) => {
      const options: readonly unknown[] = OPTIONS[part];
      const given = (value as Record<string, unknown>)[part];
      return [
        part,
        options.includes(given) || (part in COLORS && isOwnColor(given)) ? given : (LATER[part] ?? options[0]),
      ];
    }),
  ) as unknown as Look;

/** For `JSON.parse`: has every look in what a server says be one that can be drawn. */
export const readLooks = (key: string, value: unknown) =>
  key === 'look' && typeof value === 'object' && value !== null ? knownLook(value) : value;

/** Reads a look someone sent or saved, or returns null if it isn't one. What a newer game made only lacks what isn't known here. */
export function parseLook(value: unknown): Look | null {
  if (typeof value !== 'object' || value === null) return null;
  const given: Record<string, unknown> = { ...LATER, ...value };
  return PARTS.every((part) => typeof given[part] === 'string') ? knownLook(given) : null;
}

/**
 * Servers from before these ignore every look with one, so nobody could join them: what comes closest there. Whatever is new to a
 * list goes here. This can go once there are no such servers.
 */
const OLDER: { [Part in keyof Look]?: Partial<Record<Look[Part], Look[Part]>> } = {
  eyeShape: {
    shiny: 'round',
    tilted: 'almond',
    droopy: 'dreamy',
    tired: 'dreamy',
    fierce: 'almond',
    cartoon: 'round',
    tiny: 'button',
    heart: 'sparkly',
    star: 'sparkly',
    swirl: 'round',
  },
  whiskers: {
    wide: 'long',
    wavy: 'curly',
    bent: 'droopy',
    single: 'short',
    bushy: 'long',
    moustache: 'curly',
    walrus: 'droopy',
  },
  lashes: { winged: 'short', curled: 'long', full: 'long', lower: 'none', doll: 'long' },
  brows: {
    thick: 'lines',
    bushy: 'lines',
    arched: 'lines',
    worried: 'lines',
    cross: 'lines',
    raised: 'lines',
    notched: 'lines',
    wavy: 'lines',
  },
  mouth: { fangs: 'fang', grin: 'smile', underbite: 'fang', blep: 'tongue', wobbly: 'cat', pout: 'tiny' },
  hat: {
    party: 'none',
    crown: 'none',
    witch: 'none',
    antennae: 'none',
    sprout: 'none',
    ribbon: 'none',
    tiara: 'none',
    bucket: 'straw',
    headphones: 'none',
    earmuffs: 'none',
    chef: 'none',
  },
  clothes: {
    pinafore: 'overalls',
    hoodie: 'sweater',
    pyjamas: 'shirt',
    vest: 'none',
    robe: 'none',
    dragon: 'overalls',
    sailor: 'shirt',
    coat: 'raincoat',
  },
};
/** The look as a server from before then knows it, or the same one if it does. */
export function olderLook(look: Look): Look {
  const known = PARTS.map((part) => {
    const [value, colors] = [look[part], COLORS[part]];
    if (colors && isOwnColor(value)) return [part, closest(colors, value)];
    return [part, (OLDER[part] as Record<string, string> | undefined)?.[value] ?? value];
  });
  return known.some(([part, value]) => look[part as keyof Look] !== value) ? Object.fromEntries(known) : look;
}

/**
 * Which looks this game knows, for the server to keep what an older one can't: it goes along with everything that's saved. It goes up
 * when anything new can be picked, which is then in `SINCE`, or in `PARTS_SINCE` if it's a whole part. Games from before there was this know the first ones.
 */
export const LOOKS_VERSION = 4;
export const FIRST_LOOKS = 1;
const SINCE: { [Part in keyof Look]?: Partial<Record<Look[Part], number>> } = {
  eyeShape: { shiny: 4, tilted: 4, droopy: 4, tired: 4, fierce: 4, cartoon: 4, tiny: 4, heart: 4, star: 4, swirl: 4 },
  whiskers: { wide: 4, wavy: 4, bent: 4, single: 4, bushy: 4, moustache: 4, walrus: 4 },
  lashes: { winged: 4, curled: 4, full: 4, lower: 4, doll: 4 },
  brows: { thick: 4, bushy: 4, arched: 4, worried: 4, cross: 4, raised: 4, notched: 4, wavy: 4 },
  mouth: { fangs: 2, grin: 2, underbite: 2, blep: 2, wobbly: 2, pout: 2 },
  hat: { tiara: 2, bucket: 3, headphones: 3, earmuffs: 3, chef: 3 },
  clothes: { pinafore: 3, hoodie: 3, pyjamas: 3, vest: 3, robe: 3, dragon: 3, sailor: 3, coat: 3 },
};
const PARTS_SINCE: Partial<Record<keyof Look, number>> = {
  face: 3,
  faceColor: 3,
  back: 3,
  backColor: 3,
  backPattern: 3,
  backMark: 3,
};
/** Until then, every color had a name. */
const OWN_COLORS_SINCE = 4;
const isKnown = (part: keyof Look, value: string, version: number) =>
  Math.max(
    isOwnColor(value) ? OWN_COLORS_SINCE : FIRST_LOOKS,
    PARTS_SINCE[part] ?? FIRST_LOOKS,
    (SINCE[part] as Record<string, number> | undefined)?.[value] ?? FIRST_LOOKS,
  ) <= version;

/** What a game that only knows the looks of that `version` makes of one, which is what it saves again: see `knownLook`. */
export const lookAt = (version: number, look: Look): Look =>
  knownLook(
    Object.fromEntries(PARTS.map((part) => [part, isKnown(part, look[part], version) ? look[part] : undefined])),
  );

/** What the fur of an animal looks like, which says whether it's still the same one in something else. */
const FUR = ['species', 'coat', 'pattern', 'mark'] as const;
/** The look that such a game sent, with what it couldn't know of the one from before if that's the same character. */
export function withUnknown(version: number, before: Look, sent: Look): Look {
  const seen = lookAt(version, before);
  if (FUR.some((part) => seen[part] !== sent[part])) return sent;
  return Object.fromEntries(
    PARTS.map((part) => [part, seen[part] !== before[part] && sent[part] === seen[part] ? before[part] : sent[part]]),
  ) as unknown as Look;
}

/** Whether two cats look just the same. */
export const sameLook = (a: Look, b: Look) => PARTS.every((part) => a[part] === b[part]);

/** What each animal has in colors of its own. Every part, or it would keep that of the animal the player was before. */
type Fur = Pick<Look, 'coat' | 'pattern' | 'mark' | 'nose' | 'beans'>;

/** The fur most of them have, until the player picks something else. */
export const SPECIES_COATS: Record<Species, Fur> = {
  cat: { coat: 'ginger', pattern: 'tabby', mark: 'cinnamon', nose: 'coral', beans: 'coral' },
  fox: { coat: 'ginger', pattern: 'mittens', mark: 'midnight', nose: 'ink', beans: 'mauve' },
  bunny: { coat: 'cream', pattern: 'plain', mark: 'cinnamon', nose: 'pink', beans: 'pink' },
  bear: { coat: 'cocoa', pattern: 'plain', mark: 'midnight', nose: 'ink', beans: 'mauve' },
  redPanda: { coat: 'cinnamon', pattern: 'mittens', mark: 'midnight', nose: 'ink', beans: 'mauve' },
  raccoon: { coat: 'smoke', pattern: 'mittens', mark: 'midnight', nose: 'ink', beans: 'mauve' },
  monkey: { coat: 'cocoa', pattern: 'plain', mark: 'cream', nose: 'cocoa', beans: 'pink' },
  dog: { coat: 'honey', pattern: 'plain', mark: 'cinnamon', nose: 'ink', beans: 'mauve' },
  mouse: { coat: 'smoke', pattern: 'plain', mark: 'slate', nose: 'pink', beans: 'pink' },
  otter: { coat: 'cocoa', pattern: 'plain', mark: 'midnight', nose: 'ink', beans: 'mauve' },
  deer: { coat: 'cinnamon', pattern: 'plain', mark: 'cocoa', nose: 'ink', beans: 'pink' },
  sheep: { coat: 'snow', pattern: 'plain', mark: 'midnight', nose: 'pink', beans: 'pink' },
  axolotl: { coat: 'rose', pattern: 'plain', mark: 'cinnamon', nose: 'pink', beans: 'coral' },
};

/** What each hat looks best in, until the player picks something else. */
export const HAT_COLORS: Record<Hat, Partial<Look>> = {
  none: {},
  beanie: { hatColor: 'pumpkin', hatPattern: 'plain', hatMark: 'chalk' },
  santa: { hatColor: 'cherry', hatPattern: 'plain', hatMark: 'chalk' },
  straw: { hatColor: 'cherry', hatPattern: 'plain', hatMark: 'chalk' },
  flowers: { hatColor: 'petal', hatPattern: 'plain', hatMark: 'chalk' },
  frog: { hatColor: 'pine', hatPattern: 'plain', hatMark: 'chalk' },
  mushroom: { hatColor: 'cherry', hatPattern: 'plain', hatMark: 'chalk' },
  party: { hatColor: 'lagoon', hatPattern: 'plain', hatMark: 'sun' },
  crown: { hatColor: 'sun', hatPattern: 'plain', hatMark: 'cherry' },
  witch: { hatColor: 'plum', hatPattern: 'plain', hatMark: 'coal' },
  antennae: { hatColor: 'coal', hatPattern: 'plain', hatMark: 'sun' },
  sprout: { hatColor: 'pine', hatPattern: 'plain', hatMark: 'chalk' },
  ribbon: { hatColor: 'petal', hatPattern: 'plain', hatMark: 'cherry' },
  tiara: { hatColor: 'sun', hatPattern: 'plain', hatMark: 'petal' },
  bucket: { hatColor: 'sun', hatPattern: 'plain', hatMark: 'chalk' },
  headphones: { hatColor: 'lagoon', hatPattern: 'plain', hatMark: 'chalk' },
  earmuffs: { hatColor: 'cherry', hatPattern: 'plain', hatMark: 'chalk' },
  chef: { hatColor: 'chalk', hatPattern: 'plain', hatMark: 'chalk' },
};
export const GLASSES_COLORS: Record<Glasses, Partial<Look>> = {
  none: {},
  round: { glassesColor: 'coal' },
  square: { glassesColor: 'cherry' },
  hearts: { glassesColor: 'petal' },
  stars: { glassesColor: 'sun' },
  shades: { glassesColor: 'coal' },
};
export const FACE_COLORS: Record<FaceWear, Partial<Look>> = {
  none: {},
  sleepmask: { faceColor: 'lagoon' },
  foxmask: { faceColor: 'cherry' },
  eyepatch: { faceColor: 'coal' },
  snorkel: { faceColor: 'lagoon' },
  plaster: { faceColor: 'petal' },
  blossom: { faceColor: 'petal' },
  bandit: { faceColor: 'cherry' },
};
export const CLOTHES_COLORS: Record<Clothes, Partial<Look>> = {
  none: {},
  shirt: { clothesColor: 'lagoon', clothesPattern: 'stripes', clothesMark: 'chalk' },
  sweater: { clothesColor: 'cherry', clothesPattern: 'stripes', clothesMark: 'chalk' },
  raincoat: { clothesColor: 'sun', clothesPattern: 'plain', clothesMark: 'chalk' },
  overalls: { clothesColor: 'denim', clothesPattern: 'plain', clothesMark: 'chalk' },
  pinafore: { clothesColor: 'petal', clothesPattern: 'plain', clothesMark: 'chalk' },
  hoodie: { clothesColor: 'plum', clothesPattern: 'plain', clothesMark: 'chalk' },
  pyjamas: { clothesColor: 'lagoon', clothesPattern: 'dots', clothesMark: 'chalk' },
  vest: { clothesColor: 'pumpkin', clothesPattern: 'plain', clothesMark: 'chalk' },
  robe: { clothesColor: 'denim', clothesPattern: 'dots', clothesMark: 'cherry' },
  dragon: { clothesColor: 'pine', clothesPattern: 'plain', clothesMark: 'sun' },
  sailor: { clothesColor: 'chalk', clothesPattern: 'plain', clothesMark: 'denim' },
  coat: { clothesColor: 'cherry', clothesPattern: 'plain', clothesMark: 'chalk' },
};
export const BACK_COLORS: Record<BackWear, Partial<Look>> = {
  none: {},
  backpack: { backColor: 'pine', backPattern: 'plain', backMark: 'sun' },
  wings: { backColor: 'petal', backPattern: 'plain', backMark: 'chalk' },
  cape: { backColor: 'cherry', backPattern: 'plain', backMark: 'sun' },
};

/** Reads a look that may have been saved before there was all of this to pick, as the cat it was. */
export function parseSavedLook(value: unknown): Look | null {
  if (typeof value !== 'object' || value === null) return null;
  const { neckColor, nose, eyes, cheeks, floatie } = value as Record<string, unknown>;
  // They used to be one of the cheeks, together with blush
  const hadWhiskers = cheeks === 'whiskers';
  return parseLook({
    species: 'cat',
    otherEye: eyes,
    eyeShape: 'round',
    lashes: 'none',
    brows: 'none',
    mouth: 'cat',
    blush: 'pink',
    whiskers: hadWhiskers ? 'short' : 'none',
    // The same as the nose, until there was a choice
    beans: nose,
    neckMark: neckColor === 'chalk' ? 'coal' : 'chalk',
    hat: 'none',
    ...HAT_COLORS.beanie,
    clothes: 'none',
    ...CLOTHES_COLORS.raincoat,
    // It used to have the color of what they wear around the neck
    floatie: neckColor,
    light: 'lantern',
    lightColor: floatie ?? neckColor,
    ...value,
    cheeks: hadWhiskers ? 'blush' : cheeks,
  });
}

/** What there's no room for next to something on the face: whatever covers the eyes goes without glasses, and brims are in the way. */
const NO_ROOM: Partial<Record<FaceWear, { glasses?: true; hats?: readonly Hat[] }>> = {
  eyepatch: { glasses: true },
  snorkel: { glasses: true, hats: ['straw', 'mushroom', 'witch', 'bucket', 'headphones', 'earmuffs'] },
  bandit: { glasses: true },
  foxmask: { hats: ['straw', 'mushroom', 'witch', 'bucket'] },
};
/** Takes off what a look has no room for, but keeps what was just put on: that of `kept`. */
export function fitting(look: Look, kept: 'face' | 'glasses' | 'hat' = 'face'): Look {
  const { glasses, hats = [] } = NO_ROOM[look.face] ?? {};
  const noGlasses = glasses === true && look.glasses !== 'none';
  const noHat = hats.includes(look.hat);
  if ((noGlasses && kept === 'glasses') || (noHat && kept === 'hat')) return { ...look, face: 'none' };
  return { ...look, ...(noGlasses && { glasses: 'none' }), ...(noHat && { hat: 'none' }) };
}

const ALL_COATS: readonly Coat[] = [...COATS, ...MORE_COATS];
const ALL_EYES: readonly Eyes[] = [...EYES, ...MORE_EYES];
const ALL_NOSES: readonly Nose[] = [...NOSES, ...MORE_NOSES];
const ALL_BLUSHES: readonly Blush[] = [...BLUSHES, ...MORE_BLUSHES];
const ALL_CLOTHS: readonly Cloth[] = [...CLOTHS, ...MORE_CLOTHS];
/** A surprise, with a pattern that can be told from the coat. */
export function randomLook(random: () => number = Math.random): Look {
  const pick = <T>(options: readonly T[]) => options[Math.floor(random() * options.length)] as T;
  const coat = pick(ALL_COATS);
  /** A color for fabric, and another one for what's on it. */
  const dyes = () => {
    const color = pick(ALL_CLOTHS);
    return { color, print: pick(CLOTH_PATTERNS), mark: pick(ALL_CLOTHS.filter((other) => other !== color)) };
  };
  const [neck, hat, clothes, back] = [dyes(), dyes(), dyes(), dyes()];
  // Not everyone wears something, or nobody's ears and pattern would show
  const hatKind = random() < 0.4 ? 'none' : pick(HATS);
  const clothesKind = random() < 0.4 ? 'none' : pick(CLOTHES);
  const eyes = pick(ALL_EYES);
  const glasses = random() < 0.75 ? 'none' : pick(GLASSES);
  const face = random() < 0.8 ? 'none' : pick(FACES);
  const backKind = random() < 0.8 ? 'none' : pick(BACKS);
  return fitting({
    species: pick(SPECIES),
    coat,
    pattern: pick(PATTERNS),
    mark: pick(ALL_COATS.filter((color) => color !== coat)),
    eyes,
    // As rare as it is special
    otherEye: random() < 0.1 ? pick(ALL_EYES) : eyes,
    eyeShape: pick(EYE_SHAPES),
    lashes: pick(LASHES),
    brows: random() < 0.6 ? 'none' : pick(BROWS),
    nose: pick(ALL_NOSES),
    mouth: pick(MOUTHS),
    beans: pick(ALL_NOSES),
    cheeks: pick(CHEEKS),
    blush: pick(ALL_BLUSHES),
    whiskers: pick(WHISKERS),
    neck: pick(NECKWEAR),
    neckColor: neck.color,
    neckPattern: neck.print,
    neckMark: neck.mark,
    hat: hatKind,
    hatColor: hat.color,
    hatPattern: hat.print,
    hatMark: hat.mark,
    // Every other one as it looks best
    ...(random() < 0.5 && HAT_COLORS[hatKind]),
    glasses,
    glassesColor: pick(ALL_CLOTHS),
    ...(random() < 0.5 && GLASSES_COLORS[glasses]),
    face,
    faceColor: pick(ALL_CLOTHS),
    ...(random() < 0.5 && FACE_COLORS[face]),
    clothes: clothesKind,
    clothesColor: clothes.color,
    clothesPattern: clothes.print,
    clothesMark: clothes.mark,
    ...(random() < 0.5 && CLOTHES_COLORS[clothesKind]),
    back: backKind,
    backColor: back.color,
    backPattern: back.print,
    backMark: back.mark,
    ...(random() < 0.5 && BACK_COLORS[backKind]),
    floatie: pick(ALL_CLOTHS),
    light: pick(LIGHTS),
    lightColor: pick(ALL_CLOTHS),
  });
}

/** The emotes there are to pick from. */
export const EMOTES = [
  'wave',
  'bow',
  'yes',
  'no',
  'shrug',
  'kiss',
  'cheer',
  'laugh',
  'love',
  'shy',
  'gasp',
  'cry',
  'grumpy',
  'dance',
  'sit',
  'lie',
  'sleep',
  'stretch',
] as const;
/** On the belly, the left side, the back and the right side: the order in which a cat rolls over. */
export const LYING = ['lie', 'lieLeft', 'lieBack', 'lieRight'] as const;
export type Lying = (typeof LYING)[number] | 'sleep';
export type PickedEmote = (typeof EMOTES)[number];
/** What takes two: a pat on the head, and a hug, which one offers with open arms and the other accepts. */
export const TOUCHES = ['pat', 'hug'] as const;
export type Touch = (typeof TOUCHES)[number];
export type Emote = PickedEmote | Lying | 'openArms' | Touch;

/** How long an emote plays, in seconds. The ones without a time go on until the player moves. */
export const EMOTE_SECONDS: Record<Emote, number | null> = {
  wave: 2.2,
  bow: 2.2,
  yes: 1.7,
  no: 1.9,
  shrug: 1.8,
  kiss: 2.2,
  cheer: 2.2,
  laugh: 2.4,
  love: 2.8,
  shy: 2.8,
  gasp: 1.9,
  cry: 3.2,
  grumpy: 2.6,
  dance: null,
  sit: null,
  lie: null,
  lieLeft: null,
  lieBack: null,
  lieRight: null,
  sleep: null,
  stretch: 2.8,
  openArms: null,
  pat: 3,
  hug: 4.2,
};

export const isEmote = (value: unknown): value is Emote =>
  typeof value === 'string' && Object.hasOwn(EMOTE_SECONDS, value);

export const isLying = (emote: Emote | null): emote is Lying =>
  emote === 'sleep' || (LYING as readonly unknown[]).includes(emote);

export const isTouch = (emote: unknown): emote is Touch => (TOUCHES as readonly unknown[]).includes(emote);

/** Whether an emote goes on until the player ends it. */
export const isLasting = (emote: Emote | null) => emote !== null && EMOTE_SECONDS[emote] === null;

/** What a cat does when it's asked to lie down: whoever already lies rolls over, or wakes up. */
export function lieDown(current: Emote | null): Lying {
  return LYING[((LYING as readonly unknown[]).indexOf(current) + 1) % LYING.length] ?? 'lie';
}
