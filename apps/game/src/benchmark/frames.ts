/** What a frame's time goes to, as the report calls it. `rest` is all that has no name here. */
export const PARTS = [
  'walking',
  'other players',
  'own character',
  'players arriving',
  'animals',
  'island',
  'decorations',
  'particles',
  'tables',
  'lamps',
  'splashes',
  'snowballs',
  'awareness',
  'sky',
  'weather',
  'sounds',
  'what is close',
  'faces for the interface',
  'far shadows',
  'names',
  'drawing',
  'shadows',
  'waiting for shaders',
  'sending pictures',
  'rest',
] as const;
export type Part = (typeof PARTS)[number];

/** One frame of the game. Times are in ms. */
export interface Frame {
  /** When it began, since the measuring did. */
  at: number;
  /** How long it was until the next one. */
  gap: number;
  /** How long the game kept the page busy with it, */
  work: number;
  /** and how much of that each of `PARTS` took. */
  spent: readonly number[];
  /** How long the browser took after it to lay out and paint the page: names, messages and everything else that isn't drawn by the game. */
  page: number;
  /** How many shaders were made and pictures sent to the graphics card in it. */
  shaders: number;
  pictures: number;
}

/** One that took much longer than the others, and why. */
export interface Hitch extends Omit<Frame, 'spent'> {
  /** What took the most of its work, the longest first. */
  most: [part: Part, time: number][];
}

/** How it went for a while. Times are in ms. */
export interface Played {
  frames: number;
  fps: number;
  /** What that would be if all of them took as long as the slowest hundredth. */
  low: number;
  slowest: number;
  /** How many pictures of the screen frames stayed for, and the share of them, which tells an even 45 from 60 and 30 mixed. */
  stays: [refreshes: number, share: number][];
  /** What a frame takes to work out on average, */
  work: number;
  /** and what that is made of, the longest first. */
  parts: [part: Part, time: number][];
  /** How long the browser takes after a frame to lay out and paint the page. */
  page: number;
  /** The worst ones, in the order they came in, and how many there were in all. */
  hitches: Hitch[];
  hitchCount: number;
  /** How many of them came from something else than the game, which was done long before. */
  foreign: number;
}

/** A frame is a hitch if it takes this many times as long as usual, and at least so many ms longer. */
const HITCH = { times: 2, longer: 6 };
/** Up to this share of a hitch, the game is not what it's from. */
const OWN = 0.5;
/** How many hitches are told about, and how many parts of each. */
const TOLD = { hitches: 6, parts: 3 };
/** Parts that take less than this, in ms, aren't worth a word. */
const SMALL = 0.02;

const SECOND = 1000;

export const sum = (numbers: readonly number[]) => numbers.reduce((total, one) => total + one, 0);
export const mean = (numbers: readonly number[]) => sum(numbers) / Math.max(1, numbers.length);
export const middle = (numbers: readonly number[]) => numbers.toSorted((a, b) => a - b)[numbers.length >> 1] ?? 0;

const largest = (spent: readonly number[]) =>
  PARTS.map((part, i): [Part, number] => [part, spent[i] ?? 0])
    .filter(([, time]) => time >= SMALL)
    .toSorted(([, a], [, b]) => b - a);

/** How long a screen shows each picture for, in ms, going by frames that had nothing to do. Some browsers only tell whole ms. */
export function refreshOf(gaps: readonly number[]) {
  const usual = middle(gaps);
  return mean(gaps.filter((gap) => gap > usual / 2 && gap < usual * 1.5));
}

function hitchesOf(frames: readonly Frame[]) {
  const usual = middle(frames.map(({ gap }) => gap));
  return frames.filter(({ gap }) => gap > usual * HITCH.times && gap > usual + HITCH.longer);
}

/** `refresh` is how long the screen shows each picture for, in ms. */
export function summarize(frames: readonly Frame[], refresh: number): Played {
  const gaps = frames.map(({ gap }) => gap).toSorted((a, b) => b - a);
  const slow = gaps.slice(0, Math.ceil(gaps.length / 100));
  const counts = new Map<number, number>();
  for (const gap of gaps) {
    const stays = Math.max(1, Math.round(gap / refresh));
    counts.set(stays, (counts.get(stays) ?? 0) + 1);
  }
  const hitches = hitchesOf(frames);
  return {
    frames: frames.length,
    fps: gaps.length ? SECOND / mean(gaps) : 0,
    low: slow.length ? SECOND / mean(slow) : 0,
    slowest: gaps[0] ?? 0,
    stays: [...counts]
      .toSorted(([a], [b]) => a - b)
      .map(([stays, count]): [number, number] => [stays, count / gaps.length]),
    work: mean(frames.map(({ work }) => work)),
    parts: largest(PARTS.map((_, i) => mean(frames.map(({ spent }) => spent[i] ?? 0)))),
    page: mean(frames.map(({ page }) => page)),
    hitches: hitches
      .toSorted((a, b) => b.gap - a.gap)
      .slice(0, TOLD.hitches)
      .toSorted((a, b) => a.at - b.at)
      .map(({ spent, ...frame }) => ({ ...frame, most: largest(spent).slice(0, TOLD.parts) })),
    hitchCount: hitches.length,
    foreign: hitches.filter(({ gap, work, page }) => work + page < gap * OWN).length,
  };
}
