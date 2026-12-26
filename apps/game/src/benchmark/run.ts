import { nextFrame } from '@/next-frame';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { askServer, emptyFrames, readMachine, timeArithmetic } from './device';
import { mean, middle, refreshOf, summarize } from './frames';
import { partsOf } from './leave-out';
import { Probe } from './probe';
import { AGAIN, type Flat, type Loading, type Report, type SceneResult } from './report';
import { Actor, COST_SCENE, LAST, QUALITY_SCENE, SCENES, TRIED, type Scene } from './scenes';
import type { Stage } from './stage';
import { endTrail, leaveTrail } from './trail';

/** How long a scene takes to settle and is looked at, unless it says so itself, in seconds. */
const USUAL = { settles: 1.5, lasts: 4 };
/** The same for each quality. */
const QUALITY = { settles: 1.5, lasts: 3 };
/** How often it looks whether the lights have changed, in seconds. */
const LOOKS = 0.1;
/** How long the browser is looked at on its own, in seconds. */
const EMPTY = 2;
/** How many frames are drawn without waiting for the screen. */
const FLAT = 24;
/**
 * How many frames are drawn each time with something left out or not, how many come first for everything to be as it
 * stays, how often all of that is done at most, and after how many ms no other round begins.
 */
const COSTS = { frames: 6, before: 3, rounds: 4, budget: 25_000 };
/** How far the camera turns from round to round, in radians. */
const ROUND_TURN = (Math.PI * 2) / COSTS.rounds;

export interface Progress {
  /** What it's doing, which of the steps that is, and how many there are. */
  name: string;
  step: number;
  steps: number;
}

interface Run {
  session: Session;
  stage: Stage;
  loading: Promise<Loading>;
  signal: AbortSignal;
  onProgress: (progress: Progress) => void;
  /** Shows the settings, or takes them away again. */
  onMenu: (shown: boolean) => void;
}

/** Why it ended before the end. */
class Stopped extends Error {
  constructor(readonly why: 'player' | 'graphics') {
    super(why);
  }
}

