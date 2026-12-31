/** What friends and those in the same party get to see: the camp someone is at, only that they are online, or nothing. */
export const SEEN = ['camp', 'online', 'nothing'] as const;
/** From whom someone wants something. */
export const SENDERS = ['everyone', 'friends', 'nobody'] as const;
export type Senders = (typeof SENDERS)[number];

/** What others can see of someone and ask of them. */
export interface Privacy {
  /** Those at the same camp always see them, and so do those they have invited there. */
  seen: (typeof SEEN)[number];
  whispers: Senders;
  partyInvites: Senders;
  friendRequests: boolean;
  campInvites: boolean;
}

export const DEFAULT_PRIVACY: Privacy = {
  seen: 'camp',
  whispers: 'everyone',
  partyInvites: 'everyone',
  friendRequests: true,
  campInvites: true,
};

const FROM = ['whispers', 'partyInvites'] as const;
const SWITCHES = ['friendRequests', 'campInvites'] as const;

/** Only what is part of it, and makes sense. */
export function parsePrivacyChanges(value: unknown): Partial<Privacy> {
  const changes: Partial<Privacy> = {};
  if (typeof value !== 'object' || value === null) return changes;
  const sent = value as Record<string, unknown>;
  const seen = SEEN.find((one) => one === sent['seen']);
  if (seen) changes.seen = seen;
  for (const name of FROM) {
    const senders = SENDERS.find((one) => one === sent[name]);
    if (senders) changes[name] = senders;
  }
  for (const name of SWITCHES) {
    const isOn = sent[name];
    if (typeof isOn === 'boolean') changes[name] = isOn;
  }
  return changes;
}

/** What was saved, which may be from before there was all of it. */
export const parsePrivacy = (value: unknown): Privacy => ({ ...DEFAULT_PRIVACY, ...parsePrivacyChanges(value) });
