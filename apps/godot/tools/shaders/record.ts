// bun tools/play.ts tools/shaders/record.ts --release --cold: writes down all shaders the game has the browser compile, into
// made/shaders.bin, for tools/shaders/page.ts to do that earlier. Again whenever shaders or Godot's version change: what's outdated in
// there does no harm, but takes time for nothing. tools/shaders/check.ts says when that's so. With --to=build/other.bin, it only tries.
import { RECORDING, sourceOf } from './check';
import { isNeverDrawn } from './never';

const [NOON, NIGHT] = [{ time: 'noon' }, { time: 'night' }];
const SEASONS = ['spring', 'summer', 'fall', 'winter', 'valentines', 'easter', 'pride', 'halloween', 'christmas', 'newyear'];
/** What everything that isn't about a season is recorded in. */
const USUAL = 'summer';
/** The resolution at which a picture is drawn as big as it's shown, and another one. */
const [FULL, SCALED] = ['full', 'most'];
const through = (shadows: string, resolution: string) => [
  ...SEASONS.flatMap((season) => [NOON, NIGHT].map((time) => ({ season, ...time, shadows, resolution, weather: 'clear' }))),
  { season: USUAL, ...NIGHT, shadows, resolution, weather: 'storm' },
  { season: USUAL, ...NIGHT, shadows, resolution, weather: 'clear', aurora: 'on' },
];
const skies = (shadows: string, resolution: string) =>
  [
    ...['clear', 'cloudy', 'rain', 'storm', 'fog', 'snow', 'blizzard'].flatMap((weather) => [NOON, NIGHT].map((time) => ({ weather, ...time }))),
    ...['sunset', 'evening', 'sunrise', 'night'].map((time) => ({ time, weather: 'clear', aurora: 'on' })),
  ].map((sky) => ({ ...sky, season: USUAL, shadows, resolution }));
/** What's changed one after the other while someone plays, in as many pages: everything that takes shaders of its own. */
const TOURS: { isPhone: boolean; looks: { season: string; shadows: string; resolution: string; time: string; weather: string; aurora?: string }[] }[] = [
  { isPhone: false, looks: through('fine', FULL) },
  { isPhone: false, looks: through('off', FULL) },
  { isPhone: false, looks: skies('fine', FULL) },
  { isPhone: false, looks: through('simple', SCALED) },
  { isPhone: false, looks: through('off', SCALED) },
  { isPhone: false, looks: skies('simple', SCALED) },
  // Their pixels are so fine that they never draw as many as there are
  { isPhone: true, looks: through('simple', SCALED) },
  { isPhone: true, looks: through('off', SCALED) },
  { isPhone: true, looks: skies('simple', SCALED) },
];
/** So many pages at a time. */
const AT_ONCE = 3;
const PHONE = {
  width: 390,
  height: 844,
  isMobile: true,
  hasTouch: true,
  deviceScaleFactor: 3,
  userAgent: 'Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36',
};
/** How long each of them takes to be there with everything, in ms. */
const SETTLES = 1300;
/** Where everything is looked at, as most players are there and most lamps are: around the fire. */
const FIRE = [3, 3] as const;
/** Where to go as well, for what's only seen there: one for each look, so there's an odd number of them for days and nights to take turns. */
const PLACES = [[-26, 60], [36, -88], [60, -6], [9, 7], [0, -9]] as const;
const DOES = ['wave', 'dance', 'sit', 'love', 'cry', 'sleep'];
/** How long it takes at most until one of everything was drawn, in seconds. */
const GALLERY = 120;

const TO = '--to=';
/**
 * How the light falls on something, and how big the picture is. Which lamps are near is a matter of chance, so whatever is there in every
 * season may need all of these in every season, not only in those in which that was seen.
 */
const LIGHT = /^#define (DISABLE_LIGHT_\w+|SHADOW_MODE\w+|LIGHT_USE_PSSM\w*|USE_ADDITIVE_LIGHTING|ADDITIVE_\w+|BASE_PASS|APPLY_TONEMAPPING)\s*$/gm;
const withoutLight = ({ vertex, fragment }: Heard) => (vertex + fragment).replace(LIGHT, '');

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
  /** At which times the menu takes it. */
  first: Set<string>;
  /** None for what was only made at a moment that says nothing about seasons. */
  seasons: Set<string>;
  shadows: Set<boolean>;
  scaled: Set<boolean>;
  phone: Set<boolean>;
}

