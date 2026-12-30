/**
 * Voices in the browser, for game/sound/voice_page.gd: the only JavaScript that runs next to the Godot version, as LiveKit has
 * no other way into a browser. It decides nothing. `step` gets how everything should be, sees to it, and says how it is.
 */
import { Room, RoomEvent, setLogLevel, Track, type LocalTrackPublication } from 'livekit-client';

type Place = [x: number, y: number, z: number];
interface Wants {
  /** Where the player listens from, and which way they look. */
  ears: [...Place, yaw: number];
  /** From how many metres away on voices can't be heard. */
  silentAt: number;
  loudness: number;
  isTested: boolean;
  microphone: { id: string; withoutNoise: boolean; withoutEcho: boolean };
  rooms: Record<string, RoomWants>;
}
interface RoomWants {
  url: string;
  token: string;
  /** How loud everyone is whose voice should come. */
  hears: Record<string, number>;
  /** Where they are, or null for voices that are just there. */
  places: Record<string, Place> | null;
  /** Who may get the player's voice. */
  sends: string[];
  talks: boolean;
}

/** Up to where a voice is as loud as it gets, in metres. */
const LOUD_UNTIL = 1.5;
/** How quickly a voice follows whoever it belongs to, in seconds. */
const FOLLOWS = 0.05;
/** How many voices do that. With more than that at once, nobody hears that the others don't, and it takes browsers a lot. */
const SMOOTH = 8;
/** So far away that nothing is heard, in metres. */
const FAR = 1000;
/** How far someone has to go to be somewhere else, in metres. */
const MOVED = 0.01;
/** What Chrome calls whichever ones the device uses, besides the microphones themselves. */
const ALIASES = ['', 'default', 'communications'];

const context = new AudioContext({ latencyHint: 'interactive' });
const main = new GainNode(context);
main.connect(context.destination);
// Browsers only let a page make sounds once the player has done something on it, and iPhones stop it for a call
const wake = () => context.state !== 'running' && void context.resume().catch(() => {});
for (const event of ['pointerup', 'keydown', 'touchend']) addEventListener(event, wake, { capture: true });
wake();

class Meter {
  private analyser = new AnalyserNode(context, { fftSize: 4096 });
  private samples = new Float32Array(this.analyser.fftSize);

  constructor(private source: AudioNode) {
    source.connect(this.analyser);
  }

  read() {
    this.analyser.getFloatTimeDomainData(this.samples);
    let sum = 0;
    for (const sample of this.samples) sum += sample * sample;
    return Math.sqrt(sum / this.samples.length);
  }

  dispose() {
    this.source.disconnect(this.analyser);
  }
}

/** Someone else's voice. */
class Voice {
  readonly meter: Meter;
  private source: MediaStreamAudioSourceNode;
  private panner: PannerNode | null;
  private gain = new GainNode(context, { gain: 0 });
  private element = new Audio();
  private loud = 0;
  private from: Place | null = null;
  /** Whether it was still on its way there. */
  private moves = false;

  constructor(
    readonly track: MediaStreamTrack,
    isPlaced: boolean,
  ) {
    const stream = new MediaStream([track]);
    // Chrome only plays voices from elsewhere that an element plays too
    this.element.muted = true;
    this.element.srcObject = stream;
    void this.element.play().catch(() => {});
    this.source = context.createMediaStreamSource(stream);
    // Not to be heard before it's known where they are
    this.panner = isPlaced
      ? new PannerNode(context, {
          panningModel: 'HRTF',
          distanceModel: 'linear',
          refDistance: LOUD_UNTIL,
          maxDistance: FAR,
          positionZ: FAR,
        })
      : null;
    (this.panner ? this.source.connect(this.panner) : this.source).connect(this.gain).connect(main);
    this.meter = new Meter(this.source);
  }

  set volume(volume: number) {
    if (volume === this.loud) return;
    this.loud = volume;
    this.gain.gain.setTargetAtTime(volume, context.currentTime, FOLLOWS);
  }

  /** Has it come from where someone is by now, as the player hears it. */
  move([x, y, z, yaw]: Wants['ears'], silentAt: number, place: Place, isSmooth: boolean) {
    const { panner, from } = this;
    if (!panner) return;
    if (panner.maxDistance !== silentAt) panner.maxDistance = silentAt;
    const [dx, dz] = [place[0] - x, place[2] - z];
    const [sin, cos] = [Math.sin(yaw), Math.cos(yaw)];
    const to: Place = [dx * cos - dz * sin, place[1] - y, dx * sin + dz * cos];
    const hasMoved = !from || Math.hypot(to[0] - from[0], to[1] - from[1], to[2] - from[2]) > MOVED;
    if (!hasMoved && !this.moves) return;
    this.moves = isSmooth && hasMoved && from !== null;
    for (const [i, param] of [panner.positionX, panner.positionY, panner.positionZ].entries()) {
      if (this.moves) param.setTargetAtTime(to[i]!, context.currentTime, FOLLOWS);
      else {
        // Browsers go on working out the way there for as long as it isn't ended
        param.cancelScheduledValues(0);
        param.value = to[i]!;
      }
    }
    if (hasMoved) this.from = to;
  }

