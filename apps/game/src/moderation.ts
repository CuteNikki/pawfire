import {
  BROWSER_HEADER,
  isBan,
  type Bar,
  type Because,
  type Measure,
  type MeasureAsked,
  type MeasureResult,
  type ModerationAnswer,
  type PickGameModeratorResult,
  type ReportResult,
  type ServerEvent,
  type StaffHistoryAnswer,
  type StaffKind,
} from '@campfire/shared';

import { FAILED, send } from './friends';
import { describeSince, describeUntil, MEASURE_NAMES, momentOf, REASON_NAMES } from './moderation-words';
import { readBrowser } from './storage';
import { addAbout, addLine, useStore, whoIs } from './store';

const ADDRESS = '/api/moderation';

export { describeSince, describeUntil, MEASURE_NAMES, momentOf, REASON_NAMES };

const because = ({ reason, note }: Because) => {
  const why = [REASON_NAMES[reason], note].filter(Boolean).join(', ');
  return reason === 'other' ? (note ? ` Reason: ${note}` : '') : ` Reason: ${why}`;
};

/** What was done about the player, in words to them. */
export function describeMeasure({ measure, until, lifted, ...why }: Extract<ServerEvent, { type: 'measure' }>) {
  if (lifted) return { chat: 'You can write again', voice: 'You can talk again' }[measure as 'chat' | 'voice'];
  const what = {
    warn: 'A game moderator warns you.',
    kick: 'A game moderator sent you out. You can come back, if you leave the others in peace.',
    chat: `You can't write ${describeUntil(until)}.`,
    voice: `You can't talk ${describeUntil(until)}.`,
    game: `You can't play ${describeUntil(until)}.`,
  };
  return what[measure] + because(why);
}

/** Says that the player can't write or talk, if that's so. */
export function isBarred(from: 'chat' | 'voice') {
  const bar: Bar | undefined = useStore.getState().bars[from];
  if (!bar) return false;
  addLine(null, describeMeasure({ type: 'measure', measure: from, lifted: false, ...bar }), 'error');
  return true;
}

/** Everything there is to know for those who look after the game. Null if that didn't work. */
export async function readModeration() {
  const answer = await send('GET', ADDRESS);
  if (!answer) return null;
  const found = answer as unknown as ModerationAnswer;
  useStore.setState({ reports: found.reports.length });
  return found;
}

const DONE: Record<Measure, string> = {
  warn: 'You warned {name}',
  kick: 'You sent {name} out',
  chat: "{name} can't write anymore",
  voice: "{name} can't talk anymore",
  game: '{name} is banned',
};

/** Does something about someone who plays, or whom a report is about, and tells in the chat how it went. */
export async function takeMeasure(target: { player: string } | { report: string }, name: string, asked: MeasureAsked) {
  const who = whoIs('player' in target ? target.player : null, name);
  const answer = await send('POST', `${ADDRESS}/measures`, { ...target, ...asked });
  const result = answer?.['result'] as MeasureResult | undefined;
  if (result === 'done') {
    addAbout(who, DONE[asked.measure]);
    return true;
  }
  const problems = {
    gone: isBan(asked.measure) ? "{name} can't be found anymore" : "{name} isn't playing anymore",
    staff: '{name} looks after the game too',
    guest: '{name} plays without an account, so nobody hears them',
  };
  addAbout(who, result ? problems[result] : FAILED, 'error');
  return false;
}
export const liftMeasure = async (id: string) => (await send('DELETE', `${ADDRESS}/measures/${id}`)) !== null;
export const closeReport = async (id: string) => (await send('DELETE', `${ADDRESS}/reports/${id}`)) !== null;

/** What someone said around a report. Null if that's gone, or didn't work. */
export async function readReportSound(id: string) {
  const response = await fetch(`${ADDRESS}/reports/${id}/sound`).catch(() => null);
  return response?.ok ? response.blob() : null;
}

/** Has someone look after the whole game, once a developer has typed their name. The server tells everyone who does so. */
export async function pickGameModerator(player: string, name: string, typed: string) {
  const answer = await send('POST', `${ADDRESS}/game-moderators`, { player, name: typed });
  const result = answer?.['result'] as PickGameModeratorResult | undefined;
  if (result === 'done') return;
  const problems = {
    gone: "{name} isn't playing anymore",
    guest: '{name} needs an account for that',
    name: "That isn't {name}'s name",
    forbidden: 'Only developers can do that',
  };
  addAbout(whoIs(player, name), result ? problems[result] : FAILED, 'error');
}
export const dropGameModerator = async (id: string) =>
  (await send('DELETE', `${ADDRESS}/game-moderators/${id}`)) !== null;

/** What those who look after the game did, from the last one on or before another one. Null if that didn't work. */
export async function readStaffHistory(kind: StaffKind | null, name: string, before: string | null) {
  const asked = new URLSearchParams({ ...(kind && { kind }), ...(name && { name }), ...(before && { before }) });
  return (await send('GET', `${ADDRESS}/history?${asked}`)) as unknown as StaffHistoryAnswer | null;
}

/** Tells those who look after the game about someone. */
export async function reportPlayer(player: string, name: string, why: Because) {
  const who = whoIs(player, name);
  const answer = await send('POST', '/api/reports', { player, ...why }, { [BROWSER_HEADER]: readBrowser() });
  const result = answer?.['result'] as ReportResult | undefined;
  if (result === 'done') {
    const isStaff = Boolean(useStore.getState().players[player]?.role);
    const thanks = 'Thank you, a game moderator will look at what {name} did';
    addAbout(who, isStaff ? thanks : `${thanks}. You can also block them`);
    return;
  }
  const problems = { gone: "{name} isn't here anymore", often: 'You have just reported {name}' };
  addAbout(who, result ? problems[result] : FAILED, 'error');
}
