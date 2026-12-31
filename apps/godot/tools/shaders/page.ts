import { kindOf } from './kind';
import { nameOf } from './name';
import { isNeverDrawn } from './never';
import { finishedPicture, leaveOutRepeats } from './repeats';

/**
 * Compiles the game's shaders before the game asks for them, and hands them over once it does. Godot makes each at the moment it's
 * first drawn and waits for it, which stops everything for as long as that takes: up to several seconds where a lot is new. In here,
 * the graphics driver works on all of them at once, while the game itself is still being loaded. Only what the menu shows comes that
 * early, and the rest once someone looks at it. More than half of what Godot makes is never drawn with, and that isn't compiled at all.
 *
 * It has nothing to do with the game otherwise. For any shader that isn't in the recording, everything goes on as without this file.
 */
interface Recorded {
  /** Every line there is in any of them, once. */
  lines: string[];
  /** Every way that any of them is drawn with. */
  ways: Way[];
  programs: Program[];
}
/** Where a corner's numbers come from, and how they are read there. */
type Source = [at: number, size: number, kind: number, isShare: 0 | 1, isWhole: 0 | 1, stride: number, divisor: number];
/** Colors, or 0 without any, what else there is where, and how many of each a pixel has if it's smoothed. */
type Target = [colors: number, others: [at: number, kind: number][], samples: number];
type Blend = [fromColor: number, toColor: number, fromAlpha: number, toAlpha: number, how: number];
/** All that some graphics cards finish a program for: each other way takes them as long again, at the moment something is first drawn with it. */
type Way = [sources: Source[], target: Target, blend: Blend | 0, mask: number, coverage: 0 | 1];
interface Program {
  /** Pairs of where in `lines` to begin, and how many of them. */
  vertex: number[];
  fragment: number[];
  /** Where the numbers of each corner go. */
  places: Place[];
  /** What the vertex shader hands back, for particles. */
  hands: Hands | null;
  /** Whether the menu already takes it: at any time, or only while fires and lamps give light. */
  first?: 'always' | 'dark';
  /** The only seasons it's for, without them it's for all, */
  seasons?: string[];
  /** and whether it's only for those with shadows or without, */
  shadows?: boolean;
  /** for a picture that's drawn smaller or bigger than it's shown, or only as big as that, */
  scaled?: boolean;
  /** and only for phones, where shadows have simpler edges, or for all others. */
  phone?: boolean;
  /** Pairs of which of the `ways` it's drawn with, and in which kinds of pictures: kind.ts. */
  draws?: number[];
  /** Whether few ever come by it, as it takes a lamp in an odd place, or nobody but who runs the benchmark. */
  rare?: 'seldom' | 'played';
}
/** What the island looks like, as far as it takes other shaders. */
interface Look {
  season: string;
  shadows: boolean;
  scaled: boolean;
  phone: boolean;
  /** Whether fires and lamps give light, for what comes first. */
  dark: boolean;
  /** How many colors each pixel has, for smooth edges. */
  samples: number;
  /** Whether the benchmark is open, which draws what nobody comes by otherwise. */
  played?: boolean;
}
/**
 * As fast as possible, only what the menu shows or what most come by, or everything, or else a few at a time while someone looks at the game.
 * Drivers of computers may draw nothing for as long as they make one. So nothing should move by then, and what's only seldom needed isn't
 * made there while someone plays. Phones make them on the side.
 */
type How = 'first' | 'usual' | 'all' | 'gently';
type Place = [at: number, name: string];
type Hands = [names: string[], mode: number];

/** What the game has said about one of its own, which only happens for real if there is none to hand over. */
interface Wanted {
  shaders: WebGLShader[];
  places: Place[];
  hands: Hands | null;
}
declare global {
  interface Window {
    /** Where the files next to the page really are, once they are named after what's in them: tools/publish.ts */
    pawfireFiles?: Record<string, string>;
    /**
     * `prepare` begins with what an island takes that looks like that, and `made` is how many the game had to make by itself, for tests
     * and the benchmark. `about` has how many were compiled earlier, how long that took in all, the longest that anything waited for one, in ms,
     * and how many of those that the game had to make were never recorded, so they can't be there earlier. `late` has their names, those since
     * it was asked the last time.
     */
    pawfireShaders: {
      areComing: boolean;
      /** Whether pictures may stop for as long as one is made. */
      stops: boolean;
      /** How far those are that someone waits for before they can start, from 0 to 1, for the loading screen. */
      part: number;
      prepare(
        season: string,
        shadows: boolean,
        scaled: boolean,
        phone: boolean,
        dark: boolean,
        how: How,
        samples: number,
        played: boolean,
      ): void;
      made(): number;
      /** Whether the game does nothing with its finished picture but show it. */
      onlyShows(isTrue: boolean): void;
      about(): { count: number; took: number; longest: number; unknown: number };
      late(): string[];
      /** What's different about each of those that were never recorded. */
      apart(): string[];
    };
  }
  interface WebGLProgram {
    wanted?: Wanted;
    /** The one that was compiled before, in its place. */
    ready?: WebGLProgram;
    isStandIn?: boolean;
    /** Whether it only says how far away something is, for shadows. */
    isDark?: boolean;
    /** What the game has said about its pictures and blocks of numbers, which has to be the same again once `Warmer` was at it. */
    pictures?: Map<string, WebGLUniformLocation>;
    blocks?: Map<number, number>;
    /** Whether the game has it by now, and whether it has none anymore. */
    isTaken?: boolean;
    isGone?: boolean;
  }
  interface WebGLUniformLocation {
    /** Which pictures the game has there. */
    unit?: number;
  }
  interface WebGLShader {
    text?: string;
    /** Whether it's for corners or for pixels. To ask the browser that means to wait for the graphics card. */
    kind?: number;
  }
}

