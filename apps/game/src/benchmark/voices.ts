import type { Room } from 'livekit-client';

import { createRandom } from '@campfire/shared';
import { sounds } from '@/sound/sounds';
import type { Channel } from '@/voice/channel';

/** Has everyone say the same in every run. */
const SEED = 5;
/** How many different voices there are, and how long each of them talks until it says the same again, in seconds. */
const KINDS = 8;
const LENGTH = 4;
/** How low and how high they are, in Hz, how many overtones they have, and how loud all of that is. */
const PITCH = { low: 100, high: 240 };
const OVERTONES = 6;
const LOUD = 0.2;
/** How many syllables there are in a second, and how many of them are said. The others are pauses. */
const SYLLABLES = 5;
const SAID = 0.8;
/** How long they may take to connect, in ms. */
const PATIENCE = 5000;

/** Something as loud, as high and as uneven as someone who talks. */
function makeVoice(context: AudioContext, random: () => number) {
  const { sampleRate } = context;
  const buffer = new AudioBuffer({ length: LENGTH * sampleRate, sampleRate });
  const samples = buffer.getChannelData(0);
  const pitch = PITCH.low + random() * (PITCH.high - PITCH.low);
  const said = Array.from({ length: LENGTH * SYLLABLES }, () => random() < SAID);
  for (let i = 0; i < samples.length; i++) {
    const time = i / sampleRate;
    if (!said[Math.floor(time * SYLLABLES)]) continue;
    const swell = Math.sin(((time * SYLLABLES) % 1) * Math.PI);
    let wave = 0;
    for (let tone = 1; tone <= OVERTONES; tone++) wave += Math.sin(time * pitch * tone * Math.PI * 2) / tone;
    samples[i] = wave * swell * LOUD;
  }
  return buffer;
}

/** Has both ends of a connection find each other. */
async function connect(from: RTCPeerConnection, to: RTCPeerConnection) {
  from.onicecandidate = ({ candidate }) => void to.addIceCandidate(candidate ?? undefined);
  to.onicecandidate = ({ candidate }) => void from.addIceCandidate(candidate ?? undefined);
  const connected = new Promise<void>((done, fail) => {
    setTimeout(() => fail(new Error("The voices couldn't connect")), PATIENCE);
    to.onconnectionstatechange = () => to.connectionState === 'connected' && done();
  });
  await from.setLocalDescription();
  if (from.localDescription) await to.setRemoteDescription(from.localDescription);
  await to.setLocalDescription();
  if (to.localDescription) await from.setRemoteDescription(to.localDescription);
  await connected;
}

/**
 * Others who talk, without a voice server. There are only a few voices for all of them, as each one has to be sent
 * from here too, which the game never does. They come out of a real connection, though: browsers handle sounds that a
 * page makes in another way, and a lot slower. So everything is like in the game, but for receiving and decoding.
 */
export class Voices {
  private constructor(
    private tracks: readonly MediaStreamTrack[],
    private sources: readonly AudioBufferSourceNode[],
    private ends: readonly RTCPeerConnection[],
  ) {}

  static async make() {
    const { context } = sounds;
    const random = createRandom(SEED);
    const [from, to] = [new RTCPeerConnection(), new RTCPeerConnection()];
    const sources = Array.from({ length: KINDS }, () => {
      const source = new AudioBufferSourceNode(context, { buffer: makeVoice(context, random), loop: true });
      const out = new MediaStreamAudioDestinationNode(context, { channelCount: 1 });
      source.connect(out);
      for (const track of out.stream.getAudioTracks()) from.addTrack(track);
      source.start();
      return source;
    });
    const tracks: MediaStreamTrack[] = [];
    to.ontrack = ({ track }) => tracks.push(track);
    const voices = new Voices(tracks, sources, [from, to]);
    try {
      await connect(from, to);
    } catch (error) {
      voices.end();
      throw error;
    }
    return voices;
  }

  /** From now on the game gets these from everyone with one of the `ids`, and does what it does with real ones. */
  fill(channel: Channel, ids: readonly string[]) {
    const others = ids.map((identity, i) => {
      const track = this.tracks[i % this.tracks.length];
      const publication = {
        isMuted: false,
        isDesired: false,
        setSubscribed(on: boolean) {
          this.isDesired = on;
          if (on && track) channel['hear'](identity, track);
          else channel['silence'](identity);
        },
      };
      return [identity, { identity, trackPublications: new Map([['voice', publication]]) }] as const;
    });
    const room = {
      remoteParticipants: new Map(others),
      localParticipant: { setTrackSubscriptionPermissions: () => {} },
      disconnect: async () => {},
    };
    channel['room'] = room as unknown as Room;
    channel['isConnected'] = true;
  }

  end() {
    for (const source of this.sources) source.stop();
    for (const end of this.ends) end.close();
  }
}
