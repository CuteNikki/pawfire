import type {
  Blush,
  Brows,
  Cheeks,
  Cloth,
  Clothes,
  ClothPattern,
  Coat,
  Eyes,
  EyeShape,
  Glasses,
  Hat,
  Lashes,
  Light,
  Mouth,
  Neckwear,
  Nose,
  Pattern,
  Species,
  Whiskers,
} from '@campfire/shared';

interface Paint {
  name: string;
  color: string;
}

export const COAT_PAINTS: Record<Coat, Paint> = {
  snow: { name: 'Snow', color: '#fbf6ee' },
  cream: { name: 'Cream', color: '#f3dcb8' },
  honey: { name: 'Honey', color: '#e5b36c' },
  ginger: { name: 'Ginger', color: '#ea8f48' },
  rose: { name: 'Rose', color: '#eeb0b4' },
  cinnamon: { name: 'Cinnamon', color: '#b8693f' },
  cocoa: { name: 'Cocoa', color: '#7b5142' },
  smoke: { name: 'Smoke', color: '#a9adb8' },
  slate: { name: 'Slate', color: '#6b7183' },
  midnight: { name: 'Midnight', color: '#413d50' },
};

export const EYE_PAINTS: Record<Eyes, Paint> = {
  ink: { name: 'Ink', color: '#4a3540' },
  amber: { name: 'Amber', color: '#d98a2b' },
  leaf: { name: 'Leaf', color: '#6a9f45' },
  sea: { name: 'Sea', color: '#3f8fc4' },
  violet: { name: 'Violet', color: '#8d6bc9' },
  berry: { name: 'Berry', color: '#c4517a' },
};

export const NOSE_PAINTS: Record<Nose, Paint> = {
  pink: { name: 'Pink', color: '#e58a94' },
  coral: { name: 'Coral', color: '#d9635c' },
  mauve: { name: 'Mauve', color: '#a8708c' },
  cocoa: { name: 'Cocoa', color: '#7a4a3c' },
  ink: { name: 'Ink', color: '#3a2a33' },
};

export const CLOTH_PAINTS: Record<Cloth, Paint> = {
  cherry: { name: 'Cherry', color: '#d14b4b' },
  pumpkin: { name: 'Pumpkin', color: '#e8833a' },
  sun: { name: 'Sun', color: '#f2c14e' },
  pine: { name: 'Pine', color: '#4f8a5b' },
  lagoon: { name: 'Lagoon', color: '#4aa3a0' },
  denim: { name: 'Denim', color: '#4d75b3' },
  plum: { name: 'Plum', color: '#8a5a9e' },
  petal: { name: 'Petal', color: '#ee9dae' },
  chalk: { name: 'Chalk', color: '#f5efe4' },
  coal: { name: 'Coal', color: '#46414b' },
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

export const BLUSH_PAINTS: Record<Blush, Paint> = {
  pink: { name: 'Pink', color: '#f0696e' },
  peach: { name: 'Peach', color: '#f58a4e' },
  berry: { name: 'Berry', color: '#d14b86' },
  lilac: { name: 'Lilac', color: '#a06fd0' },
};

export const WHISKER_NAMES: Record<Whiskers, string> = {
  none: 'None',
  short: 'Short',
  long: 'Long',
  curly: 'Curly',
  droopy: 'Droopy',
  dots: 'Dots',
};

export const EYE_SHAPE_NAMES: Record<EyeShape, string> = {
  round: 'Round',
  almond: 'Almond',
  dreamy: 'Dreamy',
  button: 'Button',
  slit: 'Kitty',
  sparkly: 'Sparkly',
};

export const LASH_NAMES: Record<Lashes, string> = { none: 'None', short: 'Short', long: 'Long' };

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
