import type { Pace } from './protocol';
import { createRandom } from './random';
import { natureOf, type Nature, type Season } from './season';

export const WEATHERS = ['clear', 'cloudy', 'rain', 'storm', 'fog', 'snow', 'blizzard'] as const;
export type Weather = (typeof WEATHERS)[number];
export const isWeather = (value: unknown): value is Weather => WEATHERS.includes(value as Weather);
/** What can be asked for: weather, letting it change or not, or northern lights, which take a clear night. */
export type WeatherChange = Weather | Pace | 'aurora';

/** How often there are northern lights: on rare clear nights, every night in any weather, or never. */
export const AURORAS = ['rare', 'always', 'never'] as const;
export type Auroras = (typeof AURORAS)[number];
export const isAuroras = (value: unknown): value is Auroras => AURORAS.includes(value as Auroras);

/** How long it stays the same before it may change in the beginning, in ms. */
export const SPELL = 5 * 60_000;
/** How often there's each kind, as shares of 1. */
const CHANCES: Record<Nature, Record<Weather, number>> = {
  spring: { clear: 0.52, cloudy: 0.2, rain: 0.2, storm: 0.03, fog: 0.05, snow: 0, blizzard: 0 },
  summer: { clear: 0.66, cloudy: 0.16, rain: 0.09, storm: 0.07, fog: 0.02, snow: 0, blizzard: 0 },
  fall: { clear: 0.42, cloudy: 0.22, rain: 0.18, storm: 0.04, fog: 0.14, snow: 0, blizzard: 0 },
  winter: { clear: 0.42, cloudy: 0.18, rain: 0, storm: 0, fog: 0.06, snow: 0.27, blizzard: 0.07 },
};

/** Lightning comes at some time in each of these, or not at all, in ms. */
const LIGHTNING = { every: 9000, chance: 0.65, latest: 0.8 };

/** The weather at a camp, the same for everyone there. */
export interface CampWeather {
  /** What it stays, or null while it changes by itself. */
  picked: Weather | null;
  /** Any number, for each camp to get its own. */
  seed: number;
  /** How long each spell of it is, in ms. */
  length: number;
  /** A spell and when it began, on the server's clock in ms, for counting on from there. The first one is 0. */
  spell: number;
  since: number;
  auroras: Auroras;
}

const spellAt = ({ length, spell, since }: CampWeather, now: number) => spell + Math.floor((now - since) / length);

/** What the weather is like when the server's clock says `now`. */
export function weatherAt(weather: CampWeather, season: Season, now: number): Weather {
  const { picked, seed } = weather;
  if (picked) return picked;
  const spell = spellAt(weather, now);
  // A camp opens in the sun
  if (spell <= 0) return 'clear';
  let left = createRandom(seed + spell)();
  const chances = CHANCES[natureOf(season)];
  return WEATHERS.find((weather) => (left -= chances[weather]) < 0) ?? 'clear';
}

/** Makes its spells longer or shorter, beginning with the current one. */
export const setSpells = (weather: CampWeather, length: number, now: number): CampWeather => ({
  ...weather,
  length,
  spell: spellAt(weather, now),
  since: now,
});

/** The last lightning in a storm: how many ms ago it was, and in which direction, in radians. */
export function lightningAt({ seed }: CampWeather, now: number) {
  const slot = Math.floor(now / LIGHTNING.every);
  const random = createRandom(seed + slot * 7);
  if (random() > LIGHTNING.chance) return null;
  const ago = now - (slot + random() * LIGHTNING.latest) * LIGHTNING.every;
  return ago < 0 ? null : { ago, turn: random() * Math.PI * 2, shape: slot };
}
