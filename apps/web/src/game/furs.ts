import type { Fur } from '@campfire/shared';

export interface FurColors {
  name: string;
  coat: string;
  /** Muzzle, belly, paws and the tip of the tail. */
  light: string;
  /** The flame on the forehead and the back of the ears. */
  mark: string;
  scarf: string;
}

export const FUR_COLORS: Record<Fur, FurColors> = {
  ginger: { name: 'Ginger', coat: '#ee9a55', light: '#fff1dc', mark: '#c9622f', scarf: '#3f8f86' },
  cream: { name: 'Cream', coat: '#f7e3c4', light: '#fffaf0', mark: '#dba56f', scarf: '#d8605f' },
  smoke: { name: 'Smoke', coat: '#98a2b3', light: '#edf0f5', mark: '#667187', scarf: '#e8b04a' },
  cocoa: { name: 'Cocoa', coat: '#8b5e4a', light: '#f0d9c2', mark: '#5b3930', scarf: '#7fb069' },
  midnight: { name: 'Midnight', coat: '#474660', light: '#d9d7ea', mark: '#f0a24b', scarf: '#c65b7c' },
  rose: { name: 'Rose', coat: '#eeb0b4', light: '#fff2f0', mark: '#cf7384', scarf: '#5b7fbe' },
};
