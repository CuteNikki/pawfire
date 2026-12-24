import { createRandom } from './random';

/** How long a day and a night take together in the beginning, in ms. */
export const DAY_LENGTH = 20 * 60_000;
const HOURS = 24;
const NOON = HOURS / 2;
/** What time it is when a camp opens. */
export const MORNING = 9;
/** How many of all nights have an aurora. */
const AURORAS = 1 / 6;

/** The time of day at a camp, the same for everyone there. */
export interface CampTime {
  /** Hours since the midnight before the camp opened, at the moment `since`. */
  hour: number;
  /** On the server's clock, in ms. */
  since: number;
  /** Whether it goes on from there, or stays what it is. */
  moves: boolean;
  /** How long a day and a night take together, in ms. */
  length: number;
  /** Any number, for each camp to get its own special nights. */
  seed: number;
}

/** What the player changes about it. What's missing stays as it is. */
export type TimeChange = {
  hour?: number | undefined;
  moves?: boolean | undefined;
  length?: number | undefined;
  /** Goes on to the next night with an aurora, if tonight has none. */
  aurora?: boolean | undefined;
};

/** Any number of hours as a time of day. */
export const asHour = (hours: number) => ((hours % HOURS) + HOURS) % HOURS;

const hoursAt = ({ hour, since, moves, length }: CampTime, now: number) =>
  hour + (moves ? ((now - since) / length) * HOURS : 0);

/** How many days have passed since the midnight before the camp opened. */
export const daysAt = (time: CampTime, now: number) => hoursAt(time, now) / HOURS;

/** What time of day it is when the server's clock says `now`. */
export const hourAt = (time: CampTime, now: number) => asHour(hoursAt(time, now));

/** Counts the nights. A new one comes up at noon, when nobody sees it. */
const nightOf = (hours: number) => Math.floor((hours - NOON) / HOURS);

const isAuroraNight = (seed: number, night: number) => createRandom(seed + night)() < AURORAS;

/** Whether tonight is one of the rare nights with an aurora. */
export const hasAurora = (time: CampTime, now: number) => isAuroraNight(time.seed, nightOf(hoursAt(time, now)));

export function changeTime(time: CampTime, { hour, moves, length, aurora }: TimeChange, now: number): CampTime {
  const hours = hoursAt(time, now);
  let night = nightOf(hours);
  while (aurora && !isAuroraNight(time.seed, night)) night++;
  const timeOfDay = asHour((hour ?? hours) - NOON);
  return {
    ...time,
    // Otherwise always within the same night, or setting it over and over would bring up an aurora
    hour: night * HOURS + NOON + timeOfDay,
    since: now,
    moves: moves ?? time.moves,
    length: length ?? time.length,
  };
}

/** As on a clock, such as 18:05. */
export function clockTime(hour: number) {
  const minutes = Math.floor(asHour(hour) * 60);
  return `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, '0')}`;
}
