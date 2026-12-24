import { createRandom } from './random';

/** How long a day and a night take together, in ms. */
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
  /** Any number, for each camp to get its own special nights. */
  seed: number;
}

/** What the player changes about it. What's missing stays as it is. */
export type TimeChange = { hour?: number | undefined; moves?: boolean | undefined };

/** Any number of hours as a time of day. */
export const asHour = (hours: number) => ((hours % HOURS) + HOURS) % HOURS;

const hoursAt = ({ hour, since, moves }: CampTime, now: number) =>
  hour + (moves ? ((now - since) / DAY_LENGTH) * HOURS : 0);

/** What time of day it is when the server's clock says `now`. */
export const hourAt = (time: CampTime, now: number) => asHour(hoursAt(time, now));

/** Counts the nights. A new one comes up at noon, when nobody sees it. */
const nightOf = (hours: number) => Math.floor((hours - NOON) / HOURS);

/** Whether tonight is one of the rare nights with an aurora. */
export const hasAurora = (time: CampTime, now: number) =>
  createRandom(time.seed + nightOf(hoursAt(time, now)))() < AURORAS;

export function changeTime(time: CampTime, { hour, moves }: TimeChange, now: number): CampTime {
  const hours = hoursAt(time, now);
  return {
    ...time,
    // Always within the same night, or setting it over and over would bring up an aurora
    hour: hour === undefined ? hours : nightOf(hours) * HOURS + NOON + asHour(hour - NOON),
    since: now,
    moves: moves ?? time.moves,
  };
}

/** As on a clock, such as 18:05. */
export function clockTime(hour: number) {
  const minutes = Math.floor(asHour(hour) * 60);
  return `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, '0')}`;
}