/** What the page itself needs, as the world is drawn elsewhere and then put there, and on the better graphics card, where there are two. */
const ATTRIBUTES: WebGLContextAttributes = {
  alpha: false,
  depth: false,
  stencil: false,
  antialias: false,
  premultipliedAlpha: true,
  preserveDrawingBuffer: false,
  powerPreference: 'high-performance',
};
/** For what is never drawn with: as little as there can be, and Godot only finds out that it takes none of its numbers. */
const STAND_IN = [
  '#version 300 es\nvoid main() { gl_Position = vec4(0.0); }',
  '#version 300 es\nprecision mediump float;\nout vec4 color;\nvoid main() { color = vec4(0.0); }',
] as const;
const DARK = /^#define MODE_(RENDER_DEPTH|MIPMAP)\b/m;
const COLORS = /^(layout\(.*\) )?out /m;
/** Browsers learn about all of a program's numbers with the first one they are asked for, even if there's none with that name. */
const ANY = '_';
/** For how long to work on them before the page gets its turn, in ms. */
const WORKS = 8;
/** The same while someone plays, as the game needs most of that time for its next picture. */
const WORKS_GENTLY = 3;
/**
 * How many the driver works on at a time. That many keep all of its threads busy, and with everything at once the page would have to wait
 * for all of them with whatever it asks the graphics card next, also for the engine to go on loading.
 */
const AT_ONCE = 16;
/** The same for what's seldom needed, as whoever presses start by then has to wait for those that were begun. */
const AT_ONCE_SELDOM = 4;
/** The same while someone plays, as pictures wait for all of them. */
const AT_ONCE_GENTLY = 2;
/** How long to wait after each way that one is drawn with while someone plays, in ms, about one for each picture, and who has to. */
const WARMS_EVERY = 16;
const IS_APPLE = navigator.vendor.startsWith('Apple');
/** For how long to wait for the graphics card at most, in ms. */
const RESTS = 2000;
/** After how many of the ways they are drawn with to wait for the graphics card, while nobody plays yet. */
const DRAWS_AT_ONCE = 16;
/** How often to look whether they are done, in ms. */
const LOOKS = 4;
/** What it looked like the last time, which is where this begins before the game knows what it is now. */
const LAST = 'campfire:shaders';
/** All of these take the program first. */
const ABOUT_PROGRAMS = [
  'getActiveAttrib',
  'getActiveUniform',
  'getActiveUniformBlockName',
  'getActiveUniformBlockParameter',
  'getActiveUniforms',
  'getAttribLocation',
  'getFragDataLocation',
  'getProgramInfoLog',
  'getProgramParameter',
  'getTransformFeedbackVarying',
  'getUniform',
  'getUniformBlockIndex',
  'getUniformIndices',
  'getUniformLocation',
  'uniformBlockBinding',
  'useProgram',
  'validateProgram',
] as const;

const pause = (ms = 0) => new Promise((resolve) => setTimeout(resolve, ms));

/** A number that's different for every other text (cyrb53). */
function hash(text: string) {
  let [one, two] = [0xdeadbeef, 0x41c6ce57];
  for (let i = 0; i < text.length; i++) {
    const code = text.charCodeAt(i);
    one = Math.imul(one ^ code, 2654435761);
    two = Math.imul(two ^ code, 1597334677);
  }
  one = Math.imul(one ^ (one >>> 16), 2246822507) ^ Math.imul(two ^ (two >>> 13), 3266489909);
  two = Math.imul(two ^ (two >>> 16), 2246822507) ^ Math.imul(one ^ (one >>> 13), 3266489909);
  return 4294967296 * (2097151 & two) + (one >>> 0);
}
const keyOf = (vertex: string, fragment: string, places: readonly Place[], hands: Hands | null) =>
  [hash(vertex), hash(fragment), JSON.stringify(places), JSON.stringify(hands)].join();

/** All that makes one what it is. */
interface Wants {
  vertex: string;
  fragment: string;
  places: readonly Place[];
  hands: Hands | null;
}
/** That many are looked at, and so much of a line is shown. */
const [MOST_APART, SHOWN] = [16, 80];
/** The first line in which two differ, and how many are the same until then. */
function differenceOf(one: Wants, other: Wants) {
  const linesOf = ({ vertex, fragment, places, hands }: Wants) => [
    ...vertex.split('\n'),
    ...fragment.split('\n'),
    JSON.stringify(places),
    JSON.stringify(hands),
  ];
  const [mine, theirs] = [linesOf(one), linesOf(other)];
  const at = mine.findIndex((line, i) => line !== theirs[i]);
  const show = (line = '') => `"${line.trim().slice(0, SHOWN)}"`;
  return { same: at, what: `${show(mine[at])} instead of ${show(theirs[at])}, line ${at}` };
}