  dispose() {
    this.meter.dispose();
    this.source.disconnect();
    this.panner?.disconnect();
    this.gain.disconnect();
    this.element.srcObject = null;
  }
}

/** The player's microphone, opened once for everyone they talk to. */
const microphone = {
  wants: '',
  opening: null as Promise<MediaStreamTrack> | null,
  track: null as MediaStreamTrack | null,
  meter: null as Meter | null,
  isAsking: false,

  open() {
    return (this.opening ??= this.ask(this.wants).catch((error) => {
      this.opening = null;
      throw error;
    }));
  },
  async ask(wants: string) {
    const { id, withoutNoise, withoutEcho } = JSON.parse(wants) as Wants['microphone'];
    const audio = { echoCancellation: withoutEcho, noiseSuppression: withoutNoise, autoGainControl: true };
    this.isAsking = true;
    try {
      const { mediaDevices } = navigator;
      const usual = () => mediaDevices.getUserMedia({ audio });
      // Browsers take any other one if it doesn't say exactly. It may be unplugged.
      const picked = () => mediaDevices.getUserMedia({ audio: { ...audio, deviceId: { exact: id } } });
      const stream = await (id
        ? picked().catch((error) => {
            if (error instanceof OverconstrainedError) return usual();
            throw error;
          })
        : usual());
      const [track] = stream.getAudioTracks();
      if (!track || wants !== this.wants) {
        track?.stop();
        throw new Error('No microphone, or nobody needs it anymore');
      }
      this.track = track;
      this.meter = new Meter(context.createMediaStreamSource(stream));
      // It was unplugged, or the player took it back
      track.addEventListener('ended', () => track === this.track && this.close());
      void findDevices();
      return track;
    } finally {
      this.isAsking = false;
    }
  },
  close() {
    this.meter?.dispose();
    this.track?.stop();
    this.opening = this.track = this.meter = null;
  },
};

let devices: { id: string; name: string }[] = [];
async function findDevices() {
  // It isn't there without a safe connection
  const media = navigator.mediaDevices as MediaDevices | undefined;
  const all = (await media?.enumerateDevices().catch(() => [])) ?? [];
  devices = all
    .filter(({ kind, deviceId }) => kind === 'audioinput' && !ALIASES.includes(deviceId))
    .map(({ deviceId, label }) => ({ id: deviceId, name: label || 'Microphone' }));
}
void findDevices();
navigator.mediaDevices?.addEventListener('devicechange', () => void findDevices());

/** One voice chat the player is in. */
class Talk {
  private room = new Room();
  private voices = new Map<string, Voice>();
  private isConnected = false;
  private isLost = false;
  private isOver = false;
  /** Whom the server gives the player's voice, which is everyone until it's told. */
  private allowed: string | null = null;
  /** What of the microphone goes out here, once the player has talked, and whether it does. */
  private sent: { publication: LocalTrackPublication; track: MediaStreamTrack } | null = null;
  private isOn = false;
  private changing = false;
  private hasFailed = false;
  /** It isn't tried again before the player lets go of the key. */
  private isRefused = false;

  constructor(
    readonly key: string,
    private wants: RoomWants,
  ) {
    this.room
      .on(RoomEvent.TrackSubscribed, ({ kind, mediaStreamTrack }, _, { identity }) => {
        if (kind !== Track.Kind.Audio || this.isOver) return;
        this.silence(identity);
        this.voices.set(identity, new Voice(mediaStreamTrack, this.wants.places !== null));
      })
      .on(RoomEvent.TrackUnsubscribed, ({ mediaStreamTrack }, _, { identity }) => {
        // Another one of theirs may have come already, if they opened their microphone anew
        if (this.voices.get(identity)?.track === mediaStreamTrack) this.silence(identity);
      })
      .on(RoomEvent.Disconnected, () => (this.isLost = true));
    void this.connect();
  }

  private async connect() {
    try {
      await this.room.connect(this.wants.url, this.wants.token, { autoSubscribe: false });
      this.isConnected = !this.isOver;
      this.step(this.wants);
    } catch (error) {
      if (!this.isOver) console.warn('Voice chat:', error);
      this.isLost = true;
    }
  }

  private silence(id: string) {
    this.voices.get(id)?.dispose();
    this.voices.delete(id);
  }

