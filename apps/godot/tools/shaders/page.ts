/**
 * Compiles the game's shaders before the game asks for them, and hands them over once it does. Godot makes each at the moment it's
 * first drawn and waits for it, which stops everything for as long as that takes: up to several seconds where a lot is new. In here,
 * the graphics driver works on all of them at once, while the game itself is still being loaded.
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
}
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
    /** `prepare` begins with what an island takes that looks like that, and `made` is how many the game had to make by itself, for tests. */
    pawfireShaders: {
      areComing: boolean;
      prepare(season: string, shadows: boolean, scaled: boolean, phone: boolean, isPlaying: boolean): void;
      made(): number;
    };
  }
  interface WebGLProgram {
    wanted?: Wanted;
    /** The one that was compiled before, in its place. */
    ready?: WebGLProgram;
  }
  interface WebGLShader {
    text?: string;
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
/** For how long to work on them before the page gets its turn, in ms. */
const WORKS = 8;
/** How many to have the driver work on while someone plays, as pictures wait for all of them. Behind the loading screen, it gets all at once. */
const AT_ONCE = 2;
/** How often to look whether they are done, in ms. */
const LOOKS = 20;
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
  private readonly own;
  lines: string[] = [];

  constructor(private readonly gl: WebGL2RenderingContext) {
    this.parallel = gl.getExtension('KHR_parallel_shader_compile');
    // As Godot does, since that changes what comes out
    for (const name of gl.getSupportedExtensions() ?? []) gl.getExtension(name);
    this.own = {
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
      if (program?.ready) own.deleteProgram(program.ready);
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
    const textOf = (kind: number) => shaders.find((shader) => own.getShaderParameter(shader, gl.SHADER_TYPE) === kind)?.text ?? '';
    const key = keyOf(textOf(gl.VERTEX_SHADER), textOf(gl.FRAGMENT_SHADER), places, hands);
    const ready = this.ready.get(key);
    // Each has values of its own, so nobody else can have it as well
    this.ready.delete(key);
    program.ready = ready;
    program.wanted = undefined;
    if (ready) return;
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
    const { gl, own } = this;
    const [above, below] = [this.textOf(vertex), this.textOf(fragment)];
    const key = keyOf(above, below, places, hands);
    if (this.made.has(key) || this.begun.has(key)) return false;
    this.begun.add(key);
    const program = gl.createProgram();
    for (const [kind, text] of [
      [gl.VERTEX_SHADER, above],
      [gl.FRAGMENT_SHADER, below],
    ] as const) {
      const shader = gl.createShader(kind)!;
      own.shaderSource(shader, text);
      own.compileShader(shader);
      own.attachShader(program, shader);
      gl.deleteShader(shader);
    }
    this.finishLink(program, places, hands);
    this.ready.set(key, program);
    return true;
  }

  /** Until the driver is done with all of them, where that can be asked without waiting for it. */
  async finish() {
    if (!this.parallel) return;
    const isDone = (program: WebGLProgram) => this.own.getProgramParameter(program, this.parallel!.COMPLETION_STATUS_KHR);
    while (!this.gl.isContextLost() && ![...this.ready.values()].every(isDone)) await pause(LOOKS);
  }

  private textOf(parts: number[]) {
    const found: string[] = [];
    for (let i = 0; i < parts.length; i += 2) found.push(...this.lines.slice(parts[i]!, parts[i]! + parts[i + 1]!));
    return found.join('\n');
  }
}

/** All that's recorded, and what works on it: null where there's nothing to do that with. */
let recorded: Promise<{ compiler: Compiler; programs: Program[] } | null> = Promise.resolve(null);
let round = 0;
window.pawfireShaders = {
  areComing: false,
  prepare: (season, shadows, scaled, phone, isPlaying) => void prepare({ season, shadows, scaled, phone }, isPlaying),
  made: () => 0,
};

/** What someone holds in their hands, before the game says it. */
const isPhone = () => matchMedia('(pointer: coarse)').matches;
/** Phones only do this with ?shaders in the address: it's not tried on them yet, and they have less memory. */
const WISHED = 'shaders';

async function load() {
  if (isPhone() && !new URLSearchParams(location.search).has(WISHED)) return null;
  const answer = await fetch('shaders.bin');
  if (!answer.ok || !answer.body) return null;
  const text = new Response(answer.body.pipeThrough(new DecompressionStream('gzip'))).text();
  if (document.readyState === 'loading') await new Promise((resolve) => document.addEventListener('DOMContentLoaded', resolve, { once: true }));
  const gl = document.querySelector('canvas')?.getContext('webgl2', ATTRIBUTES);
  if (!gl) return null;
  const compiler = new Compiler(gl);
  const { lines, programs } = JSON.parse(await text) as Recorded;
  compiler.lines = lines;
  window.pawfireShaders.made = () => compiler.made.size;
  return { compiler, programs };
}

const isFor = ({ season, shadows, scaled, phone }: Look, program: Program) =>
  (program.seasons?.includes(season) ?? true) &&
  (program.shadows ?? shadows) === shadows &&
  (program.scaled ?? scaled) === scaled &&
  (program.phone ?? phone) === phone;

/** The game waits for as long as they are coming. */
async function prepare(look: Look, isPlaying = false) {
  const mine = ++round;
  window.pawfireShaders.areComing = true;
  try {
    localStorage.setItem(LAST, JSON.stringify(look));
    const all = await recorded;
    if (!all) return;
    let until = performance.now() + WORKS;
    let begun = 0;
    for (const program of all.programs) {
      if (!isFor(look, program) || !all.compiler.begin(program)) continue;
      if (isPlaying && ++begun % AT_ONCE === 0) await all.compiler.finish();
      if (performance.now() < until) continue;
      await pause();
      until = performance.now() + WORKS;
    }
    await all.compiler.finish();
    performance.mark(`shaders for ${look.season}${look.shadows ? '' : ' without shadows'}${look.scaled ? ', scaled' : ''}`);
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
    };
  } catch {
    return { season: '', shadows: true, scaled: isPhone(), phone: isPhone() };
  }
}

recorded = load().catch(() => null);
void prepare(last());

// For TypeScript to take it as a module, which only those can add to what the page has
export {};
