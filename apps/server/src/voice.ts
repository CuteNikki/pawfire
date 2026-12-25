import { AccessToken, TrackSource } from 'livekit-server-sdk';

import type { VoicePass } from '@campfire/shared';

/** How long a pass lets someone into the voice chat, in seconds. Nobody lets those be heard who aren't at the camp. */
const LASTS = 24 * 60 * 60;

/** Lets players talk at a LiveKit server, which passes on their voices. Null without one. */
export function setUpVoice({ LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET }: Record<string, string | undefined>) {
  if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) return null;
  return {
    /**
     * What a player's browser needs to talk in a room, where they go by `id`. Whoever `listensOnly` has no account to do
     * so, and others may not talk for now.
     */
    async passFor(id: string, room: string, { listensOnly = false, mayTalk = true } = {}): Promise<VoicePass> {
      const token = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, { identity: id, ttl: LASTS });
      token.addGrant({
        roomJoin: true,
        room,
        canPublish: mayTalk && !listensOnly,
        canPublishSources: [TrackSource.MICROPHONE],
        canPublishData: false,
        canSubscribe: true,
      });
      return { url: LIVEKIT_URL, token: await token.toJwt(), listensOnly };
    },
  };
}
