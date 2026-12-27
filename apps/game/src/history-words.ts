import {
  placeOf,
  WEATHERS,
  type CampEdit,
  type CampEvent,
  type CampPart,
  type PartValue,
  type StaffEvent,
} from '@campfire/shared';

import { ISLAND_NAMES, TAG_NAMES } from './camp-words';
import { describeUntil, MEASURE_NAMES, REASON_NAMES } from './moderation-words';
import { seasonWords } from './season-words';

const PARTS: Record<CampPart, string> = {
  name: 'Name',
  isPublic: 'Who can come',
  accountsOnly: 'Only players with an account',
  voice: 'Voice chat',
  size: 'Room for',
  tags: 'Tags',
  island: 'Island size',
  seed: 'Island',
  hour: 'Time',
  zone: 'Time zone',
  weather: 'Weather',
  season: 'Season',
  timeCycle: 'Time goes on',
  dayMinutes: 'Minutes a day takes',
  weatherCycle: 'Weather changes',
  weatherMinutes: 'Minutes weather lasts',
  seasonCycle: 'Seasons change',
  seasonDays: 'Days a season has',
  auroras: 'Northern lights',
};
const capital = (word: string) => word.charAt(0).toUpperCase() + word.slice(1);
const WEATHER_NAMES = Object.fromEntries(WEATHERS.map((weather) => [weather, capital(weather)]));
/** What the values of a part are called, where they are words. */
const VALUES: Partial<Record<CampPart, Record<string, string>>> = {
  isPublic: { true: 'Everyone', false: 'With an invite' },
  tags: TAG_NAMES,
  island: ISLAND_NAMES,
  weather: WEATHER_NAMES,
  season: seasonWords('name'),
  auroras: { rare: 'Rare', always: 'Every night', never: 'Never' },
};
/** What nothing is called. */
const NONE: Partial<Record<CampPart, string>> = { seasonDays: 'Calendar', zone: "The camp's own" };

function valueOf(what: CampPart, value: PartValue): string {
  if (Array.isArray(value)) return value.map((one) => valueOf(what, one)).join(', ') || 'None';
  if (value === null) return NONE[what] ?? 'None';
  const word = VALUES[what]?.[String(value)];
  if (word) return word;
  if (typeof value === 'boolean') return value ? 'On' : 'Off';
  return what === 'zone' ? placeOf(String(value)) : String(value);
}

/** What was changed, and what it was before and after. A newer server may know of parts that this game doesn't. */
export const describeEdit = ({ what, before, after }: CampEdit) => ({
  what: PARTS[what] ?? capital(what),
  before: valueOf(what, before),
  after: valueOf(what, after),
});

/** What someone did at a camp, next to their name. */
export function describeCampEvent({ action, whom }: Pick<CampEvent, 'action' | 'whom'>) {
  const name = whom ? (whom.isGuest ? `${whom.name}, a guest` : whom.name) : 'Someone';
  const words: Record<CampEvent['action'], string> = {
    edit: 'Changed the camp',
    'send-out': `Sent out ${name}`,
    'keep-out': `Kept out ${name}`,
    'let-in': `Let ${name} in again`,
    'pick-camp-moderator': `Made ${name} a camp moderator`,
    'drop-camp-moderator': `Removed ${name} as a camp moderator`,
  };
  return words[action] ?? 'Did something';
}

/** What someone who looks after the game did, and why or where. */
export function describeStaffEvent({ action, measure, until, whom, reason, note, camp }: StaffEvent) {
  const name = whom ? (whom.isGuest ? `${whom.name}, a guest` : whom.name) : 'Someone';
  const what = measure ? MEASURE_NAMES[measure] : '';
  const why = [reason && REASON_NAMES[reason], note].filter(Boolean).join(', ');
  const isLong = measure === 'chat' || measure === 'voice' || measure === 'game';
  const words: Record<StaffEvent['action'], [string, string]> = {
    measure: [`${what} for ${name}${isLong ? ` ${describeUntil(until)}` : ''}`, why],
    lift: [`Ended the ${what.toLowerCase()} of ${name}`, why && `It was for: ${why}`],
    report: [`Closed a report about ${name}`, why],
    unseen: [`Was unseen at ${camp}`, ''],
    'look-into': [`Looked into a report about ${name}, unseen at ${camp}`, ''],
    'pick-game-moderator': [`Made ${name} a game moderator`, ''],
    'drop-game-moderator': [`Removed ${name} as a game moderator`, ''],
    announce: ['Told everyone who plays', note],
    edit: ["Changed everyone's camp", ''],
  };
  return words[action] ?? ['Did something', ''];
}
