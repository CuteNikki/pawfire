import { cardName } from '@/game/card-clock';
import { nextFrame } from '@/next-frame';

import type { Machine } from './report';

/** How many times the same is worked out, and how often that's tried, as something else may get in between. */
const SUM = { steps: 400_000, tries: 5 };
/** How often the server is asked, and how long it may take to answer all of it, in ms. */
const ASKS = { count: 10, patience: 5000 };
/** How long to look for the smallest step of the clock, in ms. */
const LOOKS = 20;

/** The browser tells a little more than TypeScript knows. */
const about: Navigator & { deviceMemory?: number } = navigator;

/** The least that the clock goes forward by, in ms. Browsers make it coarse on purpose. */
function clockStep() {
  const start = performance.now();
  let least = Infinity;
  for (let before = start; before - start < LOOKS;) {
    const now = performance.now();
    if (now > before) least = Math.min(least, now - before);
    before = now;
  }
  return least;
}

export function readMachine(gl: WebGL2RenderingContext): Machine {
  const { userAgent, hardwareConcurrency } = navigator;
  return {
    browser: userAgent,
    card: cardName(gl),
    api: String(gl.getParameter(gl.VERSION)),
    threads: hardwareConcurrency || null,
    memory: about.deviceMemory ?? null,
    page: [window.innerWidth, window.innerHeight],
    screen: [screen.width, screen.height],
    ratio: window.devicePixelRatio,
    touch: window.matchMedia('(pointer: coarse)').matches,
    isSecure: window.isSecureContext,
    clock: clockStep(),
  };
}

let result = 0;
/** How long the same bit of arithmetic takes, in ms: longer on a slow device, or once it gets hot. */
export function timeArithmetic() {
  let best = Infinity;
  for (let i = 0; i < SUM.tries; i++) {
    const start = performance.now();
    let value = 1;
    for (let step = 0; step < SUM.steps; step++) value = Math.sqrt(value * 1.000_1 + step) % 1000;
    best = Math.min(best, performance.now() - start);
    // For browsers not to leave out what nobody needs
    result = value;
  }
  return Number.isFinite(result) ? best : 0;
}

/** How long frames take that have nothing in them, in ms. */
export async function emptyFrames(seconds: number) {
  const gaps: number[] = [];
  const start = await nextFrame();
  for (let before = start; before - start < seconds * 1000;) {
    const now = await nextFrame();
    if (now > before) gaps.push(now - before);
    before = now;
  }
  return gaps;
}

/** Asks the server a few times, one after the other, and says how long the answers took, in ms. Null if there are none. */
export function askServer(): Promise<number[] | null> {
  const { protocol, host } = window.location;
  const socket = new WebSocket(`${protocol === 'https:' ? 'wss' : 'ws'}://${host}/ws`);
  const answers: number[] = [];
  let askedAt = 0;
  const ask = () => {
    askedAt = performance.now();
    socket.send(JSON.stringify({ type: 'ping' }));
  };
  return new Promise((resolve) => {
    const finish = () => {
      clearTimeout(timer);
      socket.close();
      resolve(answers.length ? answers : null);
    };
    const timer = setTimeout(finish, ASKS.patience);
    socket.addEventListener('open', ask);
    socket.addEventListener('message', () => {
      answers.push(performance.now() - askedAt);
      if (answers.length < ASKS.count) ask();
      else finish();
    });
    socket.addEventListener('error', finish);
    socket.addEventListener('close', finish);
  });
}
