import type { Measure, Reason } from '@campfire/shared';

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
