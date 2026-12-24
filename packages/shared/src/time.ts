/** How long a day and a night take together, in ms. */
export const DAY_LENGTH = 20 * 60_000;
const HOURS = 24;
/** What time it is when a camp opens. */
export const MORNING = 9;

/** The time of day at a camp, the same for everyone there. */
export interface CampTime {
  /** From 0 up to 24, at the moment `since`. */
  hour: number;
  /** On the server's clock, in ms. */
  since: number;
  /** Whether it goes on from there, or stays what it is. */
  moves: boolean;
}

/** What the player changes about it. What's missing stays as it is. */
export type TimeChange = { hour?: number | undefined; moves?: boolean | undefined };

/** Any number of hours as a time of day. */
export const asHour = (hours: number) => ((hours % HOURS) + HOURS) % HOURS;

/** What time it is when the server's clock says `now`. */
export const hourAt = ({ hour, since, moves }: CampTime, now: number) =>
  asHour(hour + (moves ? ((now - since) / DAY_LENGTH) * HOURS : 0));

export const changeTime = (time: CampTime, { hour, moves }: TimeChange, now: number): CampTime => ({
  hour: hour === undefined ? hourAt(time, now) : asHour(hour),
  since: now,
  moves: moves ?? time.moves,
});

/** As on a clock, such as 18:05. */
export function clockTime(hour: number) {
  const minutes = Math.floor(asHour(hour) * 60);
  return `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, '0')}`;
}
