import type { LocalTrackPublication, Room } from 'livekit-client';

import type { VoicePass } from '@campfire/shared';

import { sounds } from '../sound/sounds';
import { addLine, useStore } from '../store';
import { volumeOf } from '../volumes';
import type { Microphone } from './microphone';
import { VoiceSound, type Heard } from './sound';

/** Those close by, or the player's party. */
export type ChannelKind = 'near' | 'party';

/** The settings each of them has for itself. */
const MODES = { near: 'microphone', party: 'partyMicrophone' } as const;
const VOLUMES = { near: 'voiceVolume', party: 'partyVolume' } as const;

const isSilenced = (id: string) => id in useStore.getState().muted;

/** How long the microphone stays on after the player lets go of the key, in ms, for the end of the last word. */
const RELEASE = 200;
/** When to try again after the voice server was gone, in ms. */
const AGAIN = 10_000;

/** One voice chat the player is in. */
export class Channel {
  readonly sounds = new Map<string, VoiceSound>();
  private pass: VoicePass | null = null;
  private room: Room | null = null;
  private isConnected = false;
  /** Who gets the player's voice. */
  private others: ReadonlySet<string> = new Set();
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
  ) {}

  private get settings() {
    const { settings } = useStore.getState();
    const { voice, hearsUntil, [MODES[this.kind]]: mode, [VOLUMES[this.kind]]: percent } = settings;
    return { voice, mode, volume: percent / 100, silentAt: this.kind === 'near' ? hearsUntil : null };
  }

  /** How loud someone is, from 0 for not at all. */
  private volumeFor(id: string) {
    return this.settings.volume * (volumeOf(id, useStore.getState()) / 100);
  }

  /** Whether it's connected, or about to be. */
  get isOpen() {
    return this.room !== null;
  }

  private tell() {
    const { kind, pass, isConnected, isOn } = this;
    const state = pass && { isConnected, isOn, listensOnly: pass.listensOnly, unseen: pass.unseen };
    useStore.setState(({ channels }) => ({ channels: { ...channels, [kind]: state } }));
  }

  /** The player changed something in the settings. */
  update() {
    const { voice, mode, silentAt } = this.settings;
    if (!voice) this.disconnect();
    else if (!this.room) void this.connect();
    if (silentAt) for (const sound of this.sounds.values()) sound.silentAt = silentAt;
    if (this.isConnected && mode !== this.mode) this.setMicrophone(mode === 'open');
    this.mode = mode;
  }
  private mode: 'push' | 'open' = 'push';

  enter(pass: VoicePass) {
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
        if (kind === Track.Kind.Audio) this.hear(identity, mediaStreamTrack);
      })
      .on(RoomEvent.TrackUnsubscribed, ({ mediaStreamTrack }, _, { identity }) => {
        // Another one of theirs may have come already, if they opened their microphone anew
        if (this.sounds.get(identity)?.track === mediaStreamTrack) this.silence(identity);
      })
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
    this.others = new Set();
    this.tell();
    sent?.track.stop();
    void room?.disconnect();
  }

  /** Someone's voice comes from now on. */
  private hear(id: string, track: MediaStreamTrack) {
    this.silence(id);
    const options = { volume: this.volumeFor(id), isSilenced: isSilenced(id), silentAt: this.settings.silentAt };
    this.sounds.set(id, new VoiceSound(track, options));
  }

  private silence(id: string) {
    this.sounds.get(id)?.dispose();
    this.sounds.delete(id);
  }

  /** Only these get the player's voice from the server, whatever others' browsers ask for. */
  private allow(others: ReadonlySet<string>) {
    this.others = others;
    const allowed = [...others].map((participantIdentity) => ({ participantIdentity, allowAll: true }));
    this.room?.localParticipant.setTrackSubscriptionPermissions(false, allowed);
  }

  /** Keeps up with whom the player should hear, and who should hear them. Returns those whose microphone is on, and what comes out of it. */
  step(from: ReadonlySet<string>, to: ReadonlySet<string>, now: number) {
    const heard = new Map<string, Heard>();
    if (!this.room || !this.isConnected) return heard;
    if (to.size !== this.others.size || [...to].some((id) => !this.others.has(id))) this.allow(to);
    for (const { identity, trackPublications } of this.room.remoteParticipants.values()) {
      const isHeard = from.has(identity);
      for (const publication of trackPublications.values()) {
        if (publication.isDesired !== isHeard) publication.setSubscribed(isHeard);
        const sound = this.sounds.get(identity);
        if (!sound) continue;
        // Their voice still comes, to show that they talk to others
        sound.isSilenced = isSilenced(identity);
        sound.volume = this.volumeFor(identity);
        if (!publication.isMuted) heard.set(identity, { ...sound.meter.read(now), isSilenced: sound.isSilenced });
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
    this.wanted = on && this.isConnected && !this.pass?.listensOnly && !useStore.getState().bars.voice;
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
        sounds.play(on ? 'talkOn' : 'talkOff');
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

  /** The microphone was closed to be opened in another way, so what goes out here has to come from the new one. */
  async renew() {
    const { room, sent } = this;
    if (!room || !sent) return;
    this.sent = null;
    this.isOn = false;
    sent.track.stop();
    await room.localParticipant.unpublishTrack(sent.track);
    if (room === this.room) void this.applyMicrophone();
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
