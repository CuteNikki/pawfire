import type { LocalTrackPublication, Room } from 'livekit-client';

import { addLine, useStore } from '../store';
import type { Microphone } from './microphone';
import { VoiceSound, type Heard } from './sound';

/** Those close by, or the player's party. */
export type ChannelKind = 'near' | 'party';

/** What lets the player into a voice chat. */
export interface Pass {
  url: string;
  token: string;
}

/** Who gets the player's voice, and whose they want to hear. */
export interface Company {
  talksTo: ReadonlySet<string>;
  hears: ReadonlySet<string>;
}

/** The settings each of them has for itself. */
const MODES = { near: 'microphone', party: 'partyMicrophone' } as const;
const VOLUMES = { near: 'voiceVolume', party: 'partyVolume' } as const;

/** How long the microphone stays on after the player lets go of the key, in ms, for the end of the last word. */
const RELEASE = 200;
/** When to try again after the voice server was gone, in ms. */
const AGAIN = 10_000;

/** One voice chat the player is in. */
export class Channel {
  readonly sounds = new Map<string, VoiceSound>();
  private pass: Pass | null = null;
  private room: Room | null = null;
  private isConnected = false;
  private talksTo: ReadonlySet<string> = new Set();
  /** What of the microphone goes out here, once the player has talked. */
  private sent: { publication: LocalTrackPublication; track: MediaStreamTrack } | null = null;
  /** Whether the microphone should be on, and whether it is. */
  private wanted = false;
  isOn = false;
  private changing = false;
  private releasing: ReturnType<typeof setTimeout> | undefined;
  private again: ReturnType<typeof setTimeout> | undefined;

  constructor(
    private kind: ChannelKind,
    private microphone: Microphone,
    private context: () => AudioContext,
  ) {}

  private get settings() {
    const { settings } = useStore.getState();
    const { voice, [MODES[this.kind]]: mode, [VOLUMES[this.kind]]: percent } = settings;
    return { voice, mode, volume: percent / 100 };
  }

  /** Whether it's connected, or about to be. */
  get isOpen() {
    return this.room !== null;
  }

  private tell() {
    const { kind, pass, isConnected, isOn } = this;
    useStore.setState(({ channels }) => ({ channels: { ...channels, [kind]: pass && { isConnected, isOn } } }));
  }

  /** The player changed something in the settings. */
  update() {
    const { voice, mode, volume } = this.settings;
    if (!voice) this.disconnect();
    else if (!this.room) void this.connect();
    for (const sound of this.sounds.values()) sound.volume = volume;
    if (this.isConnected && mode !== this.mode) this.setMicrophone(mode === 'open');
    this.mode = mode;
  }
  private mode: 'push' | 'open' = 'push';

  enter(pass: Pass) {
    this.disconnect();
    this.pass = pass;
    this.tell();
    void this.connect();
  }

  leave() {
    this.disconnect();
    this.pass = null;
    this.tell();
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
    const tryAgain = () => {
      this.disconnect();
      this.again = setTimeout(() => void this.connect(), AGAIN);
    };
    room
      .on(RoomEvent.TrackSubscribed, ({ kind, mediaStreamTrack }, _, { identity }) => {
        if (kind !== Track.Kind.Audio) return;
        this.silence(identity);
        const sound = new VoiceSound(this.context(), mediaStreamTrack, this.settings.volume, this.kind === 'near');
        this.sounds.set(identity, sound);
      })
      .on(RoomEvent.TrackUnsubscribed, (_, __, { identity }) => this.silence(identity))
      .on(RoomEvent.Disconnected, () => room === this.room && tryAgain());
    try {
      await room.connect(pass.url, pass.token, { autoSubscribe: false });
    } catch (error) {
      if (room !== this.room) return;
      console.warn('Voice chat:', error);
      tryAgain();
      return;
    }
    if (room !== this.room) return;
    // Nobody hears the player before it's clear who is there
    this.allow(new Set());
    this.isConnected = true;
    this.tell();
    this.mode = this.settings.mode;
    if (this.mode === 'open') this.setMicrophone(true);
  }

  private disconnect() {
    clearTimeout(this.again);
    clearTimeout(this.releasing);
    const { room, sent } = this;
    this.room = this.sent = null;
    for (const id of this.sounds.keys()) this.silence(id);
    this.wanted = this.isOn = this.isConnected = false;
    this.talksTo = new Set();
    this.tell();
    sent?.track.stop();
    void room?.disconnect();
  }

  private silence(id: string) {
    this.sounds.get(id)?.dispose();
    this.sounds.delete(id);
  }

  /** Only these get the player's voice from the server, whatever others' browsers ask for. */
  private allow(talksTo: ReadonlySet<string>) {
    this.talksTo = talksTo;
    const allowed = [...talksTo].map((participantIdentity) => ({ participantIdentity, allowAll: true }));
    this.room?.localParticipant.setTrackSubscriptionPermissions(false, allowed);
  }

  /** Keeps up with who is there. Returns those whose microphone is on, and what comes out of it. */
  step({ talksTo, hears }: Company, now: number) {
    const heard = new Map<string, Heard>();
    if (!this.room || !this.isConnected) return heard;
    if (talksTo.size !== this.talksTo.size || [...talksTo].some((id) => !this.talksTo.has(id))) this.allow(talksTo);
    for (const { identity, trackPublications } of this.room.remoteParticipants.values()) {
      const isHeard = hears.has(identity);
      for (const publication of trackPublications.values()) {
        if (publication.isDesired !== isHeard) publication.setSubscribed(isHeard);
        const sound = this.sounds.get(identity);
        if (sound && !publication.isMuted) heard.set(identity, sound.meter.read(now));
      }
    }
    return heard;
  }

  /** The player holds the key to talk, or lets go of it. With an open microphone it goes off and on instead. */
  press(down: boolean) {
    if (this.settings.mode === 'open') {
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
    this.wanted = on && this.isConnected;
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
        if (!on) await this.sent?.publication.mute();
        else if (this.sent) await this.sent.publication.unmute();
        else await this.send(room);
        if (room !== this.room) break;
        this.isOn = on;
        this.tell();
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

  private async send(room: Room) {
    const { Track } = await import('livekit-client');
    const track = await this.microphone.take();
    // They left while their browser asked them
    if (room !== this.room) {
      track.stop();
      return;
    }
    // It was unplugged. The next time, there may be another one.
    track.addEventListener('ended', () => {
      if (this.sent?.track !== track) return;
      this.sent = null;
      this.wanted = this.isOn = false;
      this.tell();
      void room.localParticipant.unpublishTrack(track);
    });
    const publication = await room.localParticipant.publishTrack(track, { source: Track.Source.Microphone });
    if (room === this.room) this.sent = { publication, track };
    else track.stop();
  }
}
