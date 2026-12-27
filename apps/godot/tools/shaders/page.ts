/**
 * Has the graphics driver compile the game's shaders while the game itself is still being loaded, all at once. Godot compiles one
 * after the other and waits for each, which takes ten times as long. Browsers and drivers remember what they have compiled, so by
 * the time Godot asks for them, most are there.
 *
 * It has nothing to do with the game otherwise: without this file, or with an old one, everything is the same but slower.
 */
interface Recorded {
  /** Every line there is in any of them, once. */
  lines: string[];
  programs: {
    /** Pairs of where in `lines` to begin, and how many of them. */
    vertex: number[];
    fragment: number[];
    /** Where the numbers of each corner go. */
    places: [number, string][];
    /** What the vertex shader hands back, for particles. */
    hands: [string[], number] | null;
  }[];
}
/** For how long to work on them before the page gets its turn, in ms. */
const WORKS = 8;
/** How often to look whether they are done, in ms. */
const LOOKS = 100;

const pause = (ms = 0) => new Promise((resolve) => setTimeout(resolve, ms));

async function compile(address: string) {
  const answer = await fetch(address);
  if (!answer.ok || !answer.body) return;
  const text = await new Response(answer.body.pipeThrough(new DecompressionStream('gzip'))).text();
  const { lines, programs } = JSON.parse(text) as Recorded;
  const gl = document.createElement('canvas').getContext('webgl2');
  const parallel = gl?.getExtension('KHR_parallel_shader_compile');
  // Where it would only happen one after the other, the game would have to wait even longer
  if (!gl || !parallel) return;
  // As Godot does, since that changes what comes out
  for (const name of gl.getSupportedExtensions() ?? []) gl.getExtension(name);
  const textOf = (parts: number[]) => {
    const found: string[] = [];
    for (let i = 0; i < parts.length; i += 2) found.push(...lines.slice(parts[i]!, parts[i]! + parts[i + 1]!));
    return found.join('\n');
  };
  const made: WebGLProgram[] = [];
  let until = performance.now() + WORKS;
  for (const { vertex, fragment, places, hands } of programs) {
    const program = gl.createProgram();
    for (const [kind, parts] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]] as const) {
      const shader = gl.createShader(kind)!;
      gl.shaderSource(shader, textOf(parts));
      gl.compileShader(shader);
      gl.attachShader(program, shader);
      gl.deleteShader(shader);
    }
    for (const [at, name] of places) gl.bindAttribLocation(program, at, name);
    if (hands) gl.transformFeedbackVaryings(program, hands[0], hands[1]);
    gl.linkProgram(program);
    made.push(program);
    if (performance.now() > until) {
      await pause();
      until = performance.now() + WORKS;
    }
  }
  while (made.some((program) => !gl.getProgramParameter(program, parallel.COMPLETION_STATUS_KHR))) await pause(LOOKS);
  performance.mark('shaders compiled');
  gl.getExtension('WEBGL_lose_context')?.loseContext();
}

compile('shaders.bin').catch(() => {});