class Compiler {
  private readonly parallel;
  /** Those that nobody has asked for yet. */
  private readonly ready = new Map<string, WebGLProgram>();
  /** What the game had to make by itself, as it came before they were begun. */
  readonly made = new Map<string, Wants>();
  readonly late: string[] = [];
  /** Those that were begun, whether the game has them by now or not. */
  private readonly begun = new Set<string>();
  /** The recorded ones that are among either of these: to put their texts together again only to find that out takes long for all of them. */
  private readonly known = new Set<Program>();
  /** Those the driver isn't done with yet. */
  private readonly going = new Set<WebGLProgram>();
  private readonly own;
  private readonly warmer;
  private standIn: WebGLProgram | null = null;
  /** All that were begun, by what they were recorded as, and which are done. */
  private readonly compiled = new Map<Program, WebGLProgram>();
  private readonly recordedAs = new WeakMap<WebGLProgram, Program>();
  private readonly learned = new WeakSet<WebGLProgram>();
  readonly about = { count: 0, took: 0, longest: 0 };
  lines: string[] = [];
  ways: Way[] = [];

  constructor(
    private readonly gl: WebGL2RenderingContext,
    setAside: () => () => void,
  ) {
    this.parallel = gl.getExtension('KHR_parallel_shader_compile');
    // As Godot does, since that changes what comes out
    for (const name of gl.getSupportedExtensions() ?? []) gl.getExtension(name);
    this.own = {
      createShader: gl.createShader.bind(gl),
      shaderSource: gl.shaderSource.bind(gl),
      compileShader: gl.compileShader.bind(gl),
      attachShader: gl.attachShader.bind(gl),
      bindAttribLocation: gl.bindAttribLocation.bind(gl),
      transformFeedbackVaryings: gl.transformFeedbackVaryings.bind(gl),
      linkProgram: gl.linkProgram.bind(gl),
      deleteProgram: gl.deleteProgram.bind(gl),
      getShaderParameter: gl.getShaderParameter.bind(gl),
      getProgramParameter: gl.getProgramParameter.bind(gl),
    };
    this.warmer = new Warmer(gl, setAside);
    this.listen();
  }

  /** From now on, the game gets what's ready. */
  private listen() {
    const { gl, own } = this;
    const wantedOf = (program: WebGLProgram) => (program.wanted ??= { shaders: [], places: [], hands: null });
    gl.createShader = (kind) => {
      const shader = own.createShader(kind);
      return shader && Object.assign(shader, { kind });
    };
    gl.shaderSource = (shader, text) => void (shader.text = text);
    gl.compileShader = () => {};
    // Whether it's right shows once it's linked, and to ask earlier would mean to wait
    gl.getShaderParameter = (shader: WebGLShader, about: number) =>
      about === gl.COMPILE_STATUS ? true : own.getShaderParameter(shader, about);
    gl.attachShader = (program, shader) => void wantedOf(program).shaders.push(shader);
    gl.detachShader = () => {};
    gl.bindAttribLocation = (program, at, name) => void wantedOf(program).places.push([at, name]);
    gl.transformFeedbackVaryings = (program: WebGLProgram, names: Iterable<string>, mode: number) =>
      void (wantedOf(program).hands = [[...names], mode]);
    gl.linkProgram = (program) => this.link(program, wantedOf(program));
    gl.deleteProgram = (program) => {
      if (program?.ready && !program.ready.isStandIn) {
        program.ready.isGone = true;
        own.deleteProgram(program.ready);
      }
      own.deleteProgram(program);
    };
    const all = gl as unknown as Record<string, (program: WebGLProgram | null, ...others: unknown[]) => unknown>;
    for (const name of ABOUT_PROGRAMS) {
      const before = all[name]!.bind(gl);
      all[name] = (program, ...others) => before(program?.ready ?? program, ...others);
    }
    const [locate, put, number] = [
      gl.getUniformLocation.bind(gl),
      gl.uniformBlockBinding.bind(gl),
      gl.uniform1i.bind(gl),
    ];
    const numbers = gl.uniform1iv.bind(gl) as (...args: unknown[]) => void;
    gl.getUniformLocation = (program, name) => {
      const place = locate(program, name);
      if (place && program.ready) (program.ready.pictures ??= new Map()).set(name, place);
      return place;
    };
    gl.uniform1i = (place, unit) => {
      if (place) place.unit = unit;
      number(place, unit);
    };
    // Godot says it this way for the pictures of materials, one at a time
    gl.uniform1iv = (
      place: WebGLUniformLocation | null,
      units: Iterable<number> | ArrayLike<number>,
      from = 0,
      count = 0,
    ) => {
      if (place) place.unit = (units as ArrayLike<number>)[from];
      numbers(place, units, from, count);
    };
    gl.uniformBlockBinding = (program, block, at) => {
      if (program.ready) (program.ready.blocks ??= new Map()).set(block, at);
      put(program, block, at);
    };
  }

  private link(program: WebGLProgram, { shaders, places, hands }: Wanted) {
    const { gl, own } = this;
    const textOf = (kind: number) => shaders.find((shader) => shader.kind === kind)?.text ?? '';
    const [vertex, fragment] = [textOf(gl.VERTEX_SHADER), textOf(gl.FRAGMENT_SHADER)];
    if (isNeverDrawn(vertex)) {
      program.ready = this.standIn ??= Object.assign(this.compile(...STAND_IN, [], null), { isStandIn: true });
      program.wanted = undefined;
      return;
    }
    const key = keyOf(vertex, fragment, places, hands);
    const ready = this.ready.get(key);
    // Each has values of its own, so nobody else can have it as well
    this.ready.delete(key);
    program.ready = ready;
    program.wanted = undefined;
    if (ready) {
      ready.isTaken = true;
      return;
    }
    this.made.set(key, { vertex, fragment, places, hands });
    this.late.push(nameOf(`${vertex}\n${fragment}`));
    for (const shader of shaders) {
      own.shaderSource(shader, shader.text ?? '');
      own.compileShader(shader);
      own.attachShader(program, shader);
    }
    this.finishLink(program, places, hands);
  }

