import { isNeverDrawn } from './never';
import { leaveOutRepeats } from './repeats';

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
  programs: Program[];
}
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
}
/** What the island looks like, as far as it takes other shaders. */
interface Look {
  season: string;
  shadows: boolean;
  scaled: boolean;
  phone: boolean;
  /** Whether fires and lamps give light, for what comes first. */
  dark: boolean;
}
/** Only what the menu shows, as fast as possible, or everything: a few at a time while someone looks at the game, or as fast as possible. */
type How = 'first' | 'gently' | 'all';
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
     * and the benchmark. `about` has how many were compiled earlier, how long that took in all, and the longest that anything waited for one,
     * in ms.
     */
    pawfireShaders: {
      areComing: boolean;
      prepare(season: string, shadows: boolean, scaled: boolean, phone: boolean, dark: boolean, how: How): void;
      made(): number;
      about(): { count: number; took: number; longest: number };
    };
  }
  interface WebGLProgram {
    wanted?: Wanted;
    /** The one that was compiled before, in its place. */
    ready?: WebGLProgram;
    isStandIn?: boolean;
    /** Whether it only says how far away something is, for shadows. */
    isDark?: boolean;
  }
  interface WebGLShader {
    text?: string;
    /** Whether it's for corners or for pixels. To ask the browser that means to wait for the graphics card. */
    kind?: number;
  }
}

