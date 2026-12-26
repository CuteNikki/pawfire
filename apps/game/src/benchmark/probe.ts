import type { Game } from '@/game/game';
import type { World } from '@/game/world';
import type { Session } from '@/session';
import { sounds } from '@/sound/sounds';

import { mean, middle, PARTS, type Frame, type Part } from './frames';
import type { Between, Drawn, Flat, LongTask } from './report';
import type { Stage } from './stage';

/** As if the last frame had been this long ago, in ms, for what is drawn without waiting for the screen. */
const STEP = 1000 / 60;
/** How many frames are drawn like that at once, before the browser gets to do something else. */
const AT_ONCE = 4;
/** How many long tasks are told about, and how many scripts of each. */
const TOLD = { tasks: 5, scripts: 3 };
const MEGABYTE = 1024 ** 2;
const REST = PARTS.indexOf('rest');
const FACES = PARTS.indexOf('faces for the interface');

/** What some browsers tell about whatever kept them busy for long. TypeScript doesn't know it yet. */
interface LongFrame extends PerformanceEntry {
  scripts?: {
    duration: number;
    invoker: string;
    sourceURL: string;
    sourceFunctionName: string;
    sourceCharPosition: number;
  }[];
}

export const nextFrame = () => new Promise<number>((done) => requestAnimationFrame(done));

/** When the screen shows what's drawn now, which is more even than when the browser got around to it. */
const screenTime = () => Number(document.timeline.currentTime ?? performance.now());

/**
 * Looks into the game while it runs: when each frame came, what its time went to, and what there was to draw. The
 * parts of the game are taken by their names, private ones too, for TypeScript to notice when one of them is gone.
 */
export class Probe {
  private spent = new Float64Array(PARTS.length);
  /** What the game is doing now, inside of what, and since when. */
  private doing: number[] = [];
  private since = 0;
  private shaders = 0;
  private pictures = 0;
  private shadow = { triangles: 0, calls: 0 };

  /** How long the page was busy between frames, in ms. */
  private between = { events: 0, voices: 0 };
  /** Tells when the browser is done with a frame, as that's when it gets to anything else. */
  private done = new MessageChannel();

  private isOn = false;
  private frames: Frame[] = [];
  private drawn: Omit<Drawn, 'memory' | 'shaders' | 'textures' | 'shapes'>[] = [];
  private cards: number[] = [];
  private tasks: PerformanceEntryList = [];
  private last: {
    screen: number;
    at: number;
    work: number;
    page: number;
    spent: number[];
    shaders: number;
    pictures: number;
  } | null = null;
  /** When the measuring began: on the page's clock, and on the screen's. */
  private start = { page: 0, screen: 0, sound: 0 };
  private world: World | null = null;
  /** A frame as the game does it. */
  private draw: () => void;
  private observer: PerformanceObserver | null = null;
  private pixel = new Uint8Array(4);

  private game: Game;

  constructor(session: Session, stage: Stage) {
    const game = (this.game = session['game']);
    const { renderer, card } = { renderer: game['renderer'], card: game.card };
    this.draw = game['frame'].bind(game);
    game['frame'] = () => this.frame();
    card.setOn(true);
    card.onTime = (time) => this.isOn && this.cards.push(time);

    const sky = game['sky'];
    game['walk'] = this.timed('walking', game, game['walk']);
    game['showOthers'] = this.timed('other players', game, game['showOthers']);
    game['addWaiting'] = this.timed('players arriving', game, game['addWaiting']);
    game['findNeighbor'] = this.timed('what is close', game, game['findNeighbor']);
    game['findOffer'] = this.timed('what is close', game, game['findOffer']);
    game['findSnow'] = this.timed('what is close', game, game['findSnow']);
    game['changeWeather'] = this.timed('weather', game, game['changeWeather']);
    game['listen'] = this.timed('sounds', game, game['listen']);
    const me = game['me'];
    me.update = this.timed('own character', me, me.update);
    const awareness = game['awareness'];
    awareness.update = this.timed('awareness', awareness, awareness.update);
    const lamps = game['lampLights'];
    lamps.update = this.timed('lamps', lamps, lamps.update);
    const splashes = game['splashes'];
    splashes.update = this.timed('splashes', splashes, splashes.update);
    splashes.follow = this.timed('splashes', splashes, splashes.follow);
    const snowballs = game['snowballs'];
    snowballs.update = this.timed('snowballs', snowballs, snowballs.update);
    sky.update = this.timed('sky', sky, sky.update);
    const far = game['farShadows'];
    far.update = this.timed('far shadows', far, far.update);
    const labels = game['labels'];
    labels.update = this.timed('names', labels, labels.update);
    const { portraits, findPictures } = game;
    portraits.takeWaiting = this.timed('faces for the interface', portraits, portraits.takeWaiting);
    findPictures.takeWaiting = this.timed('faces for the interface', findPictures, findPictures.takeWaiting);

    renderer.render = this.timed('drawing', renderer, renderer.render);
    const { shadowMap, info } = renderer;
    const cast = this.timed('shadows', shadowMap, shadowMap.render);
    shadowMap.render = (...how) => {
      const { triangles, calls } = info.render;
      cast(...how);
      this.shadow = { triangles: info.render.triangles - triangles, calls: info.render.calls - calls };
    };
    this.watchCard(card.gl);
    this.watchWorld();
    this.watchTasks();
    stage['tick'] = this.timedBetween('events', stage, stage['tick']);
    session.voice['step'] = this.timedBetween('voices', session.voice, session.voice['step']);
    this.done.port1.onmessage = () => {
      const { last } = this;
      if (last && !last.page) last.page = performance.now() - last.at - last.work;
    };
  }

