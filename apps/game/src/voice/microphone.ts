import { mouse } from '../mouse';
import { sounds } from '../sound/sounds';
import { useStore } from '../store';
import { Meter } from './sound';

/** Opens the one the player picked, with what the browser should do to their voice. */
async function openPicked() {
  const { microphoneId, echoCancellation, noiseSuppression } = useStore.getState().settings;
  const audio = { echoCancellation, noiseSuppression, autoGainControl: true };
  const { mediaDevices } = navigator;
  if (microphoneId) {
    try {
      // Browsers take any other one if it doesn't say exactly
      return await mediaDevices.getUserMedia({ audio: { ...audio, deviceId: { exact: microphoneId } } });
    } catch (error) {
      if (!(error instanceof OverconstrainedError)) throw error;
      // It's unplugged
    }
  }
  return mediaDevices.getUserMedia({ audio });
}

/** The player's microphone, opened once for everyone they talk to. */
export class Microphone {
  private opening: Promise<MediaStreamTrack> | null = null;
  private track: MediaStreamTrack | null = null;
  /** How often it was closed, which may happen while the browser still asks. */
  private closed = 0;
  /** Whether anyone gets what comes out of it, and whether the player tries it out. */
  private isTaken = false;
  private isTested = false;
  /** How loud the player is, while it's open. */
  meter: Meter | null = null;

  /** What comes out of it, for one more to send. The browser asks the player the first time. */
  async take() {
    this.isTaken = true;
    return (await this.whenOpen()).clone();
  }

  /** Opens it only to see how loud the player is. */
  async test() {
    this.isTested = true;
    await this.whenOpen();
  }

  endTest() {
    this.isTested = false;
    if (!this.isTaken) this.close();
  }

  /** Nobody listens anymore. */
  rest() {
    this.isTaken = false;
    if (!this.isTested) this.close();
  }

  private async whenOpen() {
    this.opening ??= this.open();
    try {
      return await this.opening;
    } catch (error) {
      this.opening = null;
      throw error;
    }
  }

  private async open() {
    // To answer the browser's question
    const giveBack = mouse.lend();
    const { closed } = this;
    try {
      const stream = await openPicked();
      const [track] = stream.getAudioTracks();
      if (closed !== this.closed) track?.stop();
      if (!track || closed !== this.closed) throw new Error('No microphone, or nobody needs it anymore');
      this.track = track;
      this.meter = new Meter(sounds.context.createMediaStreamSource(stream));
      // It was unplugged, or the player took it back
      track.addEventListener('ended', () => track === this.track && this.close());
      return track;
    } finally {
      giveBack();
    }
  }

  close() {
    this.closed++;
    this.isTaken = false;
    this.meter?.dispose();
    this.track?.stop();
    this.opening = this.track = this.meter = null;
  }
}

export const microphone = new Microphone();