  private finishLink(program: WebGLProgram, places: readonly Place[], hands: Hands | null) {
    for (const [at, name] of places) this.own.bindAttribLocation(program, at, name);
    if (hands) this.own.transformFeedbackVaryings(program, hands[0], hands[1]);
    this.own.linkProgram(program);
  }

  /** False if that's done already. */
  begin(recorded: Program) {
    if (this.known.has(recorded)) return false;
    this.known.add(recorded);
    const { vertex, fragment, places, hands } = recorded;
    const [above, below] = [this.textOf(vertex), this.textOf(fragment)];
    const key = keyOf(above, below, places, hands);
    if (this.made.has(key) || this.begun.has(key)) return false;
    this.begun.add(key);
    const program = this.compile(above, below, places, hands);
    this.ready.set(key, program);
    this.going.add(program);
    this.compiled.set(recorded, program);
    this.recordedAs.set(program, recorded);
    return true;
  }

  private compile(vertex: string, fragment: string, places: readonly Place[], hands: Hands | null) {
    const { gl, own } = this;
    const program = gl.createProgram();
    for (const [kind, text] of [
      [gl.VERTEX_SHADER, vertex],
      [gl.FRAGMENT_SHADER, fragment],
    ] as const) {
      const shader = gl.createShader(kind)!;
      own.shaderSource(shader, text);
      own.compileShader(shader);
      own.attachShader(program, shader);
      gl.deleteShader(shader);
    }
    program.isDark = DARK.test(fragment) || !COLORS.test(fragment);
    this.finishLink(program, places, hands);
    return program;
  }

  /** How many the driver isn't done with yet, or none where that can't be asked without waiting for it. */
  private count() {
    const { gl, own, parallel, going } = this;
    if (!parallel || gl.isContextLost()) going.clear();
    else
      for (const program of going) {
        if (own.getProgramParameter(program, parallel.COMPLETION_STATUS_KHR) === false) continue;
        going.delete(program);
        this.learn(program, this.recordedAs.get(program));
      }
    return going.size;
  }

  /** Has the browser remember all about one that's done, or the game would wait for the graphics card with the first thing it asks. */
  private learn(program: WebGLProgram, recorded?: Program) {
    const { gl, own, about } = this;
    const from = performance.now();
    if (!own.getProgramParameter(program, gl.LINK_STATUS)) return;
    gl.getUniformLocation(program, ANY);
    gl.getUniformBlockIndex(program, ANY);
    this.learned.add(program);
    // Without knowing how it's drawn with, in some way at least
    if (!recorded?.draws && !program.isTaken) this.warmer.warm(program);
    about.count++;
    about.longest = Math.max(about.longest, performance.now() - from);
  }

  /**
   * Has the graphics card finish one for all the ways it's drawn with in such pictures, whether the game has it by now or not: with other
   * smoothing, all of them are drawn with in other ways. `next` waits after each, and says whether to go on.
   */
  async warm(recorded: Program, look: Look, next: () => Promise<boolean>) {
    const program = this.compiled.get(recorded);
    const { draws = [] } = recorded;
    if (!program || !this.learned.has(program)) return true;
    for (let i = 0; i < draws.length; i += 2) {
      if (!(draws[i + 1]! & kindOf(look.scaled, look.phone)) || program.isGone) continue;
      if (this.warmer.warmFor(program, draws[i]!, this.ways[draws[i]!]!, look.samples) && !(await next())) return false;
    }
    return true;
  }