  /** The same for what comes between frames, along with what the interface makes of it right after. */
  private timedBetween(what: 'events' | 'voices', owner: object, run: () => void) {
    return () => {
      const start = performance.now();
      run.call(owner);
      queueMicrotask(() => (this.between[what] += performance.now() - start));
    };
  }

  /** The same function, which remembers how long it takes without what else is timed inside of it. */
  private timed<Args extends unknown[], Result>(
    part: Part,
    owner: object,
    run: (...args: Args) => Result,
  ): (...args: Args) => Result {
    const number = PARTS.indexOf(part);
    return (...args) => {
      this.enter(number);
      try {
        return run.apply(owner, args);
      } finally {
        this.leave();
      }
    };
  }

  private enter(part: number) {
    const inside = this.doing.at(-1);
    this.settle();
    // Faces are drawn as well, but that's not what the word means here
    const isFace = inside === FACES && (PARTS[part] === 'drawing' || PARTS[part] === 'shadows');
    this.doing.push(isFace ? FACES : part);
  }
  private leave() {
    this.settle();
    this.doing.pop();
  }
  /** Counts the time until now for what the game was doing. */
  private settle() {
    const now = performance.now();
    const part = this.doing.at(-1) ?? REST;
    this.spent[part] = (this.spent[part] ?? 0) + now - this.since;
    this.since = now;
  }

  /** What the browser has to wait for, and what's sent to the graphics card. */
  private watchCard(gl: WebGL2RenderingContext) {
    gl.getProgramParameter = this.timed('waiting for shaders', gl, gl.getProgramParameter);
    const link = gl.linkProgram;
    gl.linkProgram = (program) => {
      this.shaders++;
      link.call(gl, program);
    };
    const watch = (name: 'texImage2D' | 'texSubImage2D' | 'texSubImage3D') => {
      const send = this.timed('sending pictures', gl, gl[name] as (...args: unknown[]) => void);
      const counted = (...args: unknown[]) => {
        const what = args.find((one) => typeof one === 'object' && one !== null);
        // Everything else is only numbers, such as how the joints of a character stand
        if (what && !ArrayBuffer.isView(what)) this.pictures++;
        send(...args);
      };
      Object.assign(gl, { [name]: counted });
    };
    watch('texImage2D');
    watch('texSubImage2D');
    watch('texSubImage3D');
  }

  /** What's made anew for every island. */
  private watchWorld() {
    const world = this.game['world'];
    if (world === this.world) return;
    this.world = world;
    const { island, creatures, decorations, boards, particles } = world;
    island.update = this.timed('island', island, island.update);
    creatures.update = this.timed('animals', creatures, creatures.update);
    decorations.update = this.timed('decorations', decorations, decorations.update);
    boards.update = this.timed('tables', boards, boards.update);
    particles.update = this.timed('particles', particles, particles.update);
  }

  private watchTasks() {
    const type = ['long-animation-frame', 'longtask'].find((one) =>
      PerformanceObserver.supportedEntryTypes.includes(one),
    );
    if (!type) return;
    this.observer = new PerformanceObserver((list) => {
      if (this.isOn) this.tasks.push(...list.getEntries());
    });
    this.observer.observe({ type });
  }

