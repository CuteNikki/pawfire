import type { Settings } from '../settings';
import { useStore } from '../store';
import { RATE } from './dsp';
import { kindsOf } from './kinds';
import { filesOf, recipeOf, SOUND_GROUPS, SOUND_NAMES, type SoundGroup, type SoundName } from './recipes';
import { PADDING } from './recordings';
import type { Cooked } from './sound-worker';

/** Which setting says how loud each group is. */
const VOLUMES = {
  nature: 'natureVolume',
  world: 'worldVolume',
  menus: 'menuVolume',
  messages: 'messageVolume',
} as const satisfies Record<SoundGroup, keyof Settings>;
/** What isn't heard in another tab, where the game stands still, unless the player wants all of it. */
const IN_SIGHT: readonly SoundGroup[] = ['nature', 'world'];

/** How loud the game is next to voices, with everything at its loudest. The limit below makes all of it a lot louder. */
const LOUDNESS = 0.28;
/** How quickly volumes change, in seconds. */
const EASE = 0.08;
/** Changes smaller than this can't be heard, and don't count. */
const SMALL = 0.004;
/** The most sounds at once. The same one again has to wait for this long, in ms. */
const MOST = 40;
const APART = 25;
/** How long something that goes on is kept in case it comes back, in ms, once nobody hears it. */
const KEPT = 3000;

/** Whether the player turned this one off. */
function isSilenced(name: SoundName) {
  const { silenced } = useStore.getState().settings;
  return silenced.length > 0 && kindsOf(name).some((kind) => silenced.includes(kind));
}

export interface HowToPlay {
  /** How loud it is, next to how loud it usually is. */
  volume?: number;
  /** 2 is an octave higher. */
  pitch?: number;
  /** From -1 on the left to 1 on the right. */
  side?: number;
  /** In how many seconds. */
  after?: number;
  /** How much of its beginning is left out, in seconds. */
  skip?: number;
}

/** A sound that goes on, such as rain. It's silent until it gets a volume. */
export class Loop {
  private volume = 0;
  private side = 0;
  private playing: { source: AudioBufferSourceNode; gain: GainNode; panner: StereoPannerNode } | null = null;
  private stopping: ReturnType<typeof setTimeout> | undefined;

  constructor(
    private sounds: Sounds,
    private name: SoundName,
  ) {}

  /** To be called all the time, as the sound may not be there yet the first time. */
  set(wanted: number, side = 0) {
    const volume = isSilenced(this.name) ? 0 : wanted;
    const isLoud = volume > SMALL;
    if (isLoud && !this.playing) {
      this.playing = this.sounds.start(this.name);
      this.volume = this.side = 0;
    }
    const { playing } = this;
    if (!playing) return;
    const now = playing.gain.context.currentTime;
    if (Math.abs(volume - this.volume) > SMALL || (!isLoud && this.volume !== 0)) {
      this.volume = isLoud ? volume : 0;
      playing.gain.gain.setTargetAtTime(this.volume, now, EASE);
    }
    if (Math.abs(side - this.side) > SMALL * 5) {
      this.side = side;
      playing.panner.pan.setTargetAtTime(side, now, EASE);
    }
    if (isLoud) {
      clearTimeout(this.stopping);
      this.stopping = undefined;
    } else this.stopping ??= setTimeout(() => this.stop(), KEPT);
  }

  stop() {
    clearTimeout(this.stopping);
    this.stopping = undefined;
    this.playing?.source.stop();
    this.playing?.gain.disconnect();
    this.playing = null;
  }
}

/** Everything there is to hear. Browsers only let a page make sounds once the player has done something on it. */
export class Sounds {
  private audio: { context: AudioContext; main: GainNode; groups: Record<SoundGroup, GainNode> } | null = null;
  private cooked = new Map<SoundName, AudioBuffer[]>();
  private playing = 0;
  private lastPlayed = new Map<SoundName, { at: number; variant: number }>();
  private isHidden = false;
  private isWaking = false;

  /** What all sounds of the page go through, voices too. */
  get context() {
    return this.open().context;
  }
  /** Where to connect what's as loud as all of it. */
  get main(): AudioNode {
    return this.open().main;
  }

  private open() {
    if (this.audio) return this.audio;
    const context = new AudioContext();
    const main = new GainNode(context);
    main.connect(context.destination);
    // Many at once don't get louder than one of them could
    const limit = new DynamicsCompressorNode(context, {
      threshold: -14,
      knee: 12,
      ratio: 5,
      attack: 0.004,
      release: 0.2,
    });
    limit.connect(new GainNode(context, { gain: LOUDNESS })).connect(main);
    const groups = Object.fromEntries(
      SOUND_GROUPS.map((group) => {
        const gain = new GainNode(context);
        gain.connect(limit);
        return [group, gain];
      }),
    ) as Record<SoundGroup, GainNode>;
    this.audio = { context, main, groups };
    this.applyVolumes(0);
    useStore.subscribe(({ settings }, before) => settings !== before.settings && this.applyVolumes());
    document.addEventListener('visibilitychange', () => {
      this.isHidden = document.hidden;
      this.applyVolumes();
    });
    const worker = new Worker(new URL('./sound-worker.ts', import.meta.url), { type: 'module' });
    worker.onmessage = ({ data }: MessageEvent<Cooked | null>) => {
      if (data) this.keep(data);
      else worker.terminate();
    };
    for (const name of SOUND_NAMES) void this.load(name, context);
    return this.audio;
  }

