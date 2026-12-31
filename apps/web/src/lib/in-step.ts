/** How far ahead of the other film a new one waits for it at first, in seconds, and how much longer than it took to get there after that. */
const AHEAD = 0.2;
const SPARE = 0.1;
const TRIES = 4;
/** How long it takes a film from being told to play until it moves, in seconds: nothing in Chrome, and twice that on an iPhone. */
const BEGINS = 0.015;
/** How long all of it may take, in milliseconds. Most of that is loading. */
const PATIENCE = 4000;

const once = (film: HTMLVideoElement, event: 'seeked' | 'canplay') =>
  new Promise((done) => film.addEventListener(event, done, { once: true }));
const wait = (time: number) => new Promise((done) => setTimeout(done, time));

/**
 * Has a film stand still a bit ahead of the other one, and start as that gets there. Jumping while it plays doesn't work everywhere: Safari
 * already goes on counting while there's still the old picture.
 */
async function meet(film: HTMLVideoElement, lead: HTMLVideoElement, signal: AbortSignal) {
  if (!film.readyState) await once(film, 'canplay');
  film.pause();
  let ahead = AHEAD;
  for (let i = 0; i < TRIES && !signal.aborted; i++) {
    const began = performance.now();
    const place = (lead.currentTime + ahead) % film.duration;
    const isThere = once(film, 'seeked');
    film.currentTime = place;
    await isThere;
    if (film.readyState < film.HAVE_FUTURE_DATA) await once(film, 'canplay');
    const gap = place - lead.currentTime;
    // The shorter way around, as both films start over
    const left = gap - Math.round(gap / film.duration) * film.duration - BEGINS;
    if (left >= 0) return wait(left * 1000);
    ahead = (performance.now() - began) / 1000 + SPARE;
  }
}

/** Waits until a film that nobody sees yet is at the same moment as another one of the same length, but not forever. */
export async function fallInStep(film: HTMLVideoElement, lead: HTMLVideoElement, { signal }: AbortController) {
  await Promise.race([meet(film, lead, signal).catch(() => {}), wait(PATIENCE)]);
  // In any case, unless there's no one left to see it
  if (!signal.aborted) await film.play().catch(() => {});
}