  /**
   * Until the graphics card is done with all it was given so far. Whatever it's given next waits behind that, also the next picture, so what
   * takes it long may only come one at a time once there are any.
   */
  async rest(isPhone: boolean) {
    const { gl } = this;
    // The game's own way to ask only counts pictures, for phones that stop to answer. With hundreds to wait for, that takes far too long.
    const sync = (isPhone ? gl.fenceSync : WebGL.prototype.fenceSync).call(gl, gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
    if (!sync) return;
    gl.flush();
    const until = performance.now() + RESTS;
    while (
      performance.now() < until &&
      !gl.isContextLost() &&
      gl.getSyncParameter(sync, gl.SYNC_STATUS) !== gl.SIGNALED
    )
      await pause(LOOKS);
    gl.deleteSync(sync);
  }

  /** Until the driver works on fewer than that. */
  async wait(most = 1) {
    while (this.count() >= most) await pause(LOOKS);
  }

  /** Those that the game had to make and that aren't among these. Takes a moment. */
  unknown(programs: readonly Program[]) {
    const known = new Set(
      programs.map(({ vertex, fragment, places, hands }) =>
        keyOf(this.textOf(vertex), this.textOf(fragment), places, hands),
      ),
    );
    return [...this.made].filter(([key]) => !known.has(key)).map(([, wants]) => wants);
  }

  /** What each of those has that the most similar one of these doesn't, for whoever has to find out why. Takes a moment. */
  apart(programs: readonly Program[]) {
    const unknown = this.unknown(programs).slice(0, MOST_APART);
    if (!unknown.length) return [];
    const named = new Map<string, Wants[]>();
    for (const { vertex, fragment, places, hands } of programs) {
      const texts = { vertex: this.textOf(vertex), fragment: this.textOf(fragment), places, hands };
      const name = nameOf(`${texts.vertex}\n${texts.fragment}`);
      named.set(name, [...(named.get(name) ?? []), texts]);
    }
    return unknown.map((one) => {
      const name = nameOf(`${one.vertex}\n${one.fragment}`);
      const [closest] = (named.get(name) ?? [])
        .map((other) => differenceOf(one, other))
        .sort((a, b) => b.same - a.same);
      return `${name}: ${closest?.what ?? 'none has that name'}`;
    });
  }

  private textOf(parts: number[]) {
    const found: string[] = [];
    for (let i = 0; i < parts.length; i += 2) found.push(...this.lines.slice(parts[i]!, parts[i]! + parts[i + 1]!));
    return found.join('\n');
  }
}

/** Its own places in the graphics card, which Godot never comes to: past all the pictures for pixels, and the last one for numbers. */
const SAMPLERS: Record<string, number> = {};
const WebGL = WebGL2RenderingContext;
for (const [i, kind] of (
  [
    'SAMPLER_2D',
    'SAMPLER_2D_ARRAY',
    'SAMPLER_CUBE',
    'SAMPLER_3D',
    'SAMPLER_2D_SHADOW',
    'SAMPLER_2D_ARRAY_SHADOW',
    'SAMPLER_CUBE_SHADOW',
    'INT_SAMPLER_2D',
    'UNSIGNED_INT_SAMPLER_2D',
    'UNSIGNED_INT_SAMPLER_2D_ARRAY',
  ] as const
).entries())
  SAMPLERS[WebGL[kind]] = i;
const [INTS, UINTS] = [
  [WebGL.INT, WebGL.INT_VEC2, WebGL.INT_VEC3, WebGL.INT_VEC4] as number[],
  [WebGL.UNSIGNED_INT, WebGL.UNSIGNED_INT_VEC2, WebGL.UNSIGNED_INT_VEC3, WebGL.UNSIGNED_INT_VEC4] as number[],
];
const COLUMNS: Record<number, number> = { [WebGL.FLOAT_MAT2]: 2, [WebGL.FLOAT_MAT3]: 3, [WebGL.FLOAT_MAT4]: 4 };

/** What a program takes, which is only asked once, as the answers come from another process. */
interface Taken {
  pictures: { name: string; size: number; kind: number }[];
  blocks: number;
  /** Which places of corners it takes numbers from. */
  corners: { at: number; type: number }[];
}
/** Enough for three corners of any shape, in bytes. */
const ZEROS = 1024;
/** What pictures are made of whose kind only says which numbers they have. */
const EXACT: Record<number, number> = {
  [WebGL.RGBA]: WebGL.RGBA8,
  [WebGL.RGB]: WebGL.RGB8,
  [WebGL.DEPTH_COMPONENT]: WebGL.DEPTH_COMPONENT24,
};

/**
 * Draws nothing with a program, once. Drivers only finish one when it's first drawn with, however long ago it was linked, and everything
 * waits for that. So it's better done before anyone plays. Those of Apple do that for each way it's drawn with: for the kind of picture,
 * how smooth that is, how it's mixed with what's there, and where its corners come from. That's why those are recorded.
 */
class Warmer {
  private readonly corners;
  private readonly picture;
  /** For shadows, which have no colors. */
  private readonly dark;
  private readonly numbers;
  private readonly pictures;
  private readonly block;
  private readonly most;
  private readonly smoothest;

