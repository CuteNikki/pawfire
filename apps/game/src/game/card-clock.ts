/** Answers take a few frames to come. With more than this on their way, some frames aren't measured. */
const MOST = 8;
/** How much a new one counts against those before. */
const WEIGHT = 0.05;
const NANOSECONDS = 1e6;

/** What browsers that can tell call it by, which TypeScript doesn't know. */
interface Timer {
  TIME_ELAPSED_EXT: number;
  GPU_DISJOINT_EXT: number;
}

/** Measures how long the graphics card takes for a frame. Not every browser tells. */
export class CardClock {
  /** What a frame takes about now, in ms, once that's known. */
  time: number | null = null;
  /** Hears about each frame that was measured, in ms. */
  onTime: (time: number) => void = () => {};
  private timer: Timer | null;
  private isOn = false;
  private waiting: WebGLQuery[] = [];
  private running: WebGLQuery | null = null;

  constructor(readonly gl: WebGL2RenderingContext) {
    this.timer = gl.getExtension('EXT_disjoint_timer_query_webgl2') as Timer | null;
  }

  get canTell() {
    return this.timer !== null;
  }

  /** Only while someone wants to know. */
  setOn(on: boolean) {
    this.isOn = on;
    if (!on) this.time = null;
  }

  /** Before and after everything there is to draw. */
  start() {
    const { gl, timer } = this;
    if (!timer) return;
    this.listen(timer);
    if (!this.isOn || this.waiting.length >= MOST) return;
    this.running = gl.createQuery();
    if (this.running) gl.beginQuery(timer.TIME_ELAPSED_EXT, this.running);
  }
  stop() {
    if (!this.timer || !this.running) return;
    this.gl.endQuery(this.timer.TIME_ELAPSED_EXT);
    this.waiting.push(this.running);
    this.running = null;
  }

  private listen(timer: Timer) {
    const { gl, waiting } = this;
    if (!waiting.length) return;
    // Something else got in between, such as the card slowing down to save power
    const isOff = gl.getParameter(timer.GPU_DISJOINT_EXT) as boolean;
    for (let [first] = waiting; first && gl.getQueryParameter(first, gl.QUERY_RESULT_AVAILABLE); [first] = waiting) {
      const time = (gl.getQueryParameter(first, gl.QUERY_RESULT) as number) / NANOSECONDS;
      if (!isOff) {
        this.time = this.time === null ? time : this.time + (time - this.time) * WEIGHT;
        this.onTime(time);
      }
      gl.deleteQuery(first);
      waiting.shift();
    }
  }
}

/** What the graphics card is called, without everything that browsers put around it. */
export function cardName(gl: WebGL2RenderingContext) {
  const more = gl.getExtension('WEBGL_debug_renderer_info');
  const name = String(gl.getParameter(more ? more.UNMASKED_RENDERER_WEBGL : gl.RENDERER));
  return shortCard(name);
}

/** "ANGLE (NVIDIA, NVIDIA GeForce RTX 5070 Ti/PCIe/SSE2, OpenGL 4.6)" is a "GeForce RTX 5070 Ti". */
export function shortCard(name: string) {
  const inside = /^ANGLE \([^,]*, (.+), [^,]*\)$/.exec(name)?.[1] ?? name;
  return inside
    .replace(/^ANGLE \w+ Renderer: /, '')
    .replace(/^Vulkan [\d.]+ \((.+)\)$/, '$1')
    .replace(/(\/PCIe.*| \(0x\w+\).*| Direct3D.*|, or similar)$/, '')
    .replace(/^(NVIDIA )+/, '')
    .trim();
}
