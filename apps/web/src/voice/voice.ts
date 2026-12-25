import type { RemoteTrackPublication, Room } from 'livekit-client';

import { relationTo } from '../friends';
import { mouse } from '../mouse';
import type { Settings } from '../settings';
import { addLine, useStore } from '../store';
import { whoIsNear, type Ears } from './hearing';
import { Meter, VoiceSound, type Heard } from './sound';

/** What lets the player into the voice chat of a camp. */
interface Pass {
  url: string;
  token: string;
}

/** Where everyone is. */
export interface Places {
  ears: Ears;
  others: Map<string, { x: number; y: number; z: number }>;
}

/** How often it looks who is where, in ms. */
const STEP = 100;
/** How long the microphone stays on after the player lets go of the key, in ms, for the end of the last word. */
const RELEASE = 200;
/** When to try again after the voice server was gone, in ms. */
const AGAIN = 10_000;

/** Voices of those who are close, which get quieter the further away they are. Others aren't even sent. */
export class Voice {
  private pass: Pass | null = null;
  private room: Room | null = null;
  private context: AudioContext | null = null;
  private sounds = new Map<string, VoiceSound>();
  /** Those the player talks with, and hears. */
  private near = new Set<string>();
  private heard = new Set<string>();
  /** The player's own voice, once there's a microphone. */
  private own: Meter | null = null;
  /** Whether the microphone should be on, and whether it is. */
  private wanted = false;
  private isOn = false;
  private changing = false;
  private releasing: ReturnType<typeof setTimeout> | undefined;
  private again: ReturnType<typeof setTimeout> | undefined;
  private steps: ReturnType<typeof setInterval>;
  private unsubscribe: () => void;

  constructor(
    private places: () => Places,
    /** Shows whose microphone is on, by their ids, and what comes out of it. */
    private show: (id: string, heard: Heard | null) => void,
  ) {
    this.steps = setInterval(() => this.step(), STEP);
    this.unsubscribe = useStore.subscribe(({ settings }, before) => {
      if (settings !== before.settings) this.change(settings, before.settings);
    });
  }

  private get settings() {
    return useStore.getState().settings;
  }

  private get volume() {
    return this.settings.voiceVolume / 100;
  }

  private change(settings: Settings, before: Settings) {
    if (settings.voice !== before.voice) {
      if (settings.voice) void this.connect();
      else this.disconnect();
    }
    if (settings.microphone !== before.microphone) this.setMicrophone(settings.microphone === 'open');
    if (settings.voiceVolume !== before.voiceVolume)
      for (const sound of this.sounds.values()) sound.volume = this.volume;
  }

  /** The player came to a camp, or came back to it. */
  enter(pass: Pass) {
    this.disconnect();
    this.pass = pass;
    useStore.setState({ hasVoice: true });
    void this.connect();
  }

  leave() {
    this.disconnect();
    this.pass = null;
    useStore.setState({ hasVoice: false });
  }

  private async connect() {
    const { pass } = this;
    clearTimeout(this.again);
    if (!pass || !this.settings.voice || this.room) return;
    // Only for those who use it, as it's a lot
    const { Room, RoomEvent, setLogLevel, Track } = await import('livekit-client');
    if (pass !== this.pass || !this.settings.voice || this.room) return;
    setLogLevel('warn');
    const room = new Room();
    this.room = room;
    room
      .on(RoomEvent.TrackSubscribed, ({ kind, mediaStreamTrack }, _, { identity }) => {
        if (kind !== Track.Kind.Audio) return;
        this.context ??= new AudioContext();
        this.silence(identity);
        this.sounds.set(identity, new VoiceSound(this.context, mediaStreamTrack, this.volume));
      })
      .on(RoomEvent.TrackUnsubscribed, (_, __, { identity }) => this.silence(identity))
      .on(RoomEvent.Disconnected, () => {
        if (room !== this.room) return;
        this.disconnect();
        this.again = setTimeout(() => void this.connect(), AGAIN);
      });
    try {
      await room.connect(pass.url, pass.token, { autoSubscribe: false });
    } catch (error) {
      if (room !== this.room) return;
      console.warn('Voice chat:', error);
      this.disconnect();
      this.again = setTimeout(() => void this.connect(), AGAIN);
      return;
    }
    if (room !== this.room) return;
    // Nobody hears the player before it's clear who is close
    this.near = new Set();
    this.allow(room);
    useStore.setState({ voice: 'on' });
    if (this.settings.microphone === 'open') this.setMicrophone(true);
  }

