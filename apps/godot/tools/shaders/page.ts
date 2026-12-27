/**
 * Has the graphics driver compile the game's shaders while the game itself is still being loaded, all at once. Godot compiles one
 * after the other and waits for each, which takes several times as long. Drivers remember what they have compiled, so by the time
 * Godot asks for them, most are there.
 *
 * It has nothing to do with the game otherwise: without this file, or with an old one, everything is the same but slower the first
 * time. The game waits while `areComing` and says when to `goOn` (BrowserPage), as both at once would take longer than one after the
 * other.
 */
interface Recorded {
  /** Every line there is in any of them, once. */
  lines: string[];
  /** How many of the programs it takes until the first island is seen. They come first. */
  first: number;
  programs: Program[];
}
interface Program {
  /** Pairs of where in `lines` to begin, and how many of them. */
  vertex: number[];
  fragment: number[];
  /** Where the numbers of each corner go. */
  places: [number, string][];
  /** What the vertex shader hands back, for particles. */
  hands: [string[], number] | null;
}
declare global {
  interface Window {
    pawfireShaders: { areComing: boolean; goOn(): void };
  }
}
/** Which recording this is, put in by build.ts. */
declare const RECORDING: string;
/** Where the browser remembers which one it has compiled already. */
const DONE = 'pawfire.shaders';
/** For how long to work on them before the page gets its turn, in ms. */
const WORKS = 8;
/** How often to look whether they are done, in ms. */
const LOOKS = 20;
/** One that was compiled before has to take at most this share of the time, or it isn't remembered here. */
const REMEMBERED = 0.5;
/** How often to try that, as the game itself may hold it up. */
const TRIES = 5;

const pause = (ms = 0) => new Promise((resolve) => setTimeout(resolve, ms));

class Compiler {
  private readonly gl = document.createElement('canvas').getContext('webgl2');
  private readonly parallel = this.gl?.getExtension('KHR_parallel_shader_compile');
  private waiting: WebGLProgram[] = [];

  constructor(private readonly lines: string[]) {
    // As Godot does, since that changes what comes out
    for (const name of this.gl?.getSupportedExtensions() ?? []) this.gl!.getExtension(name);
  }

  /** Where it would only happen one after the other, the game would have to wait even longer. */
  get isUseful() {
    return !!this.parallel;
  }

  begin({ vertex, fragment, places, hands }: Program) {
    const gl = this.gl!;
    const program = gl.createProgram();
    for (const [kind, parts] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]] as const) {
      const shader = gl.createShader(kind)!;
      gl.shaderSource(shader, this.textOf(parts));
      gl.compileShader(shader);
      gl.attachShader(program, shader);
      gl.deleteShader(shader);
    }
    for (const [at, name] of places) gl.bindAttribLocation(program, at, name);
    if (hands) gl.transformFeedbackVaryings(program, hands[0], hands[1]);
    gl.linkProgram(program);
    this.waiting.push(program);
  }

  async finish() {
    const isDone = (program: WebGLProgram) => this.gl!.getProgramParameter(program, this.parallel!.COMPLETION_STATUS_KHR);
    while (!this.gl!.isContextLost() && !this.waiting.every(isDone)) await pause(LOOKS);
    this.waiting = [];
  }

  async all(programs: Program[]) {
    let until = performance.now() + WORKS;
    for (const program of programs) {
      this.begin(program);
      if (performance.now() < until) continue;
      await pause();
      until = performance.now() + WORKS;
    }
    await this.finish();
  }

  /** How long one takes, in ms. */
  async time(program: Program) {
    const began = performance.now();
    this.begin(program);
    await this.finish();
    return performance.now() - began;
  }

  end() {
    this.gl?.getExtension('WEBGL_lose_context')?.loseContext();
  }

  private textOf(parts: number[]) {
    const found: string[] = [];
    for (let i = 0; i < parts.length; i += 2) found.push(...this.lines.slice(parts[i]!, parts[i]! + parts[i + 1]!));
    return found.join('\n');
  }
}

let goOn = () => {};
/** Until the first island is there, which is held up by nothing then. */
const isThere = new Promise<void>((resolve) => (goOn = resolve));
window.pawfireShaders = { areComing: false, goOn };

async function compile() {
  // Another version of the browser begins anew
  const now = `${RECORDING} ${navigator.userAgent}`;
  // Not tried on phones yet, which have less memory
  if (localStorage.getItem(DONE) === now || matchMedia('(pointer: coarse)').matches) return;
  window.pawfireShaders.areComing = true;
  const answer = await fetch('shaders.bin');
  if (!answer.ok || !answer.body) return;
  const text = await new Response(answer.body.pipeThrough(new DecompressionStream('gzip'))).text();
  const { lines, first, programs } = JSON.parse(text) as Recorded;
  const compiler = new Compiler(lines);
  if (!compiler.isUseful) return;
  // Whether the game's own picture gets what this one has compiled is up to the browser and the driver, so one is tried twice
  const longest = programs.slice(0, first).reduce((one, other) => (other.fragment.length > one.fragment.length ? other : one));
  const alone = await compiler.time(longest);
  let isRemembered = false;
  for (let i = 0; i < TRIES && !isRemembered; i++) {
    const other = new Compiler(lines);
    const again = await other.time(longest);
    other.end();
    isRemembered = again <= Math.max(alone * REMEMBERED, LOOKS * 2);
  }
  if (!isRemembered) return compiler.end();
  await compiler.all(programs.slice(0, first));
  performance.mark('first shaders compiled');
  window.pawfireShaders.areComing = false;
  await isThere;
  await compiler.all(programs.slice(first));
  performance.mark('shaders compiled');
  compiler.end();
  localStorage.setItem(DONE, now);
}

compile()
  .catch(() => {})
  .finally(() => (window.pawfireShaders.areComing = false));
