import * as THREE from 'three';

import type { Weather } from '@campfire/shared';

const { lerp } = THREE.MathUtils;

/** What a kind of weather does, each from 0 to 1. */
interface Conditions {
  /** How much of the sky is covered. */
  overcast: number;
  /** How much of the light the clouds take. */
  gloom: number;
  /** How little far away things can be seen. */
  haze: number;
  rain: number;
  snow: number;
  wind: number;
}

const CONDITIONS: Record<Weather, Conditions> = {
  clear: { overcast: 0, gloom: 0, haze: 0, rain: 0, snow: 0, wind: 0.15 },
  cloudy: { overcast: 0.62, gloom: 0.3, haze: 0.05, rain: 0, snow: 0, wind: 0.3 },
  rain: { overcast: 0.95, gloom: 0.6, haze: 0.35, rain: 0.6, snow: 0, wind: 0.4 },
  storm: { overcast: 1, gloom: 0.95, haze: 0.42, rain: 1, snow: 0, wind: 1 },
  fog: { overcast: 0.85, gloom: 0.15, haze: 1, rain: 0, snow: 0, wind: 0.05 },
  snow: { overcast: 0.85, gloom: 0, haze: 0.4, rain: 0, snow: 1, wind: 0.2 },
  blizzard: { overcast: 1, gloom: 0.3, haze: 0.78, rain: 0, snow: 1, wind: 1 },
};
/** How quickly the sky changes, as a share of the rest of the way per second. */
const EASE = 0.45;
/** How long it takes until everything is white or wet, and until that's gone again, in seconds. */
const SETTLES = { snow: { comes: 45, goes: 70 }, wet: { comes: 12, goes: 45 } };
/** How long either takes when a new season begins. */
const TURNING = 4;
/** How a flash flickers: when it's at its brightest, in ms, and how bright. Soft and rare enough for everyone's eyes. */
const FLICKERS = [
  [60, 0.6],
  [260, 1],
] as const;

/** The weather around the player, on its way from one kind to the next. */
export class WeatherNow {
  readonly now: Conditions = { ...CONDITIONS.clear };
  /** How much snow lies around, and how wet everything is, from 0 to 1. */
  settled = { snow: 0, wet: 0 };
  /** How much lightning lights up everything, from 0 to 1. */
  flash = 0;
  private started = false;

  /**
   * `weather` is what it's like at the camp, and `lightning` how many ms ago the last one struck. While it's
   * `hidden` the sky is clear, but what lies on the ground stays. There's always as much snow as `lies`, and it
   * comes and goes quickly while the season is `turning`.
   */
  update(
    weather: Weather,
    seconds: number,
    lightning: number | null,
    { hidden, lies, turning }: { hidden: boolean; lies: number; turning: boolean },
  ) {
    const target = CONDITIONS[hidden ? 'clear' : weather];
    const falling = CONDITIONS[weather];
    const { now, settled } = this;
    // Whoever joins sees it as it is
    const ease = this.started ? 1 - Math.exp(-EASE * seconds) : 1;
    for (const key of Object.keys(now) as (keyof Conditions)[]) now[key] = lerp(now[key], target[key], ease);
    for (const [key, falls] of [
      ['snow', falling.snow],
      ['wet', Math.max(falling.rain, falling.snow * 0.3)],
    ] as const) {
      const { comes, goes } = SETTLES[key];
      const goal = Math.min(1, Math.max(falls * 1.5, key === 'snow' ? lies * (1 - falling.rain * 0.5) : 0));
      const step = this.started ? seconds / (turning ? TURNING : goal > settled[key] ? comes : goes) : 1;
      settled[key] += THREE.MathUtils.clamp(goal - settled[key], -step, step);
    }
    this.started = true;
    this.flash =
      weather === 'storm' && !hidden && lightning !== null
        ? FLICKERS.reduce((sum, [at, bright]) => sum + bright * Math.exp(-(((lightning - at) / 70) ** 2)), 0)
        : 0;
  }
}
