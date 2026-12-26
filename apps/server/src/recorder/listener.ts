import { AudioStream, Room, RoomEvent, TrackKind } from '@livekit/rtc-node';
import { AccessToken, RoomServiceClient } from 'livekit-server-sdk';

import { nameOf, type Asked, type Recorded } from './messages';
import { RATE, toWav, Voices } from './voices';

/**
 * A program of its own, which the game server starts: it's in every voice chat without anyone seeing it, and remembers
 * the last minute of what's said there. If it fails, the game goes on.
 */
const { LIVEKIT_URL: url = '', LIVEKIT_API_KEY: key, LIVEKIT_API_SECRET: secret } = Bun.env;

/** How often it looks for new voice chats, in ms. */
const LOOK = 2000;
/** How long nobody has to be in one for it to leave, in ms. */
const ALONE = 10_000;
/** How much of a voice comes at once, in ms. */
const FRAME = 100;

const voices = new Voices();
const service = new RoomServiceClient(url, key, secret);
/** Those it's in, by their names, and since when it's alone there. */
const rooms = new Map<string, { room: Room; aloneSince: number | null }>();

async function passFor(room: string) {
  const token = new AccessToken(key, secret, { identity: 'recorder' });
  // Players only let those hear them whom they see close by, unless it's what the voice server calls a recorder
  token.addGrant({ roomJoin: true, room, canPublish: false, canSubscribe: true, hidden: true, recorder: true });
  return token.toJwt();
}

async function join(name: string) {
  const room = new Room();
  rooms.set(name, { room, aloneSince: null });
  room
    .on(RoomEvent.TrackSubscribed, (track, _, { identity }) => {
      if (track.kind === TrackKind.KIND_AUDIO)
        void listen(
          new AudioStream(track, { sampleRate: RATE, numChannels: 1, frameSizeMs: FRAME }),
          nameOf({ room: name, identity }),
        );
    })
    .on(RoomEvent.ParticipantDisconnected, ({ identity }) => voices.forget(nameOf({ room: name, identity })))
    // It comes back the next time it looks
    .on(RoomEvent.Disconnected, () => rooms.get(name)?.room === room && rooms.delete(name));
  try {
    await room.connect(url, await passFor(name), { autoSubscribe: true, dynacast: false });
  } catch (error) {
    rooms.delete(name);
    throw error;
  }
}

async function listen(stream: AudioStream, who: string) {
  // A copy, as the next one may come in the same place
  for await (const { data } of stream) voices.hear(who, data.slice());
}

async function look() {
  const now = performance.now();
  for (const [name, one] of rooms) {
    if (one.room.remoteParticipants.size) one.aloneSince = null;
    else if (now - (one.aloneSince ??= now) > ALONE) {
      rooms.delete(name);
      await one.room.disconnect();
    }
  }
  for (const { name } of await service.listRooms()) {
    if (rooms.has(name)) continue;
    // Without anyone in it, it would only keep the room from closing
    const there = await service.listParticipants(name);
    if (there.some(({ permission }) => !permission?.hidden)) await join(name);
  }
}

const failed = (error: unknown) => console.error('Recording the voice chat:', error);

/** One after the other, as it may take longer than usual. */
async function goOn() {
  await look().catch(failed);
  for (const { id, sound } of voices.goOn()) {
    const recorded: Recorded = { report: id, sound: sound && toWav(sound) };
    process.send?.(recorded);
  }
  setTimeout(() => void goOn(), LOOK);
}

process.on('message', ({ report, whom }: Asked) => voices.report(report, whom.map(nameOf)));
// Without the game, nothing is left to do
process.on('disconnect', () => process.exit());
process.on('unhandledRejection', failed);
void goOn();
