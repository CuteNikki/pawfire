import { MINUTE, type RuleChange } from '../camps/rules';
import type { ClientEvent } from '../protocol';
import { seasonAfter, seasonOn, type CampSeason } from './season';
import { changeTime, correctTime, DAY_LENGTH, daysAt, MORNING, type CampTime } from './time';
import { setSpells, SPELL, weatherAt, type CampWeather, type WeatherChange } from './weather';

/** What time, weather and season it is at a camp, and how they go on. Never changed, only replaced. */
export interface Sky {
  time: CampTime;
  weather: CampWeather;
  season: CampSeason;
  /** Which of the camp's days the season began on. */
  seasonStart: number;
}

/** What someone can change about it. */
export type SkyChange = Extract<ClientEvent, { type: 'time' | 'weather' | 'season' | 'rule' }>;

/** When northern lights are at their best. */
const AURORA_HOUR = 23;

/** What it's like when a camp opens. `now` is the camp's clock in ms, and `today` the calendar. */
export function openSky(now: number, today: Date, random: () => number = Math.random): Sky {
  const seed = () => Math.floor(random() * 2 ** 31);
  return {
    time: { hour: MORNING, since: now, moves: true, length: DAY_LENGTH, zone: null, seed: seed() },
    weather: { picked: null, seed: seed(), length: SPELL, spell: 0, since: now, auroras: 'rare' },
    season: { season: seasonOn(today), moves: true, days: null },
    seasonStart: 0,
  };
}

export function changeSky(sky: Sky, event: SkyChange, now: number, today: Date): Sky {
  switch (event.type) {
    case 'time':
      return { ...sky, time: changeTime(sky.time, event, now, today) };
    case 'weather':
      return withWeather(sky, event.change, now, today);
    case 'season':
      return withSeason(sky, event.change, now, today);
    case 'rule':
      return withRule(sky, event, now, today);
  }
}

function withWeather(sky: Sky, change: WeatherChange, now: number, today: Date): Sky {
  const { weather, season } = sky;
  if (change === 'aurora') {
    return {
      ...sky,
      time: changeTime(sky.time, { hour: AURORA_HOUR, aurora: true }, now, today),
      weather: { ...weather, picked: 'clear', auroras: weather.auroras === 'never' ? 'rare' : weather.auroras },
    };
  }
  const picked = change === 'go' ? null : change === 'stop' ? weatherAt(weather, season.season, now) : change;
  return { ...sky, weather: { ...weather, picked } };
}

function withSeason(sky: Sky, change: Extract<SkyChange, { type: 'season' }>['change'], now: number, today: Date): Sky {
  const { season, days } = sky.season;
  const seasonStart = daysAt(sky.time, now);
  if (change !== 'go') {
    return { ...sky, seasonStart, season: { season: change === 'stop' ? season : change, moves: false, days } };
  }
  // With days of its own, a camp goes on from the season it has
  return { ...sky, seasonStart, season: { season: days === null ? seasonOn(today) : season, moves: true, days } };
}

function withRule(sky: Sky, { rule, value }: RuleChange, now: number, today: Date): Sky {
  switch (rule) {
    case 'timeCycle':
      return { ...sky, time: changeTime(sky.time, { moves: value }, now) };
    case 'dayMinutes':
      return { ...sky, time: changeTime(sky.time, { length: value * MINUTE }, now) };
    case 'weatherCycle':
      return withWeather(sky, value ? 'go' : 'stop', now, today);
    case 'weatherMinutes':
      return { ...sky, weather: setSpells(sky.weather, value * MINUTE, now) };
    case 'auroras':
      return { ...sky, weather: { ...sky.weather, auroras: value } };
    case 'seasonDays': {
      const next = { ...sky, season: { ...sky.season, days: value } };
      return next.season.moves ? withSeason(next, 'go', now, today) : next;
    }
    case 'seasonCycle':
      return withSeason(sky, value ? 'go' : 'stop', now, today);
  }
}

/** Keeps the clock right while it follows a real one. */
export function correctSky(sky: Sky, now: number, today: Date): Sky {
  const time = correctTime(sky.time, now, today);
  return time === sky.time ? sky : { ...sky, time };
}

/** Goes on to the next season once its day has come. */
export function turnSeason(sky: Sky, now: number, today: Date): Sky {
  const { season: last, moves, days } = sky.season;
  if (!moves) return sky;
  const day = daysAt(sky.time, now);
  const isOver = days !== null && day >= sky.seasonStart + days;
  const season = days === null ? seasonOn(today) : isOver ? seasonAfter(last) : last;
  return season === last ? sky : { ...sky, season: { season, moves, days }, seasonStart: day };
}

/** The same sky on another clock that is `shift` ms ahead. */
export const shiftSky = (sky: Sky, shift: number): Sky => ({
  ...sky,
  time: { ...sky.time, since: sky.time.since + shift },
  weather: { ...sky.weather, since: sky.weather.since + shift },
});
