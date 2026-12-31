import { createRandom } from '../math/random';

/** How long a day and a night take together in the beginning, in ms. */
export const DAY_LENGTH = 20 * 60_000;
const HOURS = 24;
const REAL_DAY = 24 * 60 * 60_000;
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
  /** How long a day and a night take together, in ms, unless it has a `zone`. */
  length: number;
  /** The time zone it follows, such as Europe/Berlin, or null for a time of its own. */
  zone: string | null;
  /** Any number, for each camp to get its own special nights. */
  seed: number;
}

/** What the player changes about it. What's missing stays as it is. */
export type TimeChange = {
  hour?: number | undefined;
  moves?: boolean | undefined;
  length?: number | undefined;
  /** Follows the real time there, until any of the others changes that. */
  zone?: string | undefined;
  /** Goes on to the next night with an aurora, if tonight has none. */
  aurora?: boolean | undefined;
};

/** Any number of hours as a time of day. */
export const asHour = (hours: number) => ((hours % HOURS) + HOURS) % HOURS;

/** How long a day takes at the camp, in ms. */
export const dayLength = ({ zone, length }: CampTime) => (zone === null ? length : REAL_DAY);

const hoursAt = (time: CampTime, now: number) =>
  time.hour + (time.moves ? ((now - time.since) / dayLength(time)) * HOURS : 0);

/** What time it really is somewhere, in hours. */
export function hourIn(zone: string, date: Date) {
  const parts = new Intl.DateTimeFormat('en', {
    timeZone: zone,
    hourCycle: 'h23',
    hour: 'numeric',
    minute: 'numeric',
    second: 'numeric',
  }).formatToParts(date);
  const read = (type: string) => Number(parts.find((part) => part.type === type)?.value ?? 0);
  return read('hour') + read('minute') / 60 + read('second') / 3600;
}

export function isZone(value: unknown): value is string {
  if (typeof value !== 'string' || value.length > 64) return false;
  try {
    return Boolean(new Intl.DateTimeFormat('en', { timeZone: value }));
  } catch {
    return false;
  }
}

/** The place a time zone is named after. */
export const placeOf = (zone: string) => (zone.split('/').at(-1) ?? zone).replaceAll('_', ' ');

/** How many days have passed since the midnight before the camp opened. */
export const daysAt = (time: CampTime, now: number) => hoursAt(time, now) / HOURS;

/** What time of day it is when the server's clock says `now`. */
export const hourAt = (time: CampTime, now: number) => asHour(hoursAt(time, now));

/** Counts the nights. A new one comes up at noon, when nobody sees it. */
const nightOf = (hours: number) => Math.floor((hours - NOON) / HOURS);

const isAuroraNight = (seed: number, night: number) => createRandom(seed + night)() < AURORAS;

/** Whether tonight is one of the rare nights with an aurora. */
export const hasAurora = (time: CampTime, now: number) => isAuroraNight(time.seed, nightOf(hoursAt(time, now)));

/** `date` is the real one, for a time zone. */
export function changeTime(
  time: CampTime,
  { zone, moves, length, aurora, ...change }: TimeChange,
  now: number,
  date = new Date(),
): CampTime {
  const hour = zone ? hourIn(zone, date) : change.hour;
  const hours = hoursAt(time, now);
  let night = nightOf(hours);
  while (aurora && !isAuroraNight(time.seed, night)) night++;
  const timeOfDay = asHour((hour ?? hours) - NOON);
  return {
    ...time,
    // Otherwise always within the same night, or setting it over and over would bring up an aurora
    hour: night * HOURS + NOON + timeOfDay,
    since: now,
    moves: moves ?? (zone ? true : time.moves),
    length: length ?? time.length,
    zone: zone ?? (hour === undefined && length === undefined && moves !== false ? time.zone : null),
  };
}

/** The most a camp's clock may be off from the real one, in hours. */
const OFF = 1 / 60;

/** Puts the clock right if it's off from the one in its zone, such as when they change it for summer. */
export function correctTime(time: CampTime, now: number, date: Date): CampTime {
  if (time.zone === null) return time;
  const off = asHour(hourIn(time.zone, date) - hourAt(time, now) + NOON) - NOON;
  return Math.abs(off) < OFF ? time : { ...time, hour: hoursAt(time, now) + off, since: now };
}

/** As on a clock, such as 18:05. */
export function clockTime(hour: number) {
  const minutes = Math.floor(asHour(hour) * 60);
  return `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, '0')}`;
}