  constructor(
    private readonly gl: WebGL2RenderingContext,
    private readonly setAside: () => () => void,
  ) {
    this.pictures = gl.getParameter(gl.MAX_TEXTURE_IMAGE_UNITS) as number;
    this.block = (gl.getParameter(gl.MAX_UNIFORM_BUFFER_BINDINGS) as number) - 1;
    this.most = gl.getParameter(gl.MAX_VERTEX_ATTRIBS) as number;
    this.smoothest = gl.getParameter(gl.MAX_SAMPLES) as number;
    this.corners = gl.createVertexArray();
    this.numbers = gl.createBuffer();
    this.picture = gl.createFramebuffer();
    this.dark = gl.createFramebuffer();
    this.keep(() => {
      const [target, depth] = [gl.createTexture(), gl.createRenderbuffer()];
      const held = gl.getParameter(gl.RENDERBUFFER_BINDING) as WebGLRenderbuffer | null;
      const before = gl.getParameter(gl.TEXTURE_BINDING_2D) as WebGLTexture | null;
      gl.bindTexture(gl.TEXTURE_2D, target);
      gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA8, 1, 1);
      gl.bindTexture(gl.TEXTURE_2D, before);
      gl.framebufferTexture2D(gl.DRAW_FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, target, 0);
      gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, this.dark);
      gl.bindRenderbuffer(gl.RENDERBUFFER, depth);
      gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, 1, 1);
      gl.bindRenderbuffer(gl.RENDERBUFFER, held);
      gl.framebufferRenderbuffer(gl.DRAW_FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, depth);
      gl.drawBuffers([gl.NONE]);
      gl.bufferData(gl.UNIFORM_BUFFER, gl.getParameter(gl.MAX_UNIFORM_BLOCK_SIZE) as number, gl.STATIC_DRAW);
      gl.bindBufferBase(gl.UNIFORM_BUFFER, this.block, this.numbers);
    });
  }

  /** Everything is as Godot left it afterwards. The browser knows all of that by itself. */
  private keep(work: () => void) {
    const { gl } = this;
    const [program, corners, picture, numbers, block] = [
      gl.CURRENT_PROGRAM,
      gl.VERTEX_ARRAY_BINDING,
      gl.DRAW_FRAMEBUFFER_BINDING,
      gl.ARRAY_BUFFER_BINDING,
      gl.UNIFORM_BUFFER_BINDING,
    ].map((about) => gl.getParameter(about) as unknown);
    const putBack = this.setAside();
    gl.disable(gl.BLEND);
    gl.disable(gl.RASTERIZER_DISCARD);
    gl.disable(gl.SAMPLE_ALPHA_TO_COVERAGE);
    gl.disable(gl.SCISSOR_TEST);
    gl.colorMask(true, true, true, true);
    gl.bindVertexArray(this.corners);
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, this.picture);
    gl.bindBuffer(gl.UNIFORM_BUFFER, this.numbers);
    work();
    putBack();
    gl.useProgram(program as WebGLProgram | null);
    gl.bindVertexArray(corners as WebGLVertexArrayObject | null);
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, picture as WebGLFramebuffer | null);
    gl.bindBuffer(gl.ARRAY_BUFFER, numbers as WebGLBuffer | null);
    gl.bindBuffer(gl.UNIFORM_BUFFER, block as WebGLBuffer | null);
  }

  private readonly taken = new WeakMap<WebGLProgram, Taken>();
  private takenBy(program: WebGLProgram) {
    const known = this.taken.get(program);
    if (known) return known;
    const { gl } = this;
    const count = (about: number) => gl.getProgramParameter(program, about) as number;
    const taken: Taken = { pictures: [], blocks: count(gl.ACTIVE_UNIFORM_BLOCKS), corners: [] };
    for (let i = 0; i < count(gl.ACTIVE_UNIFORMS); i++) {
      const uniform = gl.getActiveUniform(program, i);
      const kind = uniform && SAMPLERS[uniform.type];
      if (uniform && kind !== undefined && kind !== null)
        taken.pictures.push({ name: uniform.name, size: uniform.size, kind });
    }
    for (let i = 0; i < count(gl.ACTIVE_ATTRIBUTES); i++) {
      const { name, type } = gl.getActiveAttrib(program, i)!;
      const first = gl.getAttribLocation(program, name);
      if (first >= 0) for (let at = first; at < first + (COLUMNS[type] ?? 1); at++) taken.corners.push({ at, type });
    }
    this.taken.set(program, taken);
    return taken;
  }

  /** Draws three corners in the same spot, with pictures and numbers that have nothing in them. */
  private draw(program: WebGLProgram, { pictures, blocks }: Taken) {
    const { gl } = this;
    gl.useProgram(program);
    // The game's own places, as what it said about those is remembered
    const placeOf = (name: string) => program.pictures?.get(name) ?? gl.getUniformLocation(program, name);
    const before = pictures.map(({ name, size, kind }) => {
      const place = placeOf(name);
      const unit = place?.unit;
      if (size === 1) gl.uniform1i(place, this.pictures + kind);
      else if (!program.isTaken) gl.uniform1iv(place, new Array<number>(size).fill(this.pictures + kind));
      return { place, unit };
    });
    for (let i = 0; i < blocks; i++) gl.uniformBlockBinding(program, i, this.block);
    gl.drawArraysInstanced(gl.TRIANGLES, 0, 3, 1);
    if (!program.isTaken) return;
    for (const { place, unit } of before) if (unit !== undefined) gl.uniform1i(place, unit);
    for (const [i, at] of program.blocks ?? []) gl.uniformBlockBinding(program, i, at);
  }

  /** Without knowing how it's drawn with. */
  warm(program: WebGLProgram) {
    const { gl } = this;
    this.keep(() => {
      if (program.isDark) gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, this.dark);
      const taken = this.takenBy(program);
      for (let at = 0; at < this.most; at++) gl.disableVertexAttribArray(at);
      // Zeros come from the other buffer, as one can only be for one thing
      gl.bindBuffer(gl.ARRAY_BUFFER, this.zeros());
      for (const { at, type } of taken.corners) {
        gl.enableVertexAttribArray(at);
        gl.vertexAttribDivisor(at, 0);
        if (INTS.includes(type) || UINTS.includes(type))
          gl.vertexAttribIPointer(at, 4, INTS.includes(type) ? gl.INT : gl.UNSIGNED_INT, 0, 0);
        else gl.vertexAttribPointer(at, 4, gl.FLOAT, false, 0, 0);
      }
      this.draw(program, taken);
    });
  }

  private readonly done = new WeakMap<WebGLProgram, Set<string>>();
  /** The way it's drawn with, but with so many samples if there are any. Returns false if that has happened already. */
  warmFor(
    program: WebGLProgram,
    number: number,
    [sources, [colors, others, recorded], blend, mask, coverage]: Way,
    wanted: number,
  ) {
    const { gl } = this;
    const samples = recorded && Math.min(wanted, this.smoothest);
    const key = `${number} ${samples}`;
    const done = this.done.get(program) ?? new Set();
    this.done.set(program, done);
    if (done.has(key)) return false;
    done.add(key);
    const target = this.targetFor(colors, others, samples);
    if (!target) return false;
    this.keep(() => {
      gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, target);
      for (let at = 0; at < this.most; at++) gl.disableVertexAttribArray(at);
      gl.bindBuffer(gl.ARRAY_BUFFER, this.zeros());
      for (const [at, size, kind, isShare, isWhole, stride, divisor] of sources) {
        gl.enableVertexAttribArray(at);
        gl.vertexAttribDivisor(at, divisor);
        if (isWhole) gl.vertexAttribIPointer(at, size, kind, stride, 0);
        else gl.vertexAttribPointer(at, size, kind, !!isShare, stride, 0);
      }
      const taken = this.takenBy(program);
      for (const { at, type } of taken.corners) {
        if (INTS.includes(type)) gl.vertexAttribI4i(at, 0, 0, 0, 0);
        else if (UINTS.includes(type)) gl.vertexAttribI4ui(at, 0, 0, 0, 0);
        else gl.vertexAttrib4f(at, 0, 0, 0, 1);
      }
      if (blend) {
        gl.enable(gl.BLEND);
        gl.blendFuncSeparate(blend[0], blend[1], blend[2], blend[3]);
        gl.blendEquation(blend[4]);
      }
      if (coverage) gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE);
      gl.colorMask(!!(mask & 1), !!(mask & 2), !!(mask & 4), !!(mask & 8));
      this.draw(program, taken);
    });
    return true;
  }

  private readonly targets = new Map<string, WebGLFramebuffer | null>();
  /** Something of that kind to draw into, a pixel large, or null if there can't be any here. */
  private targetFor(colors: number, others: Target[1], samples: number) {
    const key = [colors, others, samples].join();
    const known = this.targets.get(key);
    if (known !== undefined) return known;
    const { gl } = this;
    const [before, held] = [gl.getParameter(gl.DRAW_FRAMEBUFFER_BINDING), gl.getParameter(gl.RENDERBUFFER_BINDING)] as [
      WebGLFramebuffer | null,
      WebGLRenderbuffer | null,
    ];
    const target = gl.createFramebuffer();
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, target);
    for (const [at, kind] of colors ? [[gl.COLOR_ATTACHMENT0, colors] as const, ...others] : others) {
      const buffer = gl.createRenderbuffer();
      gl.bindRenderbuffer(gl.RENDERBUFFER, buffer);
      // Pictures may go by a name that says less about them
      const exact = EXACT[kind] ?? kind;
      if (samples) gl.renderbufferStorageMultisample(gl.RENDERBUFFER, samples, exact, 1, 1);
      else gl.renderbufferStorage(gl.RENDERBUFFER, exact, 1, 1);
      gl.framebufferRenderbuffer(gl.DRAW_FRAMEBUFFER, at, gl.RENDERBUFFER, buffer);
    }
    if (!colors) gl.drawBuffers([gl.NONE]);
    const isWhole = gl.checkFramebufferStatus(gl.DRAW_FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE;
    gl.bindRenderbuffer(gl.RENDERBUFFER, held);
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, before);
    this.targets.set(key, isWhole ? target : null);
    return isWhole ? target : null;
  }

  private made: WebGLBuffer | null = null;
  private zeros() {
    if (this.made) return this.made;
    const { gl } = this;
    this.made = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, this.made);
    gl.bufferData(gl.ARRAY_BUFFER, ZEROS, gl.STATIC_DRAW);
    return this.made;
  }
}

