import { mouse } from '../mouse';
import { sounds } from '../sound/sounds';
import { useStore } from '../store';
import { Meter } from './sound';

/** What the browser does to the player's voice. */
function constraints(): MediaTrackConstraints {
  const { echoCancellation, noiseSuppression } = useStore.getState().settings;
  return { echoCancellation, noiseSuppression, autoGainControl: true };
}

/** The player's microphone, opened once for everyone they talk to. */
export class Microphone {
  private opening: Promise<MediaStreamTrack> | null = null;
  private track: MediaStreamTrack | null = null;
  /** How often it was closed, which may happen while the browser still asks. */
  private closed = 0;
  /** How loud the player is, while it's open. */
  meter: Meter | null = null;

  /** What comes out of it, for one more to send. The browser asks the player the first time. */
  async take() {
    this.opening ??= this.open();
    try {
      return (await this.opening).clone();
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
      const stream = await navigator.mediaDevices.getUserMedia({ audio: constraints() });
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
    this.meter?.dispose();
    this.track?.stop();
    this.opening = this.track = this.meter = null;
  }
}