  private disconnect() {
    clearTimeout(this.again);
    clearTimeout(this.releasing);
    const { room } = this;
    this.room = null;
    for (const id of this.sounds.keys()) this.silence(id);
    const { you } = useStore.getState();
    if (you) this.show(you, null);
    this.own?.dispose();
    this.own = null;
    this.wanted = this.isOn = false;
    this.near.clear();
    this.heard.clear();
    useStore.setState({ voice: 'off', microphoneOn: false });
    void room?.disconnect();
  }

  private silence(id: string) {
    this.sounds.get(id)?.dispose();
    if (this.sounds.delete(id)) this.show(id, null);
  }

  /** Only those who are close get the player's voice from the server, whatever their browser asks for. */
  private allow(room: Room) {
    const allowed = [...this.near].map((participantIdentity) => ({ participantIdentity, allowAll: true }));
    room.localParticipant.setTrackSubscriptionPermissions(false, allowed);
  }

  private step() {
    const { room } = this;
    if (!room || useStore.getState().voice !== 'on') return;
    const { ears, others } = this.places();
    const { friends, muted, you } = useStore.getState();
    const present = [...others].filter(([id]) => relationTo(id, friends) !== 'blocked');
    const near = whoIsNear(ears, present, this.near);
    const isSame = near.size === this.near.size && near.isSubsetOf(this.near);
    this.near = near;
    if (!isSame) this.allow(room);

    this.heard = new Set([...near].filter((id) => !muted[id]));
    const open = new Set<string>();
    for (const { identity, trackPublications } of room.remoteParticipants.values())
      for (const publication of trackPublications.values()) {
        this.listen(publication, this.heard.has(identity));
        if (!publication.isMuted) open.add(identity);
      }
    const now = performance.now();
    for (const [id, sound] of this.sounds) {
      const at = others.get(id);
      if (at) sound.move(ears, at);
      this.show(id, open.has(id) ? sound.meter.read(now) : null);
    }
    if (you && this.own) this.show(you, this.isOn ? this.own.read(now) : null);
  }

  private listen(publication: RemoteTrackPublication, on: boolean) {
    if (publication.isDesired !== on) publication.setSubscribed(on);
  }

  /** The player holds the key to talk, or lets go of it. With an open microphone it goes off and on instead. */
  press(down: boolean) {
    if (this.settings.microphone === 'open') {
      if (down) this.toggle();
      return;
    }
    clearTimeout(this.releasing);
    if (down) this.setMicrophone(true);
    else this.releasing = setTimeout(() => this.setMicrophone(false), RELEASE);
  }

  /** For those without keys. */
  toggle() {
    this.setMicrophone(!this.wanted);
  }

  private setMicrophone(on: boolean) {
    this.wanted = on && this.room !== null;
    void this.applyMicrophone();
  }

  /** One change at a time, as the player may let go of the key while their browser still asks them. */
  private async applyMicrophone() {
    const { room } = this;
    if (this.changing || !room) return;
    this.changing = true;
    try {
      while (room === this.room && this.isOn !== this.wanted) {
        const on = this.wanted;
        // To answer the browser's question
        const giveBack = on && !this.own ? mouse.lend() : null;
        try {
          const publication = await room.localParticipant.setMicrophoneEnabled(on);
          if (room !== this.room) break;
          this.isOn = on;
          const track = publication?.track?.mediaStreamTrack;
          if (track && !this.own) {
            this.context ??= new AudioContext();
            this.own = new Meter(this.context.createMediaStreamSource(new MediaStream([track])));
          }
          useStore.setState({ microphoneOn: on });
        } finally {
          giveBack?.();
        }
      }
    } catch (error) {
      console.warn('Microphone:', error);
      this.wanted = this.isOn;
      addLine(null, "There's no microphone, or your browser doesn't let the game use it", 'error');
    }
    this.changing = false;
    // They went to another camp meanwhile
    if (room !== this.room) void this.applyMicrophone();
  }

  dispose() {
    this.leave();
    clearInterval(this.steps);
    this.unsubscribe();
    void this.context?.close();
  }
}
