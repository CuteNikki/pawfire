/** How long the films show each picture, in seconds, and how far apart two of them may be: nobody sees a single one. */
const PICTURE = 1 / 30;
const CLOSE = 1 / 25;
/** Just behind the beginning of a picture, for no browser to take the one before. */
const INSIDE = 0.001;
/** How far ahead of the other film a new one waits for it at least, in seconds, and how much more each time that wasn't enough. */
const AHEAD = 0.4;
/** How long the next picture is waited for, and all of it, in milliseconds. */
const MISSING = 250;
const PATIENCE = 4000;
/** The longest it can take a film to begin to move, in seconds. */
const SLOWEST = 0.4;

/** How long it takes from telling a film to play until it moves, in seconds. That's another time on each device, so it's learned. */
let begins = 0.02;

const once = (film: HTMLVideoElement, event: 'play' | 'seeked' | 'canplay') =>
  new Promise((done) => film.addEventListener(event, done, { once: true }));
const wait = (time: number) => new Promise((done) => setTimeout(done, time));

interface Shown {
  /** Where in the film it is, in seconds, and when it's on the screen, in milliseconds. */
  moment: number;
  at: number;
}

/** The next picture of a film. Safari's `currentTime` already runs on while the film itself still stands still. */
const nextPicture = (film: HTMLVideoElement) =>
  Promise.race([
    new Promise<Shown>((done) =>
      film.requestVideoFrameCallback((_, { mediaTime, expectedDisplayTime }) =>
        done({ moment: mediaTime, at: expectedDisplayTime }),
      ),
    ),
    // Such as of one that was just taken away
    wait(MISSING).then((): Shown => ({ moment: film.currentTime, at: performance.now() })),
  ]);

/** The shorter way around, as both films start over. */
const shorter = (gap: number, { duration }: HTMLVideoElement) => gap - Math.round(gap / duration) * duration;

/** How far a film is behind another one of the same length, in seconds. */
async function gapBehind(film: HTMLVideoElement, lead: HTMLVideoElement) {
  const [own, other] = await Promise.all([nextPicture(film), nextPicture(lead)]);
  return shorter(other.moment - own.moment + (own.at - other.at) / 1000, film);
}

/** Where the first picture begins that's at least so far ahead of a film. */
const aheadOf = ({ currentTime }: HTMLVideoElement, ahead: number) =>
  Math.ceil((currentTime + ahead) / PICTURE) * PICTURE;

/**
 * Has a film stand still a bit ahead of the other one, and start as that gets there. Returns how far behind it is then, in seconds, or
 * nothing if it was there too late.
 */
async function meet(film: HTMLVideoElement, lead: HTMLVideoElement, ahead: number, signal: AbortSignal) {
  film.pause();
  let place = aheadOf(lead, ahead);
  // Films stop for a moment as they start over, and nobody knows how long
  while (place >= film.duration - PICTURE && !signal.aborted) {
    await nextPicture(lead);
    place = aheadOf(lead, ahead);
  }
  const isThere = once(film, 'seeked');
  film.currentTime = place + INSIDE;
  await isThere;
  if (film.readyState < film.HAVE_FUTURE_DATA) await once(film, 'canplay');
  const left = place - lead.currentTime - begins;
  if (left < 0 || signal.aborted) return;
  await wait(left * 1000);
  await film.play();
  // The first one is still the one it stood at
  await nextPicture(film);
  const gap = await gapBehind(film, lead);
  begins = Math.min(SLOWEST, Math.max(0, begins + gap));
  return gap;
}

async function tryToMeet(film: HTMLVideoElement, lead: HTMLVideoElement, signal: AbortSignal) {
  if (film.paused) await once(film, 'play');
  if (!film.readyState) await once(film, 'canplay');
  for (let ahead = AHEAD; !signal.aborted;) {
    const gap = await meet(film, lead, ahead, signal);
    if (gap === undefined) ahead += AHEAD;
    else if (Math.abs(gap) < CLOSE) return;
  }
}

/** Waits until a film that nobody sees yet is at the same moment as another one, but not forever. */
export async function fallInStep(film: HTMLVideoElement, lead: HTMLVideoElement, stop: AbortController) {
  const late = new AbortController();
  const signal = AbortSignal.any([stop.signal, late.signal]);
  await Promise.race([tryToMeet(film, lead, signal).catch(() => {}), wait(PATIENCE)]);
  late.abort();
  // It goes on in any case, unless there's no one left to see it
  if (film.paused && !stop.signal.aborted) film.play().catch(() => {});
}
