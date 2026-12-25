import type { Quality } from './settings';

/** Fewer frames than this in a second don't feel smooth. */
const SMOOTH = 40;
/** How many more there have to be with a lower quality for it to be worth it. */
const WORTH_IT = 1.15;
/** How many seconds it takes to settle after a change, how many tell how it's going, and how many of those in a row are enough. */
const SETTLES = 3;
const LOOKS = 5;
const ENOUGH = 4;

const LOWER: Record<Quality, Quality | null> = { high: 'medium', medium: 'low', low: null };

/** Finds a quality that runs smoothly, for those who never picked one: lower and lower, as long as that helps. */
export class QualityFinder {
  isDone = false;
  private counts: number[] = [];
  private skips = SETTLES;
  private smooth = 0;
  private before: { quality: Quality; frames: number } | null = null;

  constructor(private quality: Quality) {}

  /** `frames` is how many there were in the last second. Returns the quality to go on with, if that's another one. */
  add(frames: number): Quality | null {
    if (this.isDone) return null;
    if (this.skips > 0) {
      this.skips--;
      return null;
    }
    this.counts.push(frames);
    if (this.counts.length < LOOKS) return null;
    const usual = this.counts.toSorted((a, b) => a - b)[Math.floor(LOOKS / 2)] ?? frames;
    this.counts = [];

    const { before, quality } = this;
    if (before && usual < before.frames * WORTH_IT) {
      // It's something else that's slow, such as a screen that shows no more than this
      this.isDone = true;
      return before.quality;
    }
    this.before = null;
    if (usual >= SMOOTH) {
      this.isDone = ++this.smooth === ENOUGH;
      return null;
    }
    const lower = LOWER[quality];
    if (!lower) {
      this.isDone = true;
      return null;
    }
    this.before = { quality, frames: usual };
    this.quality = lower;
    this.skips = SETTLES;
    this.smooth = 0;
    return lower;
  }

  /** The page was away for a while, where nothing gets drawn. */
  pause() {
    this.counts = [];
    this.skips = SETTLES;
  }
}

/** Remembers that the player picked something themselves. */
const CHOSEN = 'campfire:graphics-chosen';
export function keepGraphics() {
  try {
    localStorage.setItem(CHOSEN, 'yes');
  } catch {
    // Then it's only for this visit
  }
}
export function isGraphicsKept() {
  try {
    return localStorage.getItem(CHOSEN) !== null;
  } catch {
    return false;
  }
}
