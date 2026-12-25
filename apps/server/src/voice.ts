import { AccessToken, TrackSource } from 'livekit-server-sdk';

/** How long a pass lets someone into the voice chat, in seconds. Nobody lets those be heard who aren't at the camp. */
const LASTS = 24 * 60 * 60;

/** Lets players talk at a LiveKit server, which passes on their voices. Null without one. */
export function setUpVoice({ LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET }: Record<string, string | undefined>) {
  if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) return null;
  return {
    /** What a player's browser needs to talk at a camp, which goes by its code, or null for everyone's. */
    async passFor(player: string, camp: string | null) {
      const token = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, { identity: player, ttl: LASTS });
      token.addGrant({
        roomJoin: true,
        room: camp ?? 'everyone',
        canPublish: true,
        canPublishSources: [TrackSource.MICROPHONE],
        canPublishData: false,
        canSubscribe: true,
      });
      return { url: LIVEKIT_URL, token: await token.toJwt() };
    },
  };
}
