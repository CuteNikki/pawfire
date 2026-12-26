/** The four that nature knows. */
const NATURES = ['spring', 'summer', 'fall', 'winter'] as const;
export type Nature = (typeof NATURES)[number];

/** Times of the year with decorations, in the order they come in, and what nature is like meanwhile. */
const HOLIDAYS = {
  valentines: 'winter',
  halloween: 'fall',
  christmas: 'winter',
  newyear: 'winter',
} as const satisfies Record<string, Nature>;
type Holiday = keyof typeof HOLIDAYS;
const isHoliday = (season: string): season is Holiday => Object.hasOwn(HOLIDAYS, season);

/** What time of the year it can be at a camp. */
export type Season = Nature | Holiday;
export const SEASONS: readonly Season[] = [...NATURES, ...(Object.keys(HOLIDAYS) as Holiday[])];
export const isSeason = (value: unknown): value is Season => SEASONS.includes(value as Season);
export const natureOf = (season: Season): Nature => (isHoliday(season) ? HOLIDAYS[season] : season);

/** The season at a camp, the same for everyone there. */
export interface CampSeason {
  season: Season;
  /** Whether another one comes after it, or it stays what it is. */
  moves: boolean;
  /** How many of the camp's days it has, or null to follow the calendar. */
  days: number | null;
}

export const seasonAfter = (season: Season): Season =>
  NATURES[(NATURES.indexOf(natureOf(season)) + 1) % NATURES.length] ?? 'spring';

/** What is celebrated on a day of the year. */
function holidayOn(month: number, day: number): Holiday | null {
  if (month === 2 && day >= 13 && day <= 15) return 'valentines';
  if (month === 10) return 'halloween';
  if ((month === 12 && day === 31) || (month === 1 && day === 1)) return 'newyear';
  // Until Epiphany
  if (month === 12 || (month === 1 && day <= 6)) return 'christmas';
  return null;
}

/** The season on a day of the real year. Each lasts three months, and winter begins in December. */
export function seasonOn(date: Date): Season {
  const month = date.getMonth() + 1;
  return holidayOn(month, date.getDate()) ?? NATURES[Math.floor(((month + 9) % 12) / 3)] ?? 'winter';
}