  step(wants: RoomWants) {
    this.wants = wants;
    this.isRefused &&= wants.talks;
    if (this.isRefused) wants.talks = this.isOn;
    if (!this.isConnected || this.isLost) return;
    const allowed = wants.sends.toSorted().join(' ');
    if (allowed !== this.allowed) {
      this.allowed = allowed;
      const all = wants.sends.map((participantIdentity) => ({ participantIdentity, allowAll: true }));
      this.room.localParticipant.setTrackSubscriptionPermissions(false, all);
    }
    for (const { identity, trackPublications } of this.room.remoteParticipants.values()) {
      const isHeard = identity in wants.hears;
      for (const publication of trackPublications.values())
        if (publication.isDesired !== isHeard) publication.setSubscribed(isHeard);
    }
    for (const [id, voice] of this.voices) voice.volume = wants.hears[id] ?? 0;
    void this.apply();
  }

  move(ears: Wants['ears'], silentAt: number) {
    const { places } = this.wants;
    if (!places) return;
    const away = ([x, y, z]: Place) => Math.hypot(x - ears[0], y - ears[1], z - ears[2]);
    const there = [...this.voices].flatMap(([id, voice]) => (places[id] ? [{ voice, place: places[id] }] : []));
    if (there.length > SMOOTH) there.sort((a, b) => away(a.place) - away(b.place));
    for (const [i, { voice, place }] of there.entries()) voice.move(ears, silentAt, place, i < SMOOTH);
  }

  /** One change at a time, as the player may let go of the key while their browser still asks them. */
  private async apply() {
    if (this.changing) return;
    this.changing = true;
    try {
      while (!this.isOver && this.isOn !== this.wants.talks) {
        const on = this.wants.talks;
        if (!on) await this.sent?.publication.mute();
        else if (this.sent) await this.sent.publication.unmute();
        else await this.send();
        this.isOn = on;
      }
    } catch (error) {
      if (!this.isOver) console.warn('Microphone:', error);
      this.wants.talks = this.isOn;
      this.hasFailed = this.isRefused = true;
    }
    this.changing = false;
  }

  private async send() {
    const track = (await microphone.open()).clone();
    if (this.isOver) return track.stop();
    // It was unplugged. The next time, there may be another one.
    track.addEventListener('ended', () => this.sent?.track === track && void this.renew());
    const publication = await this.room.localParticipant.publishTrack(track, { source: Track.Source.Microphone });
    if (this.isOver) track.stop();
    else this.sent = { publication, track };
  }

  /** The microphone was closed, maybe to be opened in another way, so what goes out here has to come from the new one. */
  async renew() {
    const { sent } = this;
    if (!sent) return;
    this.sent = null;
    this.isOn = false;
    sent.track.stop();
    await this.room.localParticipant.unpublishTrack(sent.track);
  }

  get usesMicrophone() {
    return this.sent !== null || this.changing;
  }

  read() {
    const { isConnected, isLost, isOn, hasFailed } = this;
    this.hasFailed = false;
    const levels: Record<string, number> = {};
    for (const { identity, trackPublications } of this.room.remoteParticipants.values()) {
      const voice = this.voices.get(identity);
      if (voice && [...trackPublications.values()].some(({ isMuted }) => !isMuted))
        levels[identity] = voice.meter.read();
    }
    return { isConnected: isConnected && !isLost, isLost, isOn, hasFailed, levels };
  }

  leave() {
    this.isOver = true;
    for (const id of this.voices.keys()) this.silence(id);
    this.sent?.track.stop();
    void this.room.disconnect();
  }
}

setLogLevel('warn');
const talks = new Map<string, Talk>();
const NOWHERE = { isConnected: false, isLost: false, isOn: false, hasFailed: false, levels: {} };
let hasTestFailed = false;

function step(text: string) {
  const wants = JSON.parse(text) as Wants;
  if (main.gain.value !== wants.loudness) main.gain.value = wants.loudness;
  const opens = JSON.stringify(wants.microphone);
  if (opens !== microphone.wants) {
    microphone.wants = opens;
    microphone.close();
    for (const talk of talks.values()) void talk.renew();
  }
  for (const [name, room] of Object.entries(wants.rooms)) {
    const key = room.url && `${room.url} ${room.token}`;
    const before = talks.get(name);
    if (before && before.key !== key) {
      before.leave();
      talks.delete(name);
    }
    if (key && !talks.has(name)) talks.set(name, new Talk(key, room));
    else talks.get(name)?.step(room);
    talks.get(name)?.move(wants.ears, wants.silentAt);
  }
  const hasFailed = hasTestFailed;
  hasTestFailed = false;
  if (wants.isTested && !hasFailed) microphone.open().catch(() => (hasTestFailed = true));
  // Nobody listens anymore
  else if (!wants.isTested && microphone.track && ![...talks.values()].some(({ usesMicrophone }) => usesMicrophone))
    microphone.close();
  const rooms = Object.fromEntries(Object.keys(wants.rooms).map((name) => [name, talks.get(name)?.read() ?? NOWHERE]));
  return JSON.stringify({
    rooms,
    level: microphone.meter?.read() ?? -1,
    hasFailed,
    isAsking: microphone.isAsking,
    devices,
  });
}

Object.assign(window, { pawfireVoices: { step } });
