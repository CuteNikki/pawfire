import type { CampSeason } from '../sky/season';
import { dayLength, type CampTime } from '../sky/time';
import { AURORAS, isAuroras, type Auroras, type CampWeather } from '../sky/weather';

/** How a camp goes on by itself, and how fast. */
export interface Rules {
  timeCycle: boolean;
  /** How long a day and a night take together, in minutes. */
  dayMinutes: number;
  weatherCycle: boolean;
  /** How long the weather stays the same before it may change, in minutes. */
  weatherMinutes: number;
  seasonCycle: boolean;
  /** How many of the camp's days a season has, or null to follow the calendar. */
  seasonDays: number | null;
  auroras: Auroras;
}
export type RuleName = keyof Rules;
export type RuleChange = { [Name in RuleName]: { rule: Name; value: Rules[Name] } }[RuleName];

/** The least and the most that can be set for those with a number. A day can be as long as a real one. */
export const LIMITS = {
  dayMinutes: [1, 24 * 60],
  weatherMinutes: [1, 24 * 60],
  seasonDays: [1, 100],
} as const satisfies Partial<Record<RuleName, readonly [number, number]>>;
/** The words that can be set for those without a number, other than on and off. */
export const RULE_OPTIONS = { auroras: AURORAS } as const;
export const RULE_NAMES: readonly RuleName[] = [
  'timeCycle',
  'dayMinutes',
  'weatherCycle',
  'weatherMinutes',
  'seasonCycle',
  'seasonDays',
  'auroras',
];

export const MINUTE = 60_000;

/** Reads a change, or returns null if there's no such rule, or it can't be that. */
export function parseRule(rule: unknown, value: unknown): RuleChange | null {
  switch (rule) {
    case 'timeCycle':
    case 'weatherCycle':
    case 'seasonCycle':
      return typeof value === 'boolean' ? { rule, value } : null;
    case 'auroras':
      return isAuroras(value) ? { rule, value } : null;
    case 'seasonDays':
      if (value === null) return { rule, value };
    // falls through
    case 'dayMinutes':
    case 'weatherMinutes': {
      const [least, most] = LIMITS[rule];
      return typeof value === 'number' && value >= least && value <= most ? { rule, value } : null;
    }
    default:
      return null;
  }
}

/** What the rules at a camp are. */
export const rulesOf = (time: CampTime, weather: CampWeather, season: CampSeason): Rules => ({
  timeCycle: time.moves,
  dayMinutes: dayLength(time) / MINUTE,
  weatherCycle: weather.picked === null,
  weatherMinutes: weather.length / MINUTE,
  seasonCycle: season.moves,
  seasonDays: season.days,
  auroras: weather.auroras,
});
