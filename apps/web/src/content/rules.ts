import { CONTACT } from './facts';
import type { Icon } from './facts';

export interface Rule {
  id: string;
  title: string;
  text: string;
  icon: Icon;
}

export interface Measure {
  id: string;
  title: string;
  text: string;
}

export const RULES_INTRO =
  'These rules count everywhere: in the chat, with your voice, for your name and at your own camp.';

/** The community's rules. They say what legal/terms.md says under 'Be kind', in more words. */
export const RULES: readonly Rule[] = [
  {
    id: 'nice',
    title: 'Be nice to each other',
    text: "Don't insult, bully or threaten anyone. A joke that hurts someone isn't a good one.",
    icon: 'Heart',
  },
  {
    id: 'no-means-no',
    title: 'No means no',
    text: "If someone doesn't want a hug, a chat or company, leave them in peace.",
    icon: 'Hand',
  },
  {
    id: 'spam',
    title: "Don't spam",
    text: "Don't fill the chat with the same thing, and don't scream or blast music into the microphone.",
    icon: 'Megaphone',
  },
  {
    id: 'yourself',
    title: "Don't pretend to be someone else",
    text: 'Not another player, and not a game moderator.',
    icon: 'UserRound',
  },
  {
    id: 'law',
    title: 'Nothing against the law',
    text: "Don't share it, don't link to it, and don't put it in your name or the name of your camp.",
    icon: 'Scale',
  },
  {
    id: 'fair',
    title: 'Play fair',
    text: "Don't cheat, and don't break the game for others. Found a mistake in the game? Tell us instead.",
    icon: 'Handshake',
  },
  {
    id: 'recording',
    title: 'Ask before you record',
    text: "Don't record what others say without asking them.",
    icon: 'Mic',
  },
];

export const SAFETY_TIP =
  "Keep your real name, address, school and passwords to yourself. You don't know who sits at the fire with you.";

/** What someone can do on their own, before anyone else has to. */
export const WHAT_YOU_CAN_DO =
  'Press E next to someone, or tap their name. Under Player, you can mute, block or report them. At your own camp, you can also send them out, or keep them out.';

/** What the game moderators do, from the mildest on. */
export const MEASURES: readonly Measure[] = [
  { id: 'warning', title: 'A warning', text: 'You read what was wrong, and go on playing.' },
  { id: 'kick', title: 'Sent out', text: 'You have to go. You can come back, if you leave the others in peace.' },
  {
    id: 'chat-or-voice-ban',
    title: "You can't write or talk",
    text: 'You can still play, but not write in the chat, or not use your voice.',
  },
  { id: 'game-ban', title: 'Banned from the game', text: "You can't play anymore." },
];

export const BAN_LENGTHS =
  'A ban lasts an hour, a day, a week, 30 days or forever, depending on what happened. You always get to read why.';

/** What the server does without anyone looking at it first. */
export const AUTOMATIC =
  "There are a few hateful words that nobody can write here. The server looks for them by itself. A message with one of them isn't sent, and if there's no doubt about it, whoever wrote it can't write for an hour.";

export const OBJECTION = `Think that was wrong? Write to ${CONTACT}, and a person looks at it again.`;