/** Plays all scenes one after the other, and says how that went. What's done by then counts even if it's stopped. */
export async function runBenchmark({ session, stage, loading, signal, onProgress, onMenu }: Run): Promise<Report> {
  const { settings: chosen } = useStore.getState();
  const over = new AbortController();
  const stop = (why: Stopped['why']) => over.abort(new Stopped(why));
  signal.addEventListener('abort', () => stop('player'), { signal: over.signal });

  // Everything is drawn as chosen, but as often as the screen can show it, and none of this is saved
  useStore.setState({ settings: { ...chosen, autoQuality: false, frames: 'all', performance: 'off' } });
  const actor = new Actor(session, stage, chosen);
  actor.onMenu = onMenu;
  const { game } = actor;
  const { gl } = game.card;
  const probe = new Probe(session, stage);
  const canvas = game['renderer'].domElement;
  canvas.addEventListener('webglcontextlost', () => stop('graphics'), { signal: over.signal });

  const report: Report = {
    at: new Date().toISOString().slice(0, 16).replace('T', ' '),
    build: __BUILT__,
    machine: readMachine(gl),
    settings: chosen,
    pixels: [canvas.width, canvas.height],
    loading: null,
    empty: null,
    refresh: 1000 / 60,
    scenes: [],
    qualities: [],
    costs: [],
    answers: null,
    errors: [],
    stopped: null,
  };
  const hear = (error: unknown) => report.errors.push(String(error));
  window.addEventListener('error', ({ message }) => hear(message), { signal: over.signal });
  window.addEventListener('unhandledrejection', ({ reason }) => hear(reason), { signal: over.signal });

  let hidden = false;
  document.addEventListener('visibilitychange', () => (hidden ||= document.hidden), { signal: over.signal });
  // Phones would turn the screen off, as nobody touches it
  const awake = await navigator.wakeLock?.request('screen').catch(() => null);

  let [at, step] = ['', 0];
  const steps = SCENES.length + TRIED.length + 5;
  /** Goes on with the next step, unless it's over. */
  const begin = (name: string) => {
    over.signal.throwIfAborted();
    at = name;
    onProgress({ name, step: ++step, steps });
    leaveTrail({ at, report });
  };

  /** Lets the game go on for a while. */
  const go = async (scene: Scene, from: number, seconds: number) => {
    let before = await nextFrame();
    for (const end = before + seconds * 1000; before < end;) {
      const now = await nextFrame();
      over.signal.throwIfAborted();
      scene.go?.(actor, (now - from) / 1000, (now - before) / 1000);
      before = now;
    }
  };

  const areLightsSet = () => {
    const [{ settings }, lit] = [useStore.getState(), game['lit']];
    return lit?.shadows === settings.shadows && lit.lamps === settings.lamps;
  };

  const play = async (scene: Scene, name = scene.name): Promise<SceneResult | null> => {
    const { settles = USUAL.settles, lasts = USUAL.lasts } = scene;
    for (;;) {
      hidden = false;
      try {
        await scene.prepare?.(actor);
      } catch (error) {
        hear(error);
        return null;
      }
      probe.record();
      actor.setSky(scene.sky ?? {});
      await scene.begin(actor);
      const from = performance.now();
      if (settles) await go(scene, from, settles);
      // The lights change a little later than all else, once their shaders are made
      while (!areLightsSet()) await go(scene, from, LOOKS);
      const arrived = probe.read();
      probe.record();
      await go(scene, from, lasts);
      const { frames, drawn, card, tasks, between } = probe.read();
      const flat = await probe.flat(FLAT);
      await scene.end?.(actor);
      // Browsers draw next to nothing for a page that nobody sees
      if (hidden) continue;
      const { slowest, hitches, hitchCount } = summarize(arrived.frames, report.refresh);
      return {
        name,
        loads: scene.loads ?? false,
        arriving: { slowest, hitches, hitchCount, tasks: arrived.tasks },
        played: summarize(frames, report.refresh),
        flat,
        drawn,
        card,
        between,
        arithmetic: timeArithmetic(),
        tasks,
      };
    }
  };

  /** Leaves out one thing after the other, a few times, as devices get slower while they get hot. */
  const findCosts = async () => {
    actor.setSky(COST_SCENE.sky ?? {});
    await COST_SCENE.begin(actor);
    await go(COST_SCENE, performance.now(), USUAL.settles);
    const parts = partsOf(game).map((part) => ({ ...part, saves: [] as Flat[] }));
    probe.setRunning(false);
    // New shaders have to be made for some of them, which isn't what this is about
    const measure = () => {
      probe.burst(COSTS.before);
      return probe.burst(COSTS.frames);
    };
    const start = performance.now();
    for (let round = 0; round < COSTS.rounds; round++) {
      // There's something new to see each time
      measure();
      for (const { leaveOut, saves } of parts) {
        // With it, twice without, and with it again: whatever gets slower or faster meanwhile does so for both
        const first = measure();
        const putBack = leaveOut();
        const without = [measure(), measure()];
        putBack();
        const all = [first, measure()];
        const saved = (key: keyof Flat) => mean(all.map((one) => one[key])) - mean(without.map((one) => one[key]));
        saves.push({ all: saved('all'), busy: saved('busy') });
        await nextFrame();
        over.signal.throwIfAborted();
      }
      if (performance.now() - start > COSTS.budget) break;
      actor.turn(ROUND_TURN);
    }
    probe.setRunning(true);
    report.costs = parts.map(({ name, saves }) => {
      const all = saves.map((one) => one.all);
      return {
        name,
        saves: { all: middle(all), busy: middle(saves.map(({ busy }) => busy)) },
        apart: Math.max(...all) - Math.min(...all),
      };
    });
  };

  try {
    begin('Getting ready');
    session.join(null);
    while (useStore.getState().phase !== 'playing') await nextFrame();
    [report.loading, report.answers] = await Promise.all([loading, askServer()]);
    // Now that the menu is gone
    report.pixels = [canvas.width, canvas.height];

    begin('The browser on its own');
    probe.setRunning(false);
    const gaps = await emptyFrames(EMPTY);
    probe.setRunning(true);
    report.refresh = refreshOf(gaps);
    const nothing = { at: 0, work: 0, page: 0, spent: [], shaders: 0, pictures: 0 };
    report.empty = summarize(
      gaps.map((gap) => ({ ...nothing, gap })),
      report.refresh,
    );

    for (const scene of SCENES) {
      begin(scene.name);
      const result = await play(scene);
      if (result) report.scenes.push(result);
    }

    begin(QUALITY_SCENE.name);
    actor.setSky(QUALITY_SCENE.sky ?? {});
    await QUALITY_SCENE.begin(actor);
    await go(QUALITY_SCENE, performance.now(), USUAL.settles);
    for (const { name, quality } of TRIED) {
      begin(`Quality: ${name}`);
      // Everyone is there already, so it's only about the change
      const result = await play({ ...QUALITY_SCENE, ...QUALITY, begin: () => actor.set(quality) });
      if (!result) continue;
      const { played, flat, arriving } = result;
      report.qualities.push({ name, fps: played.fps, low: played.low, flat, arriving });
    }
    actor.resetQuality();

    const again = `${LAST.name}${AGAIN}`;
    begin(again);
    await actor.arrive(0);
    const last = await play(LAST, again);
    if (last) report.scenes.push(last);

    // The last one, as it leaves a lot of shaders behind
    begin(COST_SCENE.name);
    await findCosts();
  } catch (error) {
    report.stopped = error instanceof Stopped ? { at, why: error.why } : { at, why: 'error', error: String(error) };
    if (!(error instanceof Stopped)) console.error(error);
  }

  over.abort();
  endTrail();
  probe.setRunning(true);
  actor.goal = null;
  actor.stopTalking();
  onMenu(false);
  void awake?.release();
  stage.isBusy = stage.isWriting = false;
  useStore.setState({ settings: chosen });
  session.leave();
  return report;
}