/** The same as Godot asks for, but for the better graphics card, where there are two. */
const ATTRIBUTES: WebGLContextAttributes = {
  alpha: false,
  depth: true,
  stencil: false,
  antialias: false,
  premultipliedAlpha: true,
  preserveDrawingBuffer: true,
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
/**
 * How many the driver works on at a time. That many keep all of its threads busy, and with everything at once the page would have to wait
 * for all of them with whatever it asks the graphics card next, also for the engine to go on loading.
 */
const AT_ONCE = 16;
/** The same while someone plays, as pictures wait for all of them. */
const AT_ONCE_GENTLY = 2;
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

class Compiler {
  private readonly parallel;
  /** Those that nobody has asked for yet. */
  private readonly ready = new Map<string, WebGLProgram>();
  /** What the game had to make by itself, as it came before they were begun. */
  readonly made = new Set<string>();
  /** Those that were begun, whether the game has them by now or not. */
  private readonly begun = new Set<string>();
  /** Those the driver isn't done with yet. */
  private readonly going = new Set<WebGLProgram>();
  private readonly own;
  private readonly warmer;
  private standIn: WebGLProgram | null = null;
  readonly about = { count: 0, took: 0, longest: 0 };
  lines: string[] = [];

  constructor(private readonly gl: WebGL2RenderingContext) {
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
    this.warmer = new Warmer(gl);
    this.listen();
    this.remember();
  }

  /** The game asks for this in every frame, and the browser would have it wait until the graphics card is done with everything before. */
  private remember() {
    const { gl } = this;
    const [enable, disable, getParameter] = [gl.enable.bind(gl), gl.disable.bind(gl), gl.getParameter.bind(gl)];
    let isScissor = false;
    gl.enable = (what) => {
      if (what === gl.SCISSOR_TEST) isScissor = true;
      enable(what);
    };
    gl.disable = (what) => {
      if (what === gl.SCISSOR_TEST) isScissor = false;
      disable(what);
    };
    gl.getParameter = (what: number) => (what === gl.SCISSOR_TEST ? isScissor : getParameter(what));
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
    gl.getShaderParameter = (shader: WebGLShader, about: number) => (about === gl.COMPILE_STATUS ? true : own.getShaderParameter(shader, about));
    gl.attachShader = (program, shader) => void wantedOf(program).shaders.push(shader);
    gl.detachShader = () => {};
    gl.bindAttribLocation = (program, at, name) => void wantedOf(program).places.push([at, name]);
    gl.transformFeedbackVaryings = (program: WebGLProgram, names: Iterable<string>, mode: number) => void (wantedOf(program).hands = [[...names], mode]);
    gl.linkProgram = (program) => this.link(program, wantedOf(program));
    gl.deleteProgram = (program) => {
      if (program?.ready && !program.ready.isStandIn) own.deleteProgram(program.ready);
      own.deleteProgram(program);
    };
    const all = gl as unknown as Record<string, (program: WebGLProgram | null, ...others: unknown[]) => unknown>;
    for (const name of ABOUT_PROGRAMS) {
      const before = all[name]!.bind(gl);
      all[name] = (program, ...others) => before(program?.ready ?? program, ...others);
    }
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
      // It has the game's own numbers from now on, which `Warmer` would replace if it isn't done by now
      this.going.delete(ready);
      return;
    }
    this.made.add(key);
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
  begin({ vertex, fragment, places, hands }: Program) {
    const [above, below] = [this.textOf(vertex), this.textOf(fragment)];
    const key = keyOf(above, below, places, hands);
    if (this.made.has(key) || this.begun.has(key)) return false;
    this.begun.add(key);
    const program = this.compile(above, below, places, hands);
    this.ready.set(key, program);
    this.going.add(program);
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
        this.learn(program);
      }
    return going.size;
  }

  /** Has the browser remember all about one that's done, or the game would wait for the graphics card with the first thing it asks. */
  private learn(program: WebGLProgram) {
    const { gl, own, about } = this;
    const from = performance.now();
    if (!own.getProgramParameter(program, gl.LINK_STATUS)) return;
    gl.getUniformLocation(program, ANY);
    gl.getUniformBlockIndex(program, ANY);
    this.warmer.warm(program);
    about.count++;
    about.longest = Math.max(about.longest, performance.now() - from);
  }

  /** Until the driver works on fewer than that. */
  async wait(most = 1) {
    while (this.count() >= most) await pause(LOOKS);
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

/**
 * Draws nothing with a program, once. Drivers only finish one when it's first drawn with, however long ago it was linked, and everything
 * waits for that. So it's better done before anyone plays.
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

  constructor(private readonly gl: WebGL2RenderingContext) {
    this.pictures = gl.getParameter(gl.MAX_TEXTURE_IMAGE_UNITS) as number;
    this.block = (gl.getParameter(gl.MAX_UNIFORM_BUFFER_BINDINGS) as number) - 1;
    this.most = gl.getParameter(gl.MAX_VERTEX_ATTRIBS) as number;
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
    gl.bindVertexArray(this.corners);
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, this.picture);
    gl.bindBuffer(gl.UNIFORM_BUFFER, this.numbers);
    work();
    gl.useProgram(program as WebGLProgram | null);
    gl.bindVertexArray(corners as WebGLVertexArrayObject | null);
    gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, picture as WebGLFramebuffer | null);
    gl.bindBuffer(gl.ARRAY_BUFFER, numbers as WebGLBuffer | null);
    gl.bindBuffer(gl.UNIFORM_BUFFER, block as WebGLBuffer | null);
  }

  warm(program: WebGLProgram) {
    const { gl } = this;
    this.keep(() => {
      if (program.isDark) gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, this.dark);
      gl.useProgram(program);
      const count = (about: number) => gl.getProgramParameter(program, about) as number;
      for (let i = 0; i < count(gl.ACTIVE_UNIFORMS); i++) {
        const uniform = gl.getActiveUniform(program, i);
        const kind = uniform && SAMPLERS[uniform.type];
        if (kind !== undefined)
          gl.uniform1iv(gl.getUniformLocation(program, uniform!.name), new Array<number>(uniform!.size).fill(this.pictures + (kind ?? 0)));
      }
      for (let i = 0; i < count(gl.ACTIVE_UNIFORM_BLOCKS); i++) gl.uniformBlockBinding(program, i, this.block);
      for (let at = 0; at < this.most; at++) gl.disableVertexAttribArray(at);
      // Zeros come from the other buffer, as one can only be for one thing
      gl.bindBuffer(gl.ARRAY_BUFFER, this.zeros());
      for (let i = 0; i < count(gl.ACTIVE_ATTRIBUTES); i++) {
        const { name, type } = gl.getActiveAttrib(program, i)!;
        const first = gl.getAttribLocation(program, name);
        if (first < 0) continue;
        for (let at = first; at < first + (COLUMNS[type] ?? 1); at++) {
          gl.enableVertexAttribArray(at);
          if (INTS.includes(type) || UINTS.includes(type)) gl.vertexAttribIPointer(at, 4, INTS.includes(type) ? gl.INT : gl.UNSIGNED_INT, 0, 0);
          else gl.vertexAttribPointer(at, 4, gl.FLOAT, false, 0, 0);
        }
      }
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    });
  }

  private made: WebGLBuffer | null = null;
  private zeros() {
    if (this.made) return this.made;
    const { gl } = this;
    this.made = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, this.made);
    gl.bufferData(gl.ARRAY_BUFFER, 3 * 4 * 4, gl.STATIC_DRAW);
    return this.made;
  }
}

/** All that's recorded, and what works on it: null where there's nothing to do that with. */
let recorded: Promise<{ compiler: Compiler; programs: Program[] } | null> = Promise.resolve(null);
let round = 0;
window.pawfireShaders = {
  areComing: false,
  prepare: (season, shadows, scaled, phone, dark, how) => void prepare({ season, shadows, scaled, phone, dark }, how),
  made: () => 0,
  about: () => ({ count: 0, took: 0, longest: 0 }),
};

/** What someone holds in their hands, before the game says it. */
const isPhone = () => matchMedia('(pointer: coarse)').matches;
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
  if (document.readyState === 'loading') await new Promise((resolve) => document.addEventListener('DOMContentLoaded', resolve, { once: true }));
  const gl = document.querySelector('canvas')?.getContext('webgl2', ATTRIBUTES);
  if (!gl) return null;
  leaveOutRepeats(gl);
  const compiler = new Compiler(gl);
  const packed = await file;
  if (!packed) return null;
  const text = new Response(packed.stream().pipeThrough(new DecompressionStream('gzip'))).text();
  const { lines, programs } = JSON.parse(await text) as Recorded;
  compiler.lines = lines;
  window.pawfireShaders.made = () => compiler.made.size;
  window.pawfireShaders.about = () => compiler.about;
  return { compiler, programs };
}

const isFor = ({ season, shadows, scaled, phone }: Look, program: Program) =>
  (program.seasons?.includes(season) ?? true) &&
  (program.shadows ?? shadows) === shadows &&
  (program.scaled ?? scaled) === scaled &&
  (program.phone ?? phone) === phone;

/** The game waits for as long as they are coming. */
async function prepare(look: Look, how: How) {
  const mine = ++round;
  window.pawfireShaders.areComing = true;
  try {
    localStorage.setItem(LAST, JSON.stringify(look));
    const all = await recorded;
    if (!all) return;
    const from = performance.now();
    let until = from + WORKS;
    const mostNeeded = all.programs.filter(({ first }) => first === 'always');
    const next = look.dark ? all.programs.filter(({ first }) => first === 'dark') : [];
    for (const program of how === 'first' ? [...mostNeeded, ...next] : all.programs) {
      if (!isFor(look, program) || !all.compiler.begin(program)) continue;
      await all.compiler.wait(how === 'gently' ? AT_ONCE_GENTLY : AT_ONCE);
      // Whatever was asked for since then takes these too
      if (mine !== round) return;
      if (performance.now() < until) continue;
      await pause();
      until = performance.now() + WORKS;
    }
    await all.compiler.wait();
    all.compiler.about.took += performance.now() - from;
    performance.mark(`shaders for ${look.season}${look.shadows ? '' : ' without shadows'}${look.scaled ? ', scaled' : ''}: ${how}`);
  } catch {
    // Then the game makes them by itself
  } finally {
    if (mine === round) window.pawfireShaders.areComing = false;
  }
}

function last(): Look {
  try {
    const { season, shadows, scaled, phone } = JSON.parse(localStorage.getItem(LAST) ?? '');
    return {
      season: String(season),
      shadows: shadows !== false,
      scaled: scaled ?? isPhone(),
      phone: phone ?? isPhone(),
      dark: true,
    };
  } catch {
    return { season: '', shadows: true, scaled: isPhone(), phone: isPhone(), dark: true };
  }
}

recorded = load().catch(() => null);
void prepare(last(), 'first');