  /** Gets the recordings of a sound, if it has any. Without them, it's just not heard. */
  private async load(name: SoundName, context: AudioContext) {
    const get = async (file: string) => context.decodeAudioData(await (await fetch(file)).arrayBuffer());
    const buffers = await Promise.allSettled((filesOf(name) ?? []).map(get));
    const loaded = buffers.flatMap((one) => (one.status === 'fulfilled' ? [one.value] : []));
    if (loaded.length) this.cooked.set(name, loaded);
  }

  private keep({ name, ears }: Cooked) {
    const buffer = new AudioBuffer({ length: ears[0]?.length ?? 1, numberOfChannels: ears.length, sampleRate: RATE });
    ears.forEach((samples, ear) => buffer.copyToChannel(samples, ear));
    this.cooked.set(name, [...(this.cooked.get(name) ?? []), buffer]);
  }

  private applyVolumes(ease = EASE) {
    if (!this.audio) return;
    const { settings } = useStore.getState();
    const { context, main, groups } = this.audio;
    const set = ({ gain }: GainNode, percent: number) => {
      // Half of it should sound half as loud
      const volume = (percent / 100) ** 2;
      if (ease) gain.setTargetAtTime(volume, context.currentTime, ease);
      else gain.value = volume;
    };
    const away = this.isHidden ? settings.background : 'all';
    set(main, away === 'nothing' ? 0 : settings.mainVolume);
    for (const group of SOUND_GROUPS)
      set(groups[group], away !== 'all' && IN_SIGHT.includes(group) ? 0 : settings[VOLUMES[group]]);
  }

  /** Whether anything can be heard right now. Starts everything as soon as the browser allows it. */
  private get isReady() {
    if (!this.audio && !navigator.userActivation.hasBeenActive) return false;
    const { context } = this.open();
    if (context.state === 'suspended' && navigator.userActivation.hasBeenActive && !this.isWaking) {
      this.isWaking = true;
      void context.resume().finally(() => (this.isWaking = false));
    }
    return context.state === 'running';
  }

  /** Plays a sound once, as another one of its kind than the last time. Without it being there yet, it's just not heard. */
  play(name: SoundName, { volume = 1, pitch = 1, side = 0, after = 0, skip = 0 }: HowToPlay = {}) {
    if (volume <= SMALL || isSilenced(name) || !this.isReady || !this.audio) return;
    const variants = this.cooked.get(name);
    const last = this.lastPlayed.get(name);
    const now = performance.now();
    if (!variants?.length || this.playing >= MOST || (last && !after && now - last.at < APART)) return;
    const variant = ((last?.variant ?? 0) + 1 + Math.floor(Math.random() * (variants.length - 1))) % variants.length;
    this.lastPlayed.set(name, { at: now, variant });
    const { group, level, varies = 0 } = recipeOf(name);
    const { context, groups } = this.audio;
    const source = new AudioBufferSourceNode(context, {
      buffer: variants[variant] ?? null,
      playbackRate: pitch * 2 ** ((Math.random() * 2 - 1) * varies),
    });
    const gain = new GainNode(context, { gain: level * volume });
    const panner = new StereoPannerNode(context, { pan: Math.min(1, Math.max(-1, side)) });
    source.connect(gain).connect(panner).connect(groups[group]);
    this.playing++;
    source.addEventListener('ended', () => {
      this.playing--;
      panner.disconnect();
    });
    source.start(context.currentTime + after, skip);
  }

  loop = (name: SoundName) => new Loop(this, name);

  /** For a loop, once it's there. */
  start(name: SoundName) {
    if (!this.isReady || !this.audio) return null;
    const buffer = this.cooked.get(name)?.[0];
    if (!buffer) return null;
    const { group, level } = recipeOf(name);
    const { context, groups } = this.audio;
    const padding = filesOf(name) ? PADDING : 0;
    const [loopStart, loopEnd] = [padding, buffer.duration - padding];
    const source = new AudioBufferSourceNode(context, { buffer, loop: true, loopStart, loopEnd });
    const gain = new GainNode(context, { gain: 0 });
    const panner = new StereoPannerNode(context);
    const usual = new GainNode(context, { gain: level });
    source.connect(usual).connect(gain).connect(panner).connect(groups[group]);
    // Not always from the same moment on
    source.start(0, loopStart + Math.random() * (loopEnd - loopStart));
    return { source, gain, panner };
  }
}

export const sounds = new Sounds();
