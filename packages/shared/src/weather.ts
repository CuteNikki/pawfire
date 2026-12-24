import { createRandom } from './random';

export const WEATHERS = ['clear', 'cloudy', 'rain', 'storm', 'fog', 'snow'] as const;
export type Weather = (typeof WEATHERS)[number];
export const isWeather = (value: unknown): value is Weather => WEATHERS.includes(value as Weather);

/** How long it stays the same before it may change, in ms. */
export const SPELL = 5 * 60_000;
/** How often there's each kind, as shares of 1. */
const CHANCES: Record<Weather, number> = { clear: 0.52, cloudy: 0.2, rain: 0.12, storm: 0.04, fog: 0.05, snow: 0.07 };

/** Lightning comes at some time in each of these, or not at all, in ms. */
const LIGHTNING = { every: 9000, chance: 0.65, latest: 0.8 };

/** The weather at a camp, the same for everyone there. */
export interface CampWeather {
  /** What someone has picked, or null while it changes by itself. */
  picked: Weather | null;
  /** Any number, for each camp to get its own. */
  seed: number;
}

/** What the weather is like when the server's clock says `now`. */
export function weatherAt({ picked, seed }: CampWeather, now: number): Weather {
  if (picked) return picked;
  const spell = Math.floor(now / SPELL);
  // A camp opens in the sun
  if (spell <= 0) return 'clear';
  let left = createRandom(seed + spell)();
  return WEATHERS.find((weather) => (left -= CHANCES[weather]) < 0) ?? 'clear';
}

/** The last lightning in a storm: how many ms ago it was, and in which direction, in radians. */
export function lightningAt({ seed }: CampWeather, now: number) {
  const slot = Math.floor(now / LIGHTNING.every);
  const random = createRandom(seed + slot * 7);
  if (random() > LIGHTNING.chance) return null;
  const ago = now - (slot + random() * LIGHTNING.latest) * LIGHTNING.every;
  return ago < 0 ? null : { ago, turn: random() * Math.PI * 2, shape: slot };
}
