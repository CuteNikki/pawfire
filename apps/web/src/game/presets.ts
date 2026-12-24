import type { Look } from '@campfire/shared';

/** What most of them have in common. */
const BASE: Look = {
  coat: 'snow',
  pattern: 'plain',
  mark: 'snow',
  eyes: 'leaf',
  nose: 'pink',
  beans: 'pink',
  cheeks: 'blush',
  neck: 'collar',
  neckColor: 'cherry',
  neckPattern: 'plain',
  neckMark: 'chalk',
  hat: 'none',
  hatColor: 'pumpkin',
  hatPattern: 'plain',
  hatMark: 'chalk',
  clothes: 'none',
  clothesColor: 'sun',
  clothesPattern: 'plain',
  clothesMark: 'chalk',
  floatie: 'cherry',
};

/** Characters to start from. */
export const PRESETS: { name: string; look: Look }[] = [
  {
    name: 'Rose',
    look: {
      ...BASE,
      coat: 'rose',
      pattern: 'socks',
      eyes: 'sea',
      cheeks: 'whiskers',
      neckColor: 'petal',
      neckPattern: 'dots',
      floatie: 'petal',
    },
  },
  {
    name: 'Tuxedo',
    look: { ...BASE, coat: 'midnight', pattern: 'socks', neck: 'bow', floatie: 'coal' },
  },
  {
    name: 'Ginger',
    look: {
      ...BASE,
      coat: 'ginger',
      pattern: 'tabby',
      mark: 'cinnamon',
      eyes: 'amber',
      nose: 'coral',
      beans: 'coral',
      cheeks: 'whiskers',
      neck: 'bandana',
      neckColor: 'pine',
      floatie: 'pine',
    },
  },
  {
    name: 'Calico',
    look: { ...BASE, coat: 'cream', pattern: 'patches', mark: 'cocoa', neckColor: 'lagoon', floatie: 'lagoon' },
  },
  {
    name: 'Siamese',
    look: {
      ...BASE,
      coat: 'cream',
      pattern: 'points',
      mark: 'cocoa',
      eyes: 'sea',
      nose: 'cocoa',
      beans: 'mauve',
      cheeks: 'none',
      neckColor: 'denim',
      floatie: 'denim',
    },
  },
  {
    name: 'Black cat',
    look: {
      ...BASE,
      coat: 'midnight',
      // All over, without the light muzzle and belly
      pattern: 'points',
      mark: 'midnight',
      eyes: 'amber',
      nose: 'ink',
      beans: 'mauve',
      cheeks: 'none',
      neckColor: 'plum',
      floatie: 'plum',
    },
  },
  {
    name: 'Tabby',
    look: {
      ...BASE,
      coat: 'smoke',
      pattern: 'tabby',
      mark: 'slate',
      cheeks: 'whiskers',
      neck: 'scarf',
      neckColor: 'sun',
      floatie: 'sun',
    },
  },
  {
    name: 'Froggy',
    look: {
      ...BASE,
      coat: 'honey',
      pattern: 'socks',
      neck: 'none',
      hat: 'frog',
      hatColor: 'pine',
      clothes: 'raincoat',
      floatie: 'pine',
    },
  },
];
