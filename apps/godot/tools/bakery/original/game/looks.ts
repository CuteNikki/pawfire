import {
  BLUSH_COLORS,
  CLOTH_COLORS,
  COAT_COLORS,
  EYE_COLORS,
  isOwnColor,
  NOSE_COLORS,
  type BLUSHES,
  type Brows,
  type Cheeks,
  type Clothes,
  type ClothPattern,
  type CLOTHS,
  type COATS,
  type EYES,
  type EyeShape,
  type Glasses,
  type Hat,
  type Lashes,
  type Light,
  type Mouth,
  type Neckwear,
  type NOSES,
  type OwnColor,
  type Pattern,
  type Species,
  type Whiskers,
} from '@campfire/shared';

interface Paint {
  name: string;
  color: OwnColor;
}
type Paints<Name extends string> = Record<Name, Paint>;

/** The color itself, for one with a name or any other. */
export const colorOf = <Name extends string>(paints: Paints<Name>, value: Name | OwnColor): OwnColor =>
  isOwnColor(value) ? value : paints[value as Name].color;

export const COAT_PAINTS: Paints<(typeof COATS)[number]> = {
  snow: { name: 'Snow', color: COAT_COLORS.snow },
  cream: { name: 'Cream', color: COAT_COLORS.cream },
  honey: { name: 'Honey', color: COAT_COLORS.honey },
  ginger: { name: 'Ginger', color: COAT_COLORS.ginger },
  rose: { name: 'Rose', color: COAT_COLORS.rose },
  cinnamon: { name: 'Cinnamon', color: COAT_COLORS.cinnamon },
  cocoa: { name: 'Cocoa', color: COAT_COLORS.cocoa },
  smoke: { name: 'Smoke', color: COAT_COLORS.smoke },
  slate: { name: 'Slate', color: COAT_COLORS.slate },
  midnight: { name: 'Midnight', color: COAT_COLORS.midnight },
};

export const EYE_PAINTS: Paints<(typeof EYES)[number]> = {
  ink: { name: 'Ink', color: EYE_COLORS.ink },
  amber: { name: 'Amber', color: EYE_COLORS.amber },
  leaf: { name: 'Leaf', color: EYE_COLORS.leaf },
  sea: { name: 'Sea', color: EYE_COLORS.sea },
  violet: { name: 'Violet', color: EYE_COLORS.violet },
  berry: { name: 'Berry', color: EYE_COLORS.berry },
};

export const NOSE_PAINTS: Paints<(typeof NOSES)[number]> = {
  pink: { name: 'Pink', color: NOSE_COLORS.pink },
  coral: { name: 'Coral', color: NOSE_COLORS.coral },
  mauve: { name: 'Mauve', color: NOSE_COLORS.mauve },
  cocoa: { name: 'Cocoa', color: NOSE_COLORS.cocoa },
  ink: { name: 'Ink', color: NOSE_COLORS.ink },
};

export const CLOTH_PAINTS: Paints<(typeof CLOTHS)[number]> = {
  cherry: { name: 'Cherry', color: CLOTH_COLORS.cherry },
  pumpkin: { name: 'Pumpkin', color: CLOTH_COLORS.pumpkin },
  sun: { name: 'Sun', color: CLOTH_COLORS.sun },
  pine: { name: 'Pine', color: CLOTH_COLORS.pine },
  lagoon: { name: 'Lagoon', color: CLOTH_COLORS.lagoon },
  denim: { name: 'Denim', color: CLOTH_COLORS.denim },
  plum: { name: 'Plum', color: CLOTH_COLORS.plum },
  petal: { name: 'Petal', color: CLOTH_COLORS.petal },
  chalk: { name: 'Chalk', color: CLOTH_COLORS.chalk },
  coal: { name: 'Coal', color: CLOTH_COLORS.coal },
};

export const LIGHT_NAMES: Record<Light, string> = { lantern: 'Lantern', torch: 'Torch' };

export const SPECIES_NAMES: Record<Species, string> = {
  cat: 'Cat',
  dog: 'Dog',
  fox: 'Fox',
  bunny: 'Bunny',
  bear: 'Bear',
  redPanda: 'Red panda',
  raccoon: 'Raccoon',
  monkey: 'Monkey',
  mouse: 'Mouse',
  otter: 'Otter',
  deer: 'Deer',
  sheep: 'Sheep',
  axolotl: 'Axolotl',
};

export const PATTERN_NAMES: Record<Pattern, string> = {
  plain: 'Plain',
  socks: 'Socks',
  tabby: 'Tabby',
  flame: 'Flame',
  patches: 'Patches',
  points: 'Points',
  mittens: 'Mittens',
  mask: 'Mask',
};

export const CHEEK_NAMES: Record<Cheeks, string> = {
  none: 'None',
  blush: 'Blush',
  rosy: 'Rosy',
  freckles: 'Freckles',
  hearts: 'Hearts',
  lines: 'Lines',
};

