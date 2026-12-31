import { AccessToken, TrackSource } from 'livekit-server-sdk';

import type { VoicePass } from '@pawfire/shared';

/** How long a pass lets someone into the voice chat, in seconds. Nobody lets those be heard who aren't at the camp. */
const LASTS = 24 * 60 * 60;
/** The same for those who listen without being seen. */
const LASTS_UNSEEN = 60 * 60;

/** What the voice chats are called at the voice server: that of a camp, by its id as its code can change, and that of a party. */
export const campRoom = (id: string | null) => id ?? 'everyone';
export const partyRoom = (party: string) => `party-${party}`;

/** Lets players talk at a LiveKit server, which passes on their voices. Null without one. */
export function setUpVoice({ LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET }: Record<string, string | undefined>) {
  if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) return null;
  return {
    /**
     * What a player's browser needs to talk in a room, where they go by `id`. Whoever `listensOnly` has no account to do
     * so, and others may not talk for now. Players only let those hear them whom they see close by. Whoever is `unseen`
     * hears them without that, which the voice server only does for what it calls recorders. The others there aren't told
     * about them, nor about those who are `hidden` and hear nobody.
     */
    async passFor(
      id: string,
      room: string,
      { listensOnly = false, mayTalk = true, unseen = false, hidden = false } = {},
    ): Promise<VoicePass> {
      const ttl = unseen ? LASTS_UNSEEN : LASTS;
      const token = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, { identity: id, ttl });
      token.addGrant({
        roomJoin: true,
        room,
        canPublish: mayTalk && !listensOnly && !unseen && !hidden,
        canPublishSources: [TrackSource.MICROPHONE],
        canPublishData: false,
        canSubscribe: true,
        ...((unseen || hidden) && { hidden: true }),
        ...(unseen && { recorder: true }),
      });
      return { url: LIVEKIT_URL, token: await token.toJwt(), listensOnly: listensOnly || unseen || hidden, unseen };
    },
  };
}