  private frame() {
    const screen = screenTime();
    const at = performance.now();
    this.add(screen);
    this.watchWorld();
    this.spent.fill(0);
    this.doing.length = 0;
    this.since = at;
    this.shaders = this.pictures = 0;
    this.draw();
    this.settle();
    if (!this.isOn) return;
    const work = performance.now() - at;
    const { shaders, pictures } = this;
    this.last = { screen, at, work, page: 0, spent: [...this.spent], shaders, pictures };
    this.done.port2.postMessage(null);
    const { triangles, calls } = this.game['renderer'].info.render;
    this.drawn.push({ triangles, calls, shadowTriangles: this.shadow.triangles, shadowCalls: this.shadow.calls });
  }

  /** The last frame lasted until this one. */
  private add(screen: number) {
    if (!this.last) return;
    const { screen: began, at: _, ...frame } = this.last;
    this.last = null;
    if (screen > began) this.frames.push({ ...frame, at: began - this.start.screen, gap: screen - began });
  }

  /** From now on, it remembers everything. */
  record() {
    this.frames = [];
    this.drawn = [];
    this.cards = [];
    this.tasks = [];
    this.last = null;
    this.between = { events: 0, voices: 0 };
    this.start = { page: performance.now(), screen: screenTime(), sound: sounds.context.currentTime };
    this.isOn = true;
  }

  /** What came since then. */
  read() {
    this.isOn = false;
    this.last = null;
    this.tasks.push(...(this.observer?.takeRecords() ?? []));
    const { context } = sounds;
    const seconds = (performance.now() - this.start.page) / 1000;
    const between: Between = {
      events: this.between.events / seconds,
      voices: this.between.voices / seconds,
      sound: context.state === 'running' ? Math.min(1, (context.currentTime - this.start.sound) / seconds) : null,
    };
    const { info } = this.game['renderer'];
    const average = (key: keyof (typeof this.drawn)[number]) => mean(this.drawn.map((one) => one[key]));
    const drawn: Drawn = {
      triangles: average('triangles'),
      calls: average('calls'),
      shadowTriangles: average('shadowTriangles'),
      shadowCalls: average('shadowCalls'),
      memory: this.game.drawn.memory / MEGABYTE,
      shaders: info.programs?.length ?? 0,
      textures: info.memory.textures,
      shapes: info.memory.geometries,
    };
    return {
      frames: this.frames,
      drawn,
      between,
      card: this.cards.length ? middle(this.cards) : null,
      tasks: this.tasks
        // The browser tells late, also about what came before
        .filter(({ startTime }) => startTime >= this.start.page)
        .toSorted((a, b) => b.duration - a.duration)
        .slice(0, TOLD.tasks)
        .toSorted((a, b) => a.startTime - b.startTime)
        .map((task) => this.describe(task as LongFrame)),
    };
  }

  private describe({ startTime, duration, scripts = [] }: LongFrame): LongTask {
    return {
      at: startTime - this.start.page,
      time: duration,
      scripts: scripts
        .toSorted((a, b) => b.duration - a.duration)
        .slice(0, TOLD.scripts)
        .map(({ duration: time, invoker, sourceURL, sourceFunctionName, sourceCharPosition }) => {
          const file = sourceURL.split('/').at(-1);
          return `${sourceFunctionName || invoker} in ${file ? `${file}:${sourceCharPosition}` : 'the page'} ${Math.round(time)} ms`;
        }),
    };
  }

  /** Has the game stand still, or go on. */
  setRunning(on: boolean) {
    const { game } = this;
    game['renderer'].setAnimationLoop(on ? () => this.frame() : null);
  }

  /** Draws some frames right after each other, and waits until the last one is done. */
  burst(count: number): Flat {
    const { gl } = this.game.card;
    const start = performance.now();
    for (let i = 0; i < count; i++) {
      this.game['lastFrame'] = performance.now() - STEP;
      this.draw();
    }
    const busy = performance.now() - start;
    // It has to wait for the picture for this
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, this.pixel);
    return { busy: busy / count, all: (performance.now() - start) / count };
  }

  /**
   * What a frame costs when nothing waits for the screen, which would hide how much room there is left. It's the middle
   * of a few tries, with so many frames in all.
   */
  async flat(count: number): Promise<Flat> {
    const { game } = this;
    const rounds: Flat[] = [];
    this.setRunning(false);
    for (let done = 0; done < count; done += AT_ONCE) {
      rounds.push(this.burst(AT_ONCE));
      await nextFrame();
    }
    game['lastFrame'] = performance.now();
    this.setRunning(true);
    return { all: middle(rounds.map(({ all }) => all)), busy: middle(rounds.map(({ busy }) => busy)) };
  }
}