export const BLUSH_PAINTS: Paints<(typeof BLUSHES)[number]> = {
  pink: { name: 'Pink', color: BLUSH_COLORS.pink },
  peach: { name: 'Peach', color: BLUSH_COLORS.peach },
  berry: { name: 'Berry', color: BLUSH_COLORS.berry },
  lilac: { name: 'Lilac', color: BLUSH_COLORS.lilac },
};

export const WHISKER_NAMES: Record<Whiskers, string> = {
  none: 'None',
  short: 'Short',
  long: 'Long',
  curly: 'Curly',
  droopy: 'Droopy',
  dots: 'Dots',
  wide: 'Wide',
  wavy: 'Wavy',
  bent: 'Bent',
  single: 'Single',
  bushy: 'Bushy',
  moustache: 'Moustache',
  walrus: 'Walrus',
};

export const EYE_SHAPE_NAMES: Record<EyeShape, string> = {
  round: 'Round',
  almond: 'Almond',
  dreamy: 'Dreamy',
  button: 'Button',
  slit: 'Kitty',
  sparkly: 'Sparkly',
  shiny: 'Shiny',
  tilted: 'Tilted',
  droopy: 'Droopy',
  tired: 'Tired',
  fierce: 'Fierce',
  cartoon: 'Cartoon',
  tiny: 'Tiny',
  heart: 'Hearts',
  star: 'Stars',
  swirl: 'Dizzy',
};

export const LASH_NAMES: Record<Lashes, string> = {
  none: 'None',
  short: 'Short',
  long: 'Long',
  winged: 'Winged',
  curled: 'Curled',
  full: 'Full',
  lower: 'Lower',
  doll: 'Doll',
};

export const BROW_NAMES: Record<Brows, string> = {
  none: 'None',
  dots: 'Dots',
  lines: 'Lines',
  thick: 'Thick',
  bushy: 'Bushy',
  arched: 'Arched',
  worried: 'Worried',
  cross: 'Stern',
  raised: 'Raised',
  notched: 'Notched',
  wavy: 'Wavy',
};

export const MOUTH_NAMES: Record<Mouth, string> = {
  cat: 'Cat',
  smile: 'Smile',
  fang: 'Fang',
  smirk: 'Smirk',
  tiny: 'Tiny',
  tongue: 'Tongue',
  fangs: 'Fangs',
  grin: 'Grin',
  underbite: 'Underbite',
  blep: 'Blep',
  wobbly: 'Wobbly',
  pout: 'Pout',
};

export const NECK_NAMES: Record<Neckwear, string> = {
  none: 'None',
  collar: 'Collar',
  bandana: 'Bandana',
  scarf: 'Scarf',
  bow: 'Bow tie',
};

export const HAT_NAMES: Record<Hat, string> = {
  none: 'None',
  beanie: 'Beanie',
  santa: 'Santa hat',
  straw: 'Straw hat',
  flowers: 'Flowers',
  frog: 'Frog',
  mushroom: 'Mushroom',
  party: 'Party hat',
  crown: 'Crown',
  witch: 'Witch hat',
  antennae: 'Antennae',
  sprout: 'Sprout',
  ribbon: 'Hair bow',
  tiara: 'Tiara',
  bucket: 'Bucket hat',
  headphones: 'Headphones',
  earmuffs: 'Earmuffs',
  chef: "Chef's hat",
};
/** Those with fabric to print on. */
export const PRINTED_HATS: readonly Hat[] = ['beanie', 'frog', 'bucket'];

export const GLASSES_NAMES: Record<Glasses, string> = {
  none: 'None',
  round: 'Round',
  square: 'Square',
  hearts: 'Hearts',
  stars: 'Stars',
  shades: 'Shades',
};

export const CLOTHES_NAMES: Record<Clothes, string> = {
  none: 'None',
  shirt: 'T-shirt',
  sweater: 'Sweater',
  raincoat: 'Raincoat',
  overalls: 'Overalls',
  pinafore: 'Dress',
  hoodie: 'Hoodie',
  pyjamas: 'Pajamas',
  vest: 'Puffer vest',
  robe: 'Festival robe',
  dragon: 'Dragon onesie',
  sailor: 'Sailor top',
  coat: 'Winter coat',
};

/** Those with something in the color of the print, whatever is printed on them. */
export const MARKED: readonly (Hat | Clothes)[] = [
  'beanie',
  'santa',
  'flowers',
  'mushroom',
  'party',
  'crown',
  'witch',
  'antennae',
  'ribbon',
  'tiara',
  'shirt',
  'raincoat',
  'overalls',
  'bucket',
  'headphones',
  'earmuffs',
  'pinafore',
  'hoodie',
  'pyjamas',
  'vest',
  'robe',
  'dragon',
  'sailor',
  'coat',
];

export const CLOTH_PATTERN_NAMES: Record<ClothPattern, string> = {
  plain: 'Plain',
  stripes: 'Stripes',
  dots: 'Dots',
};
