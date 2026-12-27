import type { IslandSize, Tag } from '@campfire/shared';

export const TAG_NAMES: Record<Tag, string> = {
  chill: 'Chill',
  newcomers: 'Newcomers',
  talkative: 'Talkative',
  quiet: 'Quiet',
  fishing: 'Fishing',
  roleplay: 'Roleplay',
};

export const ISLAND_NAMES: Record<IslandSize, string> = {
  small: 'Small',
  medium: 'Medium',
  large: 'Large',
  huge: 'Huge',
};