/** All that's recorded, and what works on it: null where there's nothing to do that with. */
let recorded: Promise<{ compiler: Compiler; programs: Program[] } | null> = Promise.resolve(null);
let round = 0;
/** How much of the work on each of them is done by now. */
const worked = new Map<Program, number>();
window.pawfireShaders = {
  areComing: false,
  stops: false,
  part: 0,
  prepare: (season, shadows, scaled, phone, dark, how, samples, played) =>
    void prepare({ season, shadows, scaled, phone, dark, samples, played }, how),
  made: () => 0,
  onlyShows: (isTrue) => void (finishedPicture.isOnlyShown = isTrue),
  about: () => ({ count: 0, took: 0, longest: 0, unknown: 0 }),
  late: () => [],
  apart: () => [],
};

/** What someone holds in their hands, before the game says it. */
const isPhone = () => matchMedia('(pointer: coarse)').matches;
window.pawfireShaders.stops = !IS_APPLE && !isPhone();
/** How many colors a pixel has with the settings most play with. */
const USUAL_SAMPLES = 4;
const FILE = 'shaders.bin';
/** For how long nothing may come of the file until the game goes on without it, in ms: whatever waits for shaders waits for that too. */
const STALLS = 8000;

/** All of a file, or null if it isn't there or stops coming. */
async function fetchAll(path: string): Promise<Blob | null> {
  const stop = new AbortController();
  let patience = setTimeout(() => stop.abort(), STALLS);
  try {
    const answer = await fetch(path, { signal: stop.signal });
    if (!answer.ok || !answer.body) return null;
    const parts: BlobPart[] = [];
    const reader = answer.body.getReader();
    for (let next = await reader.read(); !next.done; next = await reader.read()) {
      parts.push(next.value);
      clearTimeout(patience);
      patience = setTimeout(() => stop.abort(), STALLS);
    }
    return new Blob(parts);
  } catch {
    return null;
  } finally {
    clearTimeout(patience);
  }
}

