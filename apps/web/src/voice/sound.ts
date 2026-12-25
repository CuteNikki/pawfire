import { around, fillFor, LOUD_UNTIL, SILENT_AT, type Ears } from './hearing';

/** How loud it has to be to count as talking, from 0 to 1. */
const TALKING = 0.012;
/** How long someone still talks after the last sound, in ms, as there are gaps between words. */
const GAP = 250;
/** How quickly a voice follows whoever it belongs to, in seconds. */
const FOLLOWS = 0.05;

/** What there is to see of a voice while its microphone is on. */
export interface Heard {
  /** Whether something is being said. */
  talks: boolean;
  /** How loud it is, from 0 to 1. */
  level: number;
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

  read(now: number): Heard {
    this.analyser.getFloatTimeDomainData(this.samples);
    const loudness = Math.sqrt(this.samples.reduce((sum, sample) => sum + sample ** 2, 0) / this.samples.length);
    if (loudness > TALKING) this.heardAt = now;
    return { talks: now - this.heardAt < GAP, level: fillFor(loudness) };
  }

  dispose() {
    this.source.disconnect(this.analyser);
  }
}

/** Someone else's voice, which comes from where they are, unless it isn't `placed`. */
export class VoiceSound {
  readonly meter: Meter;
  private source: MediaStreamAudioSourceNode;
  private panner: PannerNode | null;
  private gain: GainNode;
  private element = new Audio();

  constructor(context: AudioContext, track: MediaStreamTrack, volume: number, placed: boolean) {
    const stream = new MediaStream([track]);
    // Chrome only plays voices from elsewhere that an element plays too
    this.element.muted = true;
    this.element.srcObject = stream;
    void this.element.play().catch(() => {});
    this.source = context.createMediaStreamSource(stream);
    this.panner = placed
      ? new PannerNode(context, {
          panningModel: 'HRTF',
          distanceModel: 'linear',
          refDistance: LOUD_UNTIL,
          maxDistance: SILENT_AT,
          // Not to be heard before it's known where they are
          positionZ: SILENT_AT,
        })
      : null;
    this.gain = new GainNode(context, { gain: volume });
    (this.panner ? this.source.connect(this.panner) : this.source).connect(this.gain).connect(context.destination);
    this.meter = new Meter(this.source);
  }

  move(ears: Ears, voice: { x: number; y: number; z: number }) {
    if (!this.panner) return;
    const { x, y, z } = around(ears, voice);
    const now = this.panner.context.currentTime;
    this.panner.positionX.setTargetAtTime(x, now, FOLLOWS);
    this.panner.positionY.setTargetAtTime(y, now, FOLLOWS);
    this.panner.positionZ.setTargetAtTime(z, now, FOLLOWS);
  }

  set volume(volume: number) {
    this.gain.gain.setTargetAtTime(volume, this.gain.context.currentTime, FOLLOWS);
  }

  dispose() {
    this.meter.dispose();
    this.source.disconnect();
    this.panner?.disconnect();
    this.gain.disconnect();
    this.element.srcObject = null;
  }
}
