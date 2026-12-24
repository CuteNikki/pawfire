/** What time of the year it can be at a camp. Christmas is a winter with decorations. */
export const SEASONS = ['spring', 'summer', 'fall', 'winter', 'christmas'] as const;
export type Season = (typeof SEASONS)[number];
export const isSeason = (value: unknown): value is Season => SEASONS.includes(value as Season);

/** The four that nature knows. */
export type Nature = Exclude<Season, 'christmas'>;
export const natureOf = (season: Season): Nature => (season === 'christmas' ? 'winter' : season);

/** The season at a camp, the same for everyone there. */
export interface CampSeason {
  season: Season;
  /** Whether another one comes after it, or it stays what it is. */
  moves: boolean;
  /** How many of the camp's days it has, or null to follow the calendar. */
  days: number | null;
}

const YEAR = ['spring', 'summer', 'fall', 'winter'] as const satisfies Nature[];
export const seasonAfter = (season: Season): Season =>
  YEAR[(YEAR.indexOf(natureOf(season)) + 1) % YEAR.length] ?? 'spring';

/** When each begins, as month and day, in the order they come in. */
const STARTS: readonly [month: number, day: number, season: Season][] = [
  [1, 1, 'christmas'],
  [1, 7, 'winter'],
  [3, 1, 'spring'],
  [6, 1, 'summer'],
  [9, 1, 'fall'],
  [12, 1, 'christmas'],
];

/** The season on a day of the real year. */
export function seasonOn(date: Date): Season {
  const today = (date.getMonth() + 1) * 100 + date.getDate();
  return STARTS.findLast(([month, day]) => month * 100 + day <= today)?.[2] ?? 'winter';
}
