/** What friends get to see: the camp someone is at, only that they are online, or nothing. */
export const SEEN = ['camp', 'online', 'nothing'] as const;
/** Whose whispers someone gets. */
export const WHISPERERS = ['everyone', 'friends', 'nobody'] as const;

/** What others can see of someone and ask of them. */
export interface Privacy {
  /** Those at the same camp always see them, and so do those they have invited there. */
  seen: (typeof SEEN)[number];
  whispers: (typeof WHISPERERS)[number];
  friendRequests: boolean;
  campInvites: boolean;
  partyInvites: boolean;
}

export const DEFAULT_PRIVACY: Privacy = {
  seen: 'camp',
  whispers: 'everyone',
  friendRequests: true,
  campInvites: true,
  partyInvites: true,
};

const SWITCHES = ['friendRequests', 'campInvites', 'partyInvites'] as const;

/** Only what is part of it, and makes sense. */
export function parsePrivacyChanges(value: unknown): Partial<Privacy> {
  const changes: Partial<Privacy> = {};
  if (typeof value !== 'object' || value === null) return changes;
  const sent = value as Record<string, unknown>;
  const seen = SEEN.find((one) => one === sent['seen']);
  const whispers = WHISPERERS.find((one) => one === sent['whispers']);
  if (seen) changes.seen = seen;
  if (whispers) changes.whispers = whispers;
  for (const name of SWITCHES) {
    const isOn = sent[name];
    if (typeof isOn === 'boolean') changes[name] = isOn;
  }
  return changes;
}

/** What was saved, which may be from before there was all of it. */
export const parsePrivacy = (value: unknown): Privacy => ({ ...DEFAULT_PRIVACY, ...parsePrivacyChanges(value) });