async function load() {
  const file = fetchAll(window.pawfireFiles?.[FILE] ?? FILE);
  if (document.readyState === 'loading')
    await new Promise((resolve) => document.addEventListener('DOMContentLoaded', resolve, { once: true }));
  const gl = document.querySelector('canvas')?.getContext('webgl2', ATTRIBUTES);
  if (!gl) return null;
  const compiler = new Compiler(gl, leaveOutRepeats(gl));
  const packed = await file;
  if (!packed) return null;
  const text = new Response(packed.stream().pipeThrough(new DecompressionStream('gzip'))).text();
  const { lines, ways, programs } = JSON.parse(await text) as Recorded;
  compiler.lines = lines;
  compiler.ways = ways ?? [];
  window.pawfireShaders.made = () => compiler.made.size;
  window.pawfireShaders.about = () => ({ ...compiler.about, unknown: compiler.unknown(programs).length });
  window.pawfireShaders.apart = () => compiler.apart(programs);
  window.pawfireShaders.late = () => compiler.late.splice(0);
  return { compiler, programs };
}

const isFor = ({ season, shadows, scaled, phone, played }: Look, program: Program) =>
  (program.rare !== 'played' || !!played) &&
  (program.seasons?.includes(season) ?? true) &&
  (program.shadows ?? shadows) === shadows &&
  (program.scaled ?? scaled) === scaled &&
  (program.phone ?? phone) === phone;

/** How long one takes about, for the loading screen: as long to compile as to finish it for each way that it's drawn with. */
const workOf = ({ draws = [] }: Program, { scaled, phone }: Look) =>
  1 + draws.filter((kinds, i) => i % 2 === 1 && kinds & kindOf(scaled, phone)).length;

/** Those to make, in groups: what's needed soonest is done with everything before the others begin. */
function choose(programs: Program[], look: Look, how: How) {
  const inTime = (time: Program['first']) => programs.filter(({ first }) => first === time);
  const [usual, seldom] = [false, true].map((isRare) => inTime(undefined).filter(({ rare }) => !!rare === isRare));
  const menu = [...inTime('always'), ...(how !== 'first' || look.dark ? inTime('dark') : [])];
  const isAll = how === 'all' || !!look.played || (how === 'gently' && isPhoneLike(look));
  const groups = how === 'first' ? [menu] : [[...menu, ...usual!], isAll ? seldom! : []];
  return groups.map((group) => group.filter((program) => isFor(look, program)));
}
const isPhoneLike = ({ phone }: Look) => phone || IS_APPLE;

/** The game waits for as long as they are coming, but not for what's only made `ahead` of being asked for. */
async function prepare(look: Look, how: How, isAhead = false) {
  const mine = ++round;
  window.pawfireShaders.areComing = !isAhead;
  try {
    localStorage.setItem(LAST, JSON.stringify(look));
    const all = await recorded;
    if (!all) return;
    const from = performance.now();
    const works = how === 'gently' ? WORKS_GENTLY : WORKS;
    let until = from + works;
    const isPhone = isPhoneLike(look);
    const groups = choose(all.programs, look, how);
    // What the menu shows is a part of what most come by, and nobody starts before all of that is there
    const awaited = new Set((how === 'first' ? choose(all.programs, look, 'usual') : groups).flat());
    const sum = (count: (program: Program) => number) => [...awaited].reduce((so, program) => so + count(program), 0);
    const work = sum((program) => workOf(program, look));
    let done = sum((program) => Math.min(worked.get(program) ?? 0, workOf(program, look)));
    const tell = (program: Program, now: number) => {
      const before = worked.get(program) ?? 0;
      if (before >= now) return;
      worked.set(program, now);
      done += now - before;
      window.pawfireShaders.part = done / work;
    };
    const make = async (program: Program) => {
      if (all.compiler.begin(program))
        await all.compiler.wait(how === 'gently' ? AT_ONCE_GENTLY : program.rare ? AT_ONCE_SELDOM : AT_ONCE);
      tell(program, 1);
      // Whatever was asked for since then takes these too
      if (mine !== round || performance.now() < until) return;
      await pause();
      until = performance.now() + works;
    };
    let drawn = 0;
    const isWanted = async () => {
      if (++drawn % (how === 'gently' ? 1 : DRAWS_AT_ONCE) === 0) await all.compiler.rest(isPhone);
      if (how === 'gently' && isPhone) await pause(WARMS_EVERY);
      else if (performance.now() >= until) {
        await pause();
        until = performance.now() + works;
      }
      return mine === round;
    };
    for (const group of groups) {
      for (const program of group) {
        await make(program);
        if (mine !== round) return;
      }
      await all.compiler.wait();
      for (const program of group) {
        if (!(await all.compiler.warm(program, look, isWanted))) return;
        tell(program, workOf(program, look));
      }
    }
    all.compiler.about.took += performance.now() - from;
    performance.mark(
      `shaders for ${look.season}${look.shadows ? '' : ' without shadows'}${look.scaled ? ', scaled' : ''}: ${how}`,
    );
  } catch {
    // Then the game makes them by itself
  } finally {
    if (mine === round) {
      window.pawfireShaders.areComing = false;
      // That comes next, once the island is there
      if (how === 'first') void prepare(look, 'usual', true);
    }
  }
}

function last(): Look {
  try {
    const { season, shadows, scaled, phone, samples } = JSON.parse(localStorage.getItem(LAST) ?? '');
    return {
      season: String(season),
      shadows: shadows !== false,
      scaled: scaled ?? isPhone(),
      phone: phone ?? isPhone(),
      dark: true,
      samples: samples ?? USUAL_SAMPLES,
    };
  } catch {
    return { season: '', shadows: true, scaled: isPhone(), phone: isPhone(), dark: true, samples: USUAL_SAMPLES };
  }
}

recorded = load().catch(() => null);
void prepare(last(), 'first');
