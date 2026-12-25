export const SEASONS = ['spring', 'summer', 'fall', 'winter'] as const;
export type Season = (typeof SEASONS)[number];

export const SEASON_NAMES: Record<Season, string> = {
  spring: 'Spring',
  summer: 'Summer',
  fall: 'Fall',
  winter: 'Winter',
};

/** Each lasts three months, and winter begins in December. */
const ORDER = ['winter', 'spring', 'summer', 'fall'] as const;

export const seasonOf = (date: Date): Season => ORDER[Math.floor(((date.getMonth() + 1) % 12) / 3)] ?? 'summer';
