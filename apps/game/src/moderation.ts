import {
  BROWSER_HEADER,
  isBan,
  type Bar,
  type Because,
  type KeptOut,
  type Measure,
  type MeasureAsked,
  type MeasureResult,
  type ModerationAnswer,
  type Reason,
  type ReportResult,
  type SendOutResult,
  type ServerEvent,
} from '@campfire/shared';

import { FAILED, send } from './friends';
import { readBrowser } from './storage';
import { addAbout, addLine, useStore, whoIs } from './store';

const ADDRESS = '/api/moderation';
const KEPT_OUT = '/api/camps/mine/kept-out';

export const REASON_NAMES: Record<Reason, string> = {
  insults: 'Insults',
  harassment: 'Bullying',
  spam: 'Spam',
  voice: 'Voice chat',
  name: 'Bad name',
  cheating: 'Cheating',
  other: 'Other',
};
export const MEASURE_NAMES: Record<Measure, string> = {
  warn: 'Warning',
  kick: 'Kick',
  chat: 'Chat ban',
  voice: 'Voice ban',
  game: 'Ban',
};

const day = new Intl.DateTimeFormat('en', { dateStyle: 'medium', timeStyle: 'short' });
export const momentOf = (at: number) => day.format(at);
export const describeUntil = (until: number | null) => (until === null ? 'for good' : `until ${momentOf(until)}`);

const because = ({ reason, note }: Because) => {
  const why = [REASON_NAMES[reason], note].filter(Boolean).join(', ');
  return reason === 'other' ? (note ? ` Reason: ${note}` : '') : ` Reason: ${why}`;
};

/** What was done about the player, in words to them. */
export function describeMeasure({ measure, until, lifted, ...why }: Extract<ServerEvent, { type: 'measure' }>) {
  if (lifted) return { chat: 'You can write again', voice: 'You can talk again' }[measure as 'chat' | 'voice'];
  const what = {
    warn: 'A moderator warns you.',
    kick: 'A moderator sent you out. You can come back, if you leave the others in peace.',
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

/** Has someone help to look after the game. */
export async function appoint(player: string, name: string) {
  const who = whoIs(player, name);
  const answer = await send('POST', `${ADDRESS}/moderators`, { player });
  if (answer?.['result'] === 'done') addAbout(who, '{name} is a moderator now');
  else addAbout(who, answer ? '{name} needs an account for that' : FAILED, 'error');
}
export const dismiss = async (id: string) => (await send('DELETE', `${ADDRESS}/moderators/${id}`)) !== null;

/** Tells those who look after the game about someone. */
export async function reportPlayer(player: string, name: string, why: Because) {
  const who = whoIs(player, name);
  const answer = await send('POST', '/api/reports', { player, ...why }, { [BROWSER_HEADER]: readBrowser() });
  const result = answer?.['result'] as ReportResult | undefined;
  if (result === 'done') {
    addAbout(who, 'Thank you, a moderator will look at what {name} did. You can also block them');
    return;
  }
  const problems = { gone: "{name} isn't here anymore", often: 'You have just reported {name}' };
  addAbout(who, result ? problems[result] : FAILED, 'error');
}

/** Sends someone out of the player's own camp, and maybe keeps them out. */
export async function sendOut(player: string, name: string, stays: boolean) {
  const who = whoIs(player, name);
  const answer = await send('POST', KEPT_OUT, { player, stays });
  const result = answer?.['result'] as SendOutResult | undefined;
  if (result === 'done') {
    addAbout(who, stays ? "{name} can't come to your camp anymore" : 'You sent {name} out');
    return;
  }
  const problems = { gone: "{name} isn't here anymore", staff: '{name} looks after the game, and can stay' };
  addAbout(who, result ? problems[result] : FAILED, 'error');
}
/** Everyone who can't come to the player's camp. Null if that didn't work. */
export const readKeptOut = async () => ((await send('GET', KEPT_OUT))?.['keptOut'] as KeptOut[] | undefined) ?? null;
export const letIn = async (id: string) => (await send('DELETE', `${KEPT_OUT}/${id}`)) !== null;
