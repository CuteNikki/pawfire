import { LEVELS, type Settings } from './settings';

/** Fewer frames than this in a second don't feel smooth. */
export const SMOOTH = 50;
/** With a limit, there are never quite as many as that. */
const OF_LIMIT = 0.85;
/** How many seconds it takes to settle after a change, and how many tell how it's going. */
const SETTLES = 3;
const LOOKS = 5;
/** How many levels down it tries, and how many more frames there have to be then for that to be worth it. */
const TRIES = 3;
const WORTH_IT = 1.15;
/** How long it has to run smoothly before it tries more, in seconds: twice as long after each time that was too much. */
const PATIENCE = { least: 20, most: 640 };
/** How long it waits when less to draw doesn't help, in seconds, and twice as long the next time. */
const RESTS = { least: 60, most: 960 };

/** How many frames in a second there should be. */
export const smoothFor = (frames: Settings['frames']) =>
  frames === 'all' ? SMOOTH : Math.min(SMOOTH, Number(frames) * OF_LIMIT);

/**
 * Goes down through the levels of quality while the game doesn't run smoothly, as others come along or a phone gets hot,
 * and up again once it does. If less to draw doesn't help, something else is slow, and it goes back to how it was.
 */
export class QualityKeeper {
  private counts: number[] = [];
  private skips = SETTLES;
  /** Where it wasn't smooth, and how many frames there were. */
  private before: { level: number; frames: number } | null = null;
  /** For how long it has been smooth. */
  private smooth = 0;
  private patience = PATIENCE.least;
  /** Whether the last change was more to draw, and it hasn't been fine for long yet. */
  private raised = false;
  private resting = 0;
  private rest = RESTS.least;

  /** `best` is the level it never goes above, which has the lowest number. */
  constructor(
    private level: number,
    private best: number,
  ) {}

  /** `frames` is how many there were in the last second, and `wanted` how many there should be. Returns the level to go on with, if that's another one. */
  add(frames: number, wanted: number): number | null {
    if (this.skips > 0) {
      this.skips--;
      return null;
    }
    this.counts.push(frames);
    if (this.counts.length < LOOKS) return null;
    const usual = this.counts.toSorted((a, b) => a - b)[Math.floor(LOOKS / 2)] ?? frames;
    this.counts = [];
    this.resting = Math.max(0, this.resting - LOOKS);
    return usual < wanted ? this.lower(usual) : this.raise();
  }

  private raise() {
    this.before = null;
    this.smooth += LOOKS;
    if (this.raised && this.smooth >= PATIENCE.least) {
      this.raised = false;
      this.patience = PATIENCE.least;
    }
    if (this.level <= this.best || this.smooth < this.patience) return null;
    this.raised = true;
    return this.goTo(this.level - 1);
  }

  private lower(frames: number) {
    const { level, raised } = this;
    if (raised) {
      this.raised = false;
      this.patience = Math.min(this.patience * 2, PATIENCE.most);
      return this.goTo(level + 1);
    }
    this.smooth = 0;
    if (this.resting) return null;
    this.before ??= { level, frames };
    const { before } = this;
    const isLast = level === LEVELS.length - 1;
    if (level > before.level && (isLast || level - before.level === TRIES)) {
      this.before = null;
      if (frames < before.frames * WORTH_IT) {
        this.resting = this.rest;
        this.rest = Math.min(this.rest * 2, RESTS.most);
        return this.goTo(before.level);
      }
    }
    return isLast ? null : this.goTo(level + 1);
  }

  private goTo(level: number) {
    this.level = level;
    this.smooth = 0;
    this.skips = SETTLES;
    return level;
  }

  /** The page was away for a while, where nothing gets drawn. */
  pause() {
    this.counts = [];
    this.skips = SETTLES;
  }
}

/** What those who picked something themselves have, from before that was one of the settings. */
export function isGraphicsKept() {
  try {
    return localStorage.getItem('campfire:graphics-chosen') !== null;
  } catch {
    return false;
  }
}
