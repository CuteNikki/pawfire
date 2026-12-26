/** How much of what someone says is remembered, and how long it goes on after a report, in ms. */
export const REMEMBERED = 60_000;
/** Samples in a second, which is plenty for voices. */
export const RATE = 16_000;
/** How far apart, in ms, what comes in can be to still belong together, as it doesn't come in evenly. */
const JITTER = 300;

/** A little of what someone said, and when it began. */
interface Piece {
  at: number;
  samples: Int16Array;
}
interface Report {
  at: number;
  /** By who said it. */
  said: Map<string, Piece[]>;
}

const lasts = ({ samples }: Piece) => (samples.length / RATE) * 1000;
const endOf = (piece: Piece) => piece.at + lasts(piece);

/**
 * The last minute of what everyone says in the voice chat, only in memory. Everything older is gone right away, unless
 * it's about to go to whoever looks into a report.
 */
export class Voices {
  private said = new Map<string, Piece[]>();
  private reports = new Map<string, Report>();

  constructor(private now: () => number = () => performance.now()) {}

  hear(who: string, samples: Int16Array) {
    // While their microphone is off
    if (samples.every((sample) => sample === 0)) return;
    const pieces = this.said.get(who) ?? [];
    this.said.set(who, pieces);
    const last = pieces.at(-1);
    const at = this.now() - (samples.length / RATE) * 1000;
    // Without gaps in the middle of a word
    const piece = { at: last && Math.abs(at - endOf(last)) < JITTER ? endOf(last) : at, samples };
    pieces.push(piece);
    for (const { said } of this.reports.values()) said.get(who)?.push(piece);
  }

  /** They left. */
  forget(who: string) {
    this.said.delete(who);
  }

  /** Someone was reported, who may be in more than one voice chat. */
  report(id: string, whom: readonly string[]) {
    this.forgetOld();
    this.reports.set(id, {
      at: this.now(),
      said: new Map(whom.map((who) => [who, [...(this.said.get(who) ?? [])]])),
    });
  }

  private forgetOld() {
    const from = this.now() - REMEMBERED;
    for (const [who, pieces] of this.said) {
      const kept = pieces.findIndex((piece) => endOf(piece) > from);
      if (kept < 0) this.said.delete(who);
      else if (kept > 0) pieces.splice(0, kept);
    }
  }

  /** For calling about once a second. Returns what was said around the reports that have waited long enough, if anything was. */
  goOn() {
    this.forgetOld();
    const done: { id: string; sound: Int16Array | null }[] = [];
    for (const [id, report] of this.reports) {
      if (this.now() - report.at < REMEMBERED) continue;
      this.reports.delete(id);
      done.push({ id, sound: join([...report.said.values()].flat()) });
    }
    return done;
  }

  /** How many seconds are remembered of someone, for tests. */
  secondsOf(who: string) {
    return (this.said.get(who) ?? []).reduce((sum, piece) => sum + lasts(piece), 0) / 1000;
  }
}

/** All of it in one, with the pauses there were. */
function join(pieces: Piece[]) {
  if (!pieces.length) return null;
  const from = pieces.reduce((first, { at }) => Math.min(first, at), Infinity);
  const place = ({ at }: Piece) => Math.round(((at - from) / 1000) * RATE);
  const sound = new Int16Array(pieces.reduce((end, piece) => Math.max(end, place(piece) + piece.samples.length), 0));
  for (const piece of pieces) {
    const start = place(piece);
    // Both at once may be louder than there are numbers for
    piece.samples.forEach((sample, i) => {
      const both = (sound[start + i] ?? 0) + sample;
      sound[start + i] = Math.max(-32_768, Math.min(32_767, both));
    });
  }
  return sound;
}

/** As a file that every browser can play. */
export function toWav(sound: Int16Array) {
  const HEADER = 44;
  const wav = new Uint8Array(HEADER + sound.byteLength);
  const view = new DataView(wav.buffer);
  const write = (at: number, text: string) => wav.set(new TextEncoder().encode(text), at);
  write(0, 'RIFF');
  view.setUint32(4, wav.length - 8, true);
  write(8, 'WAVEfmt ');
  view.setUint32(16, 16, true);
  // Uncompressed, one channel
  view.setUint16(20, 1, true);
  view.setUint16(22, 1, true);
  view.setUint32(24, RATE, true);
  view.setUint32(28, RATE * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  write(36, 'data');
  view.setUint32(40, sound.byteLength, true);
  sound.forEach((sample, i) => view.setInt16(HEADER + i * 2, sample, true));
  return wav;
}
