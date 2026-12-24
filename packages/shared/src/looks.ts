/** The fur colors a player can pick. The client decides what each looks like. */
export const FURS = ['ginger', 'cream', 'smoke', 'cocoa', 'midnight', 'rose'] as const;
export type Fur = (typeof FURS)[number];

export const EMOTES = ['wave', 'cheer', 'laugh', 'dance', 'sit'] as const;
export type Emote = (typeof EMOTES)[number];

/** How long an emote plays, in seconds. The ones without a time go on until the player moves. */
export const EMOTE_SECONDS: Record<Emote, number | null> = {
  wave: 2.2,
  cheer: 2.2,
  laugh: 2.4,
  dance: null,
  sit: null,
};
