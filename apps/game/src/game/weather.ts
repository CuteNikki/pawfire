import * as THREE from 'three';

import type { Lightning, Weather } from '@campfire/shared';

import { CHOSEN } from './chosen';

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
const SETTLES = { snow: { comes: 45, goes: 70 }, wet: { comes: 12, goes: 45 }, puddles: { comes: 40, goes: 130 } };
/** After so many seconds, nothing is left to see of how the ground was before. */
export const SETTLED_AFTER = 130;
/** Water only stays on the ground when it rains more than this, from 0 to 1. */
export const POURS = 0.3;
/** How long either takes when a new season begins. */
const TURNING = 4;
/**
 * How lightning flickers: when it lights up, in ms, how bright, and how quickly that fades, in ms. More than three
 * flashes within a second would be dangerous for some people's eyes.
 */
const FLICKERS = [
  { at: 0, bright: 0.7, fades: 60 },
  { at: 150, bright: 0.85, fades: 90 },
  { at: 150, bright: 0.15, fades: 420 },
];
/** It only glows once, slower and not as bright, for those who want less motion. */
const CALM_FLICKER = [{ at: 0, bright: 0.3, fades: 500 }];
const RISES = { usual: 18, calm: 220 };
/** How much of it is left of lightning that's as far away as it gets. */
const FAR_FLASH = 0.3;
/** From this much rain and wind on, from 0 to 1, there's lightning. */
const STORM = 0.7;

/** The weather around the player, on its way from one kind to the next. */
export class WeatherNow {
  readonly now: Conditions = { ...CONDITIONS.clear };
  /** How much snow lies around, how wet everything is, and how full the puddles are, from 0 to 1. */
  settled = { snow: 0, wet: 0, puddles: 0 };
  /** How bright lightning itself is, and how much it lights up everything, from 0 to 1. */
  bolt = 0;
  flash = 0;
  started = false;

  /**
   * `weather` is what it's like at the camp, and `lightning` the last one there. While it's
   * `hidden` the sky is clear, but what lies on the ground stays. There's always as much snow as `lies`, and it
   * comes and goes quickly while the season is `turning`.
   */
  update(
    weather: Weather,
    seconds: number,
    lightning: Lightning | null,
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
      ['puddles', Math.max(0, falling.rain - POURS) / (1 - POURS)],
    ] as const) {
      const { comes, goes } = SETTLES[key];
      const goal = Math.min(1, Math.max(falls * 1.5, key === 'snow' ? lies * (1 - falling.rain * 0.5) : 0));
      const step = this.started ? seconds / (turning ? TURNING : goal > settled[key] ? comes : goes) : 1;
      settled[key] += THREE.MathUtils.clamp(goal - settled[key], -step, step);
    }
    this.started = true;
    this.bolt = this.isStormy && lightning ? glowOf(lightning.ago) : 0;
    this.flash = this.bolt * (lightning ? lerp(1, FAR_FLASH, lightning.far) : 0);
  }

  /** Whether there's lightning and thunder. */
  get isStormy() {
    return Math.min(this.now.rain, this.now.wind) > STORM;
  }
}

/** How bright lightning is after so many ms, from 0 to 1. */
function glowOf(ago: number) {
  const rises = CHOSEN.lessMotion ? RISES.calm : RISES.usual;
  const flickers = CHOSEN.lessMotion ? CALM_FLICKER : FLICKERS;
  return flickers.reduce(
    (sum, { at, bright, fades }) =>
      ago < at
        ? sum
        : sum + bright * Math.min(1, (ago - at) / rises) * Math.exp(-Math.max(0, ago - at - rises) / fades),
    0,
  );
}
