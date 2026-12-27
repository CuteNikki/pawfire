// bun tools/play.ts tools/shaders/record.ts --release --cold: writes down all shaders the game has the browser compile, into
// made/shaders.bin, for tools/shaders/page.ts to do that earlier. Again whenever shaders or Godot's version change: what's outdated in
// there does no harm, but takes time for nothing.
const [NOON, NIGHT] = [{ time: 'noon' }, { time: 'night' }];
const SEASONS = ['spring', 'summer', 'fall', 'winter', 'valentines', 'easter', 'pride', 'halloween', 'christmas', 'newyear'];
/** What everything that isn't about a season is recorded in. */
const USUAL = 'summer';
const through = (shadows: string) => [
  ...SEASONS.flatMap((season) => [NOON, NIGHT].map((time) => ({ season, ...time, shadows, weather: 'clear' }))),
  { season: USUAL, ...NIGHT, shadows, weather: 'storm' },
];
/** What's changed one after the other while someone plays, in as many pages: everything that takes shaders of its own. */
const TOURS: { season: string; shadows: string }[][] = [
  through('fine'),
  through('off'),
  [
    ...['clear', 'cloudy', 'rain', 'storm', 'fog', 'snow', 'blizzard'].flatMap((weather) => [NOON, NIGHT].map((time) => ({ weather, ...time }))),
    ...['sunset', 'evening', 'sunrise', 'night'].map((time) => ({ time, weather: 'clear', aurora: 'on' })),
  ].map((sky) => ({ ...sky, season: USUAL, shadows: 'fine' })),
];
/** How long each of them takes to be there with everything, in ms. */
const SETTLES = 1300;
/** Where to go meanwhile, for what's only seen there: around the fire, the dock, the woods, the meadow and the cove. */
const PLACES = [[3, 3], [-26, 60], [36, -88], [60, -6], [9, 7], [0, -9]] as const;
const DOES = ['wave', 'dance', 'sit', 'love', 'cry', 'sleep'];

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
    about.set(program, { ...of(program), at: recorded.length - 1 });
  });
  // Which of them are drawn with, since that was last emptied
  window.used = new Set();
  hear('useProgram', (program) => { if (program) used.add(of(program).at); });
})()`;

interface Heard {
  vertex: string;
  fragment: string;
  places: [number, string][];
  hands: [string[], number] | null;
}
/** What it's drawn for. */
interface Use {
  seasons: Set<string>;
  shadows: Set<boolean>;
}

export default async ({ open, sleep, bots }: any) => {
  const found = new Map<string, Heard & Use>();
  bots(12);
  await Promise.all(
    TOURS.map(async (tour, i) => {
      const args = ['--puppet', `--settings=${JSON.stringify({ auto_quality: false, ...tour[0] })}`];
      const page = await open(`tour ${i}`, { init: LISTEN, args });
      const tell = (what: object) => page.evaluate((text: string) => (window as any).puppet(text), JSON.stringify(what));
      const uses: { season: string; shadows: string; used: number[] }[] = [];
      // Godot also makes some that it never draws with, which takes as long
      let known = 0;
      const note = async ({ season, shadows }: (typeof tour)[number]) => {
        const { used, count }: { used: number[]; count: number } = await page.evaluate('({ used: [...used], count: recorded.length })');
        uses.push({ season, shadows, used: [...new Set([...used, ...Array.from({ length: count - known }, (_, i) => known + i)])] });
        known = count;
      };
      await page.until(/^ARRIVED/, 120);
      await note(tour[0]!);
      await tell({ join: `Tour ${i}` });
      await sleep(3000);
      for (const [at, settings] of tour.entries()) {
        const [x, z] = PLACES[at % PLACES.length]!;
        await tell({ settings, me: { x, z }, emote: DOES[at % DOES.length] });
        // What was there before may still be drawn for a moment
        await sleep(SETTLES / 2);
        await page.evaluate('used.clear()');
        await sleep(SETTLES);
        await note(settings);
      }
      // A few at a time, as all of them are longer than what can be said at once
      const heard: Heard[] = [];
      const count: number = await page.evaluate('recorded.length');
      while (heard.length < count) heard.push(...(await page.evaluate(`recorded.slice(${heard.length}, ${heard.length + 20})`)));
      for (const { season, shadows, used } of uses)
        for (const one of used.map((at) => heard[at]!)) {
          const key = JSON.stringify(one);
          const all = found.get(key) ?? { ...one, seasons: new Set(), shadows: new Set() };
          all.seasons.add(season);
          all.shadows.add(shadows !== 'off');
          found.set(key, all);
        }
      console.log(`${count} shaders, ${found.size} different ones by now`);
    }),
  );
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
  const programs = [...found.values()].map(({ vertex, fragment, seasons, shadows, ...others }) => ({
    vertex: parts(vertex),
    fragment: parts(fragment),
    ...others,
    ...(!seasons.has(USUAL) && { seasons: [...seasons] }),
    ...(shadows.size === 1 && { shadows: [...shadows][0] }),
  }));
  const packed = Bun.gzipSync(new TextEncoder().encode(JSON.stringify({ lines, programs })), { level: 9 });
  await Bun.write(`${import.meta.dir}/../../made/shaders.bin`, packed);
  const count = (season: string, shadows: boolean) =>
    programs.filter((one) => (one.seasons?.includes(season) ?? true) && (one.shadows ?? shadows) === shadows).length;
  console.log(`${programs.length} shaders, ${lines.length} lines, ${packed.length} bytes`);
  console.log(`With shadows and without: ${SEASONS.map((season) => `${season} ${count(season, true)} ${count(season, false)}`).join(', ')}`);
};
