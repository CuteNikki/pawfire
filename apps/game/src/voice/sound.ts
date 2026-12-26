import { sounds } from '../sound/sounds';
import { around, fillFor, LOUD_UNTIL, type Ears, type Point } from './hearing';

/** How loud it has to be to count as talking, from 0 to 1. */
const TALKING = 0.012;
/** How long someone still talks after the last sound, in ms, as there are gaps between words. */
const GAP = 250;
/** How quickly a voice follows whoever it belongs to, in seconds, after how many it's there, */
const FOLLOWS = 0.05;
const ARRIVES = FOLLOWS * 10;
/** and how far they have to go for that, in metres. */
const MOVED = 0.01;

interface Loudness {
  /** Whether something is being said. */
  talks: boolean;
  /** How loud it is, from 0 to 1. */
  level: number;
}

/** What there is to see of a voice while its microphone is on. */
export interface Heard extends Loudness {
  /** Whether the player doesn't want to hear it. */
  isSilenced: boolean;
}

/** Tells how loud a voice is that comes out of `source`. */
export class Meter {
  private analyser: AnalyserNode;
  private samples: Float32Array<ArrayBuffer>;
  private heardAt = -Infinity;

  constructor(private source: AudioNode) {
    this.analyser = new AnalyserNode(source.context, { fftSize: 4096 });
    this.samples = new Float32Array(this.analyser.fftSize);
    source.connect(this.analyser);
  }

  read(now: number): Loudness {
    this.analyser.getFloatTimeDomainData(this.samples);
    let sum = 0;
    // There may be a hundred voices to go through, many times a second
    for (const sample of this.samples) sum += sample * sample;
    const loudness = Math.sqrt(sum / this.samples.length);
    if (loudness > TALKING) this.heardAt = now;
    return { talks: now - this.heardAt < GAP, level: fillFor(loudness) };
  }

  dispose() {
    this.source.disconnect(this.analyser);
  }
}

interface Options {
  volume: number;
  isSilenced: boolean;
  /** From how many metres away on it can't be heard, or null if it doesn't come from where they are. */
  silentAt: number | null;
}

/** Someone else's voice. */
export class VoiceSound {
  readonly meter: Meter;
  private source: MediaStreamAudioSourceNode;
  private panner: PannerNode | null;
  private gain: GainNode;
  private element = new Audio();
  private loud: number;
  private silenced: boolean;
  /** Where it comes from, as the player hears it, and when it's there, by the clock of the sounds. */
  private from: Point | null = null;
  private arrivesAt = Infinity;

  constructor(
    readonly track: MediaStreamTrack,
    options: Options,
  ) {
    const { context, main } = sounds;
    ({ volume: this.loud, isSilenced: this.silenced } = options);
    const stream = new MediaStream([track]);
    // Chrome only plays voices from elsewhere that an element plays too
    this.element.muted = true;
    this.element.srcObject = stream;
    void this.element.play().catch(() => {});
    this.source = context.createMediaStreamSource(stream);
    this.panner = options.silentAt
      ? new PannerNode(context, {
          panningModel: 'HRTF',
          distanceModel: 'linear',
          refDistance: LOUD_UNTIL,
          maxDistance: options.silentAt,
          // Not to be heard before it's known where they are
          positionZ: options.silentAt,
        })
      : null;
    this.gain = new GainNode(context, { gain: this.silenced ? 0 : this.loud });
    (this.panner ? this.source.connect(this.panner) : this.source).connect(this.gain).connect(main);
    this.meter = new Meter(this.source);
  }

  /**
   * Has it come from where someone is by now. Getting there smoothly takes the browser a lot more than all the rest of a
   * voice, so that's only for those where the steps could be heard.
   */
  move(ears: Ears, voice: Point, smoothly: boolean) {
    const { panner, from } = this;
    if (!panner) return;
    const to = around(ears, voice);
    const now = panner.context.currentTime;
    const hasMoved = !from || Math.hypot(to.x - from.x, to.y - from.y, to.z - from.z) > MOVED;
    if (!hasMoved && now < this.arrivesAt) return;
    const isSmooth = smoothly && hasMoved;
    for (const [param, value] of [
      [panner.positionX, to.x],
      [panner.positionY, to.y],
      [panner.positionZ, to.z],
    ] as const) {
      if (isSmooth) param.setTargetAtTime(value, now, FOLLOWS);
      else {
        // Browsers go on working out the way there for as long as it isn't ended
        param.cancelScheduledValues(0);
        param.value = value;
      }
    }
    this.from = to;
    this.arrivesAt = isSmooth ? now + ARRIVES : Infinity;
  }

  set silentAt(metres: number) {
    if (this.panner) this.panner.maxDistance = metres;
  }

  set volume(volume: number) {
    if (volume === this.loud) return;
    this.loud = volume;
    this.applyVolume();
  }

  get isSilenced() {
    return this.silenced;
  }
  set isSilenced(silenced: boolean) {
    if (silenced === this.silenced) return;
    this.silenced = silenced;
    this.applyVolume();
  }

  private applyVolume() {
    this.gain.gain.setTargetAtTime(this.silenced ? 0 : this.loud, this.gain.context.currentTime, FOLLOWS);
  }

  dispose() {
    this.meter.dispose();
    this.source.disconnect();
    this.panner?.disconnect();
    this.gain.disconnect();
    this.element.srcObject = null;
  }
}
