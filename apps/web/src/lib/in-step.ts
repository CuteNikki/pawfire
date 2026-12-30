/** How far apart two films may be, in seconds: nobody sees less than a picture. */
const CLOSE = 1 / 30;
/** Jumping ahead takes about this long, in seconds, and how long exactly is only known after the first time. */
const JUMP = 0.1;
const TRIES = 4;
/** How long a film stands still after it jumped, and how long it's waited for, in milliseconds. */
const SETTLES = 120;
const PATIENCE = 1500;

const once = (film: HTMLVideoElement, event: 'playing' | 'seeked') =>
  new Promise((done) => film.addEventListener(event, done, { once: true }));
const wait = (time: number) => new Promise((done) => setTimeout(done, time));

/** How far a film is behind another one of the same length, the shorter way around as both start over. */
function gapBehind(film: HTMLVideoElement, lead: HTMLVideoElement) {
  const gap = lead.currentTime - film.currentTime;
  return gap - Math.round(gap / film.duration) * film.duration;
}

async function catchUp(film: HTMLVideoElement, lead: HTMLVideoElement, { signal }: AbortController) {
  if (film.paused || !film.currentTime) await once(film, 'playing');
  let takes = JUMP;
  for (let i = 0; i < TRIES; i++) {
    const gap = gapBehind(film, lead);
    if (signal.aborted || Math.abs(gap) < CLOSE) return;
    if (i) takes += gap;
    const there = once(film, 'seeked');
    film.currentTime = (lead.currentTime + takes + film.duration) % film.duration;
    await there;
    await wait(SETTLES);
  }
}

/** Waits until a film that has begun to play is at the same moment as another one, but not forever. */
export const fallInStep = (film: HTMLVideoElement, lead: HTMLVideoElement, stop: AbortController) =>
  Promise.race([catchUp(film, lead, stop), wait(PATIENCE)]);
