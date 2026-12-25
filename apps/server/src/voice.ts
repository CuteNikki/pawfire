import { AccessToken, TrackSource } from 'livekit-server-sdk';

/** How long a pass lets someone into the voice chat, in seconds. Nobody lets those be heard who aren't at the camp. */
const LASTS = 24 * 60 * 60;

/** Lets players talk at a LiveKit server, which passes on their voices. Null without one. */
export function setUpVoice({ LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET }: Record<string, string | undefined>) {
  if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) return null;
  return {
    /** What a player's browser needs to talk in a room, where they go by `id`, or only to listen. */
    async passFor(id: string, room: string, mayTalk = true) {
      const token = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, { identity: id, ttl: LASTS });
      token.addGrant({
        roomJoin: true,
        room,
        canPublish: mayTalk,
        canPublishSources: [TrackSource.MICROPHONE],
        canPublishData: false,
        canSubscribe: true,
      });
      return { url: LIVEKIT_URL, token: await token.toJwt() };
    },
  };
}
