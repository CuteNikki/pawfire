/**
 * Voice chat for the Godot version in the browser: what Pawfire does, with its own code for where voices come from. Godot
 * says who is where, and gets back who talks.
 */
import { Room, RoomEvent, setLogLevel, Track, type LocalTrackPublication } from 'livekit-client';

import { closest, GETS, SENDS, whoIsNear, type Ears, type Point } from '../../../pawfire/apps/game/src/voice/hearing';
import { VoiceSound } from '../../../pawfire/apps/game/src/voice/sound';

const DISTANCE = 20;
const SMOOTH = 8;

let room: Room | null = null;
let state = 'off';
let sent: LocalTrackPublication | null = null;
let wanted = false;
let isOn = false;
let changing = false;
let [from, to] = [new Set<string>(), new Set<string>()];
/** Whom the server gives the player's voice, which is everyone until it's told. */
let allowed: string | null = null;
const voices = new Map<string, VoiceSound>();

function silence(id: string) {
  voices.get(id)?.dispose();
  voices.delete(id);
}

function leave() {
  const before = room;
  room = sent = null;
  wanted = isOn = false;
  state = 'off';
  allowed = null;
  for (const id of voices.keys()) silence(id);
  void before?.disconnect();
}

async function join(url: string, token: string) {
  leave();
  setLogLevel('warn');
  const mine = (room = new Room());
  state = 'connecting';
  mine
    .on(RoomEvent.TrackSubscribed, ({ kind, mediaStreamTrack }, _, { identity }) => {
      if (kind !== Track.Kind.Audio) return;
      silence(identity);
      voices.set(identity, new VoiceSound(mediaStreamTrack, { volume: 1, isSilenced: false, silentAt: DISTANCE }));
    })
    .on(RoomEvent.TrackUnsubscribed, ({ mediaStreamTrack }, _, { identity }) => {
      if (voices.get(identity)?.track === mediaStreamTrack) silence(identity);
    })
    .on(RoomEvent.Disconnected, () => {
      if (mine === room) state = 'lost';
    });
  try {
    await mine.connect(url, token, { autoSubscribe: false });
    if (mine === room) state = 'ready';
  } catch (error) {
    if (mine === room) state = `failed: ${error instanceof Error ? error.message : error}`;
  }
}

/** One change at a time, as the player may let go while their browser still asks them. */
async function apply() {
  const mine = room;
  if (changing || !mine || state !== 'ready') return;
  changing = true;
  try {
    while (mine === room && isOn !== wanted) {
      const on = wanted;
      if (sent) await (on ? sent.unmute() : sent.mute());
      else if (on) {
        const stream = await navigator.mediaDevices.getUserMedia({
          audio: { echoCancellation: true, noiseSuppression: false, autoGainControl: true },
        });
        const [track] = stream.getAudioTracks();
        if (track) sent = await mine.localParticipant.publishTrack(track, { source: Track.Source.Microphone });
      }
      isOn = on;
    }
  } catch (error) {
    wanted = isOn = false;
    state = `no microphone: ${error instanceof Error ? error.message : error}`;
    setTimeout(() => {
      if (mine === room) state = 'ready';
    }, 5000);
  }
  changing = false;
}

/** Called ten times a second with where everyone is, as JSON. Returns the state and how loud those are who talk. */
function step(places: string) {
  const { ears, others } = JSON.parse(places) as { ears: Ears; others: Record<string, [number, number, number]> };
  const talking: Record<string, number> = {};
  if (room && state !== 'connecting' && state !== 'lost') {
    const all = Object.entries(others).map(([id, [x, y, z]]): [string, Point] => [id, { x, y, z }]);
    from = whoIsNear(ears, all, from, DISTANCE, GETS);
    to = whoIsNear(ears, all, to, DISTANCE, SENDS);
    const now = [...to].toSorted().join(' ');
    if (now !== allowed) {
      allowed = now;
      const who = [...to].map((participantIdentity) => ({ participantIdentity, allowAll: true }));
      room.localParticipant.setTrackSubscriptionPermissions(false, who);
    }
    const time = performance.now();
    const at = new Map(all);
    for (const { identity, trackPublications } of room.remoteParticipants.values()) {
      for (const publication of trackPublications.values()) {
        const isHeard = from.has(identity);
        if (publication.isDesired !== isHeard) publication.setSubscribed(isHeard);
        const heard = !publication.isMuted && voices.get(identity)?.meter.read(time);
        if (heard && heard.talks) talking[identity] = heard.level;
      }
    }
    const smooth = closest(ears, all.filter(([id]) => id in talking), SMOOTH);
    for (const [id, voice] of voices) {
      const place = at.get(id);
      if (place) voice.move(ears, place, smooth.has(id));
    }
  }
  return JSON.stringify({ state, isOn, talking });
}

const press = (down: boolean) => {
  wanted = down;
  void apply();
};
Object.assign(window, { pawfireVoice: { join: (url: string, token: string) => void join(url, token), leave, press, step } });