export default async ({ open, sleep, bots }: any) => {
  // What it's recorded from, even if someone changes a shader before this is done
  const from = await sourceOf();
  const found = new Map<string, Heard & Use>();
  bots(12);
  const waiting = [...TOURS.entries()];
  await Promise.all(
    Array.from({ length: AT_ONCE }, async () => {
      for (let next = waiting.shift(); next; next = waiting.shift()) await record(...next);
    }),
  );
  async function record(i: number, { isPhone, looks: tour }: (typeof TOURS)[number]) {
    const args = ['--puppet', `--settings=${JSON.stringify({ auto_quality: false, ...tour[0] })}`];
    const page = await open(`tour ${i}`, { init: LISTEN, args, ...(isPhone && PHONE) });
    const tell = (what: object) => page.evaluate((text: string) => (window as any).puppet(text), JSON.stringify(what));
    const uses: { season: string | null; shadows: string; resolution: string; time: string; isMenu: boolean; used: number[] }[] = [];
    // Godot also makes some that it never draws with, which takes as long
    let known = 0;
    // Whatever comes with an island is made once, so that it was spring by then has nothing to do with it
    const note = async ({ season, shadows, resolution, time }: (typeof tour)[number], isMenu: boolean, isNew = false) => {
      const { used, count }: { used: number[]; count: number } = await page.evaluate('({ used: [...used], count: recorded.length })');
      const made = Array.from({ length: count - known }, (_, i) => known + i);
      uses.push({ season: isNew ? null : season, shadows, resolution, time, isMenu, used: [...new Set([...used, ...made])] });
      known = count;
    };
    await page.until(/^ARRIVED/, 120);
    await note(tour[0]!, tour[0]!.weather === 'clear', true);
    const look = async (settings: (typeof tour)[number], isMenu: boolean, does = {}) => {
      // At once, or lamps would still give light by day for a while
      await tell({ settings, settle: true, ...does });
      // What was there before may still be drawn for a moment
      await sleep(SETTLES / 2);
      await page.evaluate('used.clear()');
      await sleep(SETTLES);
      await note(settings, isMenu);
    };
    // The menu comes first, so what that takes is known before anything else is there. It's only what everyone has to wait for, and not
    // everything it could ever show.
    for (const settings of tour) if (settings.weather === 'clear' && !settings.aurora) await look(settings, true);
    // One of everything, as it's a matter of chance what is close enough to be seen, and which lamps are next to it
    for (const shadows of new Set(tour.map((one) => one.shadows))) {
      const settings = { ...tour[0]!, shadows };
      await tell({ settings, settle: true });
      await sleep(SETTLES);
      await note(settings, false, true);
      await page.evaluate('used.clear()');
      await tell({ gallery: [shadows !== 'off', settings.resolution === SCALED] });
      await page.until(/^GALLERY is done/, GALLERY);
      await note(settings, false, true);
    }
    await tell({ join: `Tour ${i}` });
    await sleep(3000);
    await note(tour[0]!, false, true);
    for (const [at, settings] of tour.entries()) {
      for (const [x, z] of [FIRE, PLACES[at % PLACES.length]!]) await look(settings, false, { me: { x, z }, emote: DOES[at % DOES.length] });
    }
    // A few at a time, as all of them are longer than what can be said at once
    const heard: Heard[] = [];
    const count: number = await page.evaluate('recorded.length');
    while (heard.length < count) heard.push(...(await page.evaluate(`recorded.slice(${heard.length}, ${heard.length + 20})`)));
    for (const { season, shadows, resolution, time, isMenu, used } of uses)
      for (const one of used.map((at) => heard[at]!).filter(({ vertex }) => !isNeverDrawn(vertex))) {
        const key = JSON.stringify(one);
        const all = found.get(key) ?? {
          ...one,
          first: new Set(),
          seasons: new Set(),
          shadows: new Set(),
          scaled: new Set(),
          phone: new Set(),
        };
        if (isMenu) all.first.add(time);
        if (season) all.seasons.add(season);
        all.shadows.add(shadows !== 'off');
        all.scaled.add(resolution === SCALED);
        all.phone.add(isPhone);
        found.set(key, all);
      }
    await page.context().close();
    console.log(`${count} shaders, ${found.size} different ones by now`);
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
  const seasonsOf = new Map<string, Set<string>>();
  for (const one of found.values()) seasonsOf.set(withoutLight(one), one.seasons.union(seasonsOf.get(withoutLight(one)) ?? new Set()));
  const isForAll = (seasons: Set<string>) => !seasons.size || seasons.has(USUAL);
  const programs = [...found.values()].map(({ first, seasons: _, shadows, scaled, phone, ...others }) => ({
    ...others,
    vertex: parts(others.vertex),
    fragment: parts(others.fragment),
    ...(first.size && { first: first.has(NOON.time) ? 'always' : 'dark' }),
    ...(!isForAll(seasonsOf.get(withoutLight(others))!) && { seasons: [...seasonsOf.get(withoutLight(others))!] }),
    ...(shadows.size === 1 && { shadows: [...shadows][0] }),
    ...(scaled.size === 1 && { scaled: [...scaled][0] }),
    ...(phone.size === 1 && { phone: [...phone][0] }),
  }));
  const packed = Bun.gzipSync(new TextEncoder().encode(JSON.stringify({ from, lines, programs })), { level: 9 });
  await Bun.write(process.argv.find((one) => one.startsWith(TO))?.slice(TO.length) ?? RECORDING, packed);
  const count = (season: string, shadows: boolean, isScaled: boolean, isPhone: boolean, first: string[] = []) =>
    programs.filter(
      ({ seasons, ...one }) =>
        (!first.length || first.includes(one.first ?? '')) &&
        (seasons?.includes(season) ?? true) &&
        (one.shadows ?? shadows) === shadows &&
        (one.scaled ?? isScaled) === isScaled &&
        (one.phone ?? isPhone) === isPhone,
    ).length;
  const first = (...times: string[]) => count(USUAL, true, false, false, times);
  console.log(`the menu takes ${first('always')} by day and ${first('always', 'dark')} at night, of ${count(USUAL, true, false, false)}`);
  console.log(`${programs.length} shaders, ${lines.length} lines, ${packed.length} bytes`);
  const kinds = [
    ['full size', false, false],
    ['scaled', true, false],
    ['phones', true, true],
  ] as const;
  for (const [name, isScaled, isPhone] of kinds)
    console.log(
      `${name}, with shadows and without: ${SEASONS.map((season) => `${season} ${count(season, true, isScaled, isPhone)} ${count(season, false, isScaled, isPhone)}`).join(', ')}`,
    );
};
