// bun tools/play.ts tools/shaders/record.ts --release --cold: writes down all shaders the game has the browser compile, into
// made/shaders.bin, for tools/shaders/page.ts to do that earlier. Again whenever shaders or Godot's version change: what's outdated in
// there does no harm, but takes time for nothing.
const SKIES = [
  { time: 'night', weather: 'storm', season: 'summer' },
  { time: 'night', weather: 'clear', season: 'spring' },
  { time: 'noon', weather: 'snow', season: 'christmas' },
  { time: 'evening', weather: 'fog', season: 'fall' },
];

/** Runs in the page before the game does. */
const LISTEN = `(() => {
  const all = WebGL2RenderingContext.prototype;
  const about = new WeakMap();
  const of = (thing) => { if (!about.has(thing)) about.set(thing, { shaders: [], places: [], hands: null }); return about.get(thing); };
  const hear = (name, then) => { const own = all[name]; all[name] = function (...args) { then.call(this, ...args); return own.apply(this, args); }; };
  window.recorded = [];
  hear('createShader', () => {});
  hear('shaderSource', (shader, text) => { of(shader).text = text; });
  hear('compileShader', function (shader) { of(shader).isVertex = this.getShaderParameter(shader, this.SHADER_TYPE) === this.VERTEX_SHADER; });
  hear('attachShader', (program, shader) => of(program).shaders.push(of(shader)));
  hear('bindAttribLocation', (program, at, name) => of(program).places.push([at, name]));
  hear('transformFeedbackVaryings', (program, names, mode) => { of(program).hands = [names, mode]; });
  hear('linkProgram', (program) => {
    const { shaders, places, hands } = of(program);
    recorded.push({ vertex: shaders.find((one) => one.isVertex).text, fragment: shaders.find((one) => !one.isVertex).text, places, hands });
  });
})()`;

interface Heard {
  vertex: string;
  fragment: string;
  places: [number, string][];
  hands: [string[], number] | null;
}

export default async ({ open, sleep }: any) => {
  const found = new Map<string, Heard>();
  const listen = async (page: any) => {
    // One at a time, as all of them are longer than what can be said at once
    const count: number = await page.evaluate('recorded.length');
    for (let i = 0; i < count; i++) {
      const one: Heard = await page.evaluate(`recorded[${i}]`);
      found.set(JSON.stringify(one), one);
    }
    console.log(`${found.size} shaders`);
    await page.close();
  };
  const player = await open('player', { init: LISTEN });
  await player.until(/^ARRIVED/, 120);
  const first: number = await player.evaluate('recorded.length');
  await sleep(6000);
  await player.keyboard.press('Enter');
  await sleep(3000);
  await listen(player);
  for (const sky of SKIES) {
    const spec = { ...sky, wait: 4, fov: 50, camera: [9, 5, 14], at: [0, 1, 0], me: { x: 0, y: 1, z: 5 } };
    const page = await open(sky.weather, { init: LISTEN, args: ['--scene=res://tests/scenes/island_sky.tscn', `--shot=${JSON.stringify(spec)}`] });
    await page.until(/^SHOT/, 120);
    await listen(page);
  }
  // The same lines are in nearly all of them
  const lines: string[] = [];
  const places = new Map<string, number>();
  const parts = (text: string) => {
    const ranges: number[] = [];
    for (const line of text.split('\n')) {
      const next = ranges.length ? ranges.at(-2)! + ranges.at(-1)! : -1;
      if (next >= 0 && lines[next] === line) {
        ranges[ranges.length - 1]!++;
        continue;
      }
      if (!places.has(line)) places.set(line, lines.push(line) - 1);
      ranges.push(places.get(line)!, 1);
    }
    return ranges;
  };
  const programs = [...found.values()].map(({ vertex, fragment, ...others }) => ({ vertex: parts(vertex), fragment: parts(fragment), ...others }));
  const packed = Bun.gzipSync(new TextEncoder().encode(JSON.stringify({ lines, first, programs })), { level: 9 });
  await Bun.write(`${import.meta.dir}/../../made/shaders.bin`, packed);
  console.log(`${programs.length} shaders, ${first} of them for the first picture, ${lines.length} lines, ${packed.length} bytes`);
};
