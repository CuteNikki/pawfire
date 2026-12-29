// bun tools/play.ts tools/shaders/record.ts --release --cold: writes down all shaders the game has the browser compile, into
// made/shaders.bin, for tools/shaders/page.ts to do that earlier. Again whenever shaders or Godot's version change: what's outdated in
// there does no harm, but takes time for nothing. tools/shaders/check.ts says when that's so. With --to=build/other.bin, it only tries.
import { BENCHMARKS, runBenchmark } from './benchmark';
import { RECORDING, sourceOf } from './check';
import { kindOf } from './kind';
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
  { isPhone: true, looks: through('simple', SCALED) },
  { isPhone: true, looks: through('off', SCALED) },
  { isPhone: true, looks: skies('simple', SCALED) },
  // What they draw with high quality
  { isPhone: true, looks: through('fine', FULL) },
  { isPhone: true, looks: through('off', FULL) },
  { isPhone: true, looks: skies('fine', FULL) },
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
const PLACES = [
  [-26, 60],
  [36, -88],
  [60, -6],
  [9, 7],
  [0, -9],
] as const;
const DOES = ['wave', 'dance', 'sit', 'love', 'cry', 'sleep'];
/** Pages that draw something of their own, such as the map and pictures of fish. Each would stop the game the first time it's opened. */
const PAGES = ['list', 'character', 'catches', 'map', 'settings'];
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
  // How each of them is drawn with: where its corners come from, what it's drawn into and how it's mixed with what's there. Some graphics cards
  // only finish a program for all of that together.
  window.drawn = new Set();
  const gl = WebGL2RenderingContext;
  let [program, target, unit, buffer, mask, blend] = [null, null, 0, null, 15, [gl.ONE, gl.ZERO, gl.ONE, gl.ZERO, gl.FUNC_ADD]];
  const [on, textures, kinds, targets, shapes] = [new Set(), new Map(), new WeakMap(), new WeakMap(), new WeakMap()];
  const nothing = {};
  let shape = nothing;
  const aboutIt = (all, thing, make) => { if (!all.has(thing)) all.set(thing, make()); return all.get(thing); };
  const shapeNow = () => aboutIt(shapes, shape, () => ({ round: 0, places: [] }));
  const placeAt = (at) => { const its = shapeNow(); its.round++; return (its.places[at] ??= { isOn: false, divisor: 0, how: null }); };
  const wholeOf = (kind) => (kind >= gl.TEXTURE_CUBE_MAP_POSITIVE_X && kind <= gl.TEXTURE_CUBE_MAP_NEGATIVE_Z ? gl.TEXTURE_CUBE_MAP : kind);
  const setKind = (kind, format) => { const texture = textures.get(unit + ' ' + wholeOf(kind)); if (texture) kinds.set(texture, [format, 0]); };
  hear('useProgram', (next) => { program = next; });
  hear('enable', (what) => on.add(what));
  hear('disable', (what) => on.delete(what));
  hear('blendFuncSeparate', (...all) => { blend = [...all, blend[4]]; });
  hear('blendEquation', (how) => { blend = [...blend.slice(0, 4), how]; });
  hear('colorMask', (...all) => { mask = all.reduce((sum, is, i) => sum + (is ? 1 << i : 0), 0); });
  hear('activeTexture', (next) => { unit = next; });
  hear('bindTexture', (kind, texture) => { textures.set(unit + ' ' + kind, texture); });
  hear('texStorage2D', (kind, _, format) => setKind(kind, format));
  hear('texStorage3D', (kind, _, format) => setKind(kind, format));
  hear('texImage2D', (kind, level, format) => { if (!level) setKind(kind, format); });
  hear('texImage3D', (kind, level, format) => { if (!level) setKind(kind, format); });
  hear('bindRenderbuffer', (_, next) => { buffer = next; });
  hear('renderbufferStorage', (_, format) => { kinds.set(buffer, [format, 0]); });
  hear('renderbufferStorageMultisample', (_, samples, format) => { kinds.set(buffer, [format, samples]); });
  hear('bindFramebuffer', (kind, next) => { if (kind !== gl.READ_FRAMEBUFFER) target = next; });
  const attach = (at, thing) => { const its = aboutIt(targets, target, () => ({ parts: new Map(), hasColors: true })); if (thing) its.parts.set(at, thing); else its.parts.delete(at); };
  hear('framebufferTexture2D', (kind, at, _, texture) => { if (kind !== gl.READ_FRAMEBUFFER && target) attach(at, texture); });
  hear('framebufferTextureLayer', (kind, at, texture) => { if (kind !== gl.READ_FRAMEBUFFER && target) attach(at, texture); });
  hear('framebufferRenderbuffer', (kind, at, _, its) => { if (kind !== gl.READ_FRAMEBUFFER && target) attach(at, its); });
  hear('drawBuffers', (which) => { if (target) aboutIt(targets, target, () => ({ parts: new Map(), hasColors: true })).hasColors = which[0] !== gl.NONE; });
  hear('bindVertexArray', (next) => { shape = next ?? nothing; });
  hear('enableVertexAttribArray', (at) => { placeAt(at).isOn = true; });
  hear('disableVertexAttribArray', (at) => { placeAt(at).isOn = false; });
  hear('vertexAttribDivisor', (at, divisor) => { placeAt(at).divisor = divisor; });
  hear('vertexAttribPointer', (at, size, kind, isShare, stride) => { placeAt(at).how = [size, kind, isShare ? 1 : 0, 0, stride]; });
  hear('vertexAttribIPointer', (at, size, kind, stride) => { placeAt(at).how = [size, kind, 0, 1, stride]; });
  const placesFor = (gl) => {
    const its = of(program);
    its.takes ??= Array.from({ length: gl.getProgramParameter(program, gl.ACTIVE_ATTRIBUTES) }, (_, i) => gl.getActiveAttrib(program, i))
      .flatMap(({ name, type }) => { const at = gl.getAttribLocation(program, name); return at < 0 ? [] : Array.from({ length: type === gl.FLOAT_MAT4 ? 4 : type === gl.FLOAT_MAT3 ? 3 : 1 }, (_, i) => at + i); }).sort((a, b) => a - b);
    const { round, places } = shapeNow();
    const known = aboutIt((its.shapes ??= new WeakMap()), shape, () => ({ round: -1, says: [] }));
    if (known.round !== round) Object.assign(known, { round, says: its.takes.filter((at) => places[at]?.isOn && places[at].how).map((at) => [at, ...places[at].how, places[at].divisor]) });
    return known.says;
  };
  // Not what's drawn onto the page itself, as nobody could do that beforehand without it being seen
  const note = function (kind) {
    if (!program || !target || kind < gl.TRIANGLES || on.has(gl.RASTERIZER_DISCARD) || of(program).hands) return;
    const { parts, hasColors } = targets.get(target) ?? { parts: new Map(), hasColors: false };
    const color = hasColors ? kinds.get(parts.get(gl.COLOR_ATTACHMENT0)) : null;
    const depths = [...parts].filter(([at]) => at !== gl.COLOR_ATTACHMENT0).map(([at, thing]) => [at, kinds.get(thing)?.[0] ?? 0]).sort((a, b) => a[0] - b[0]);
    const samples = color?.[1] ?? kinds.get([...parts.values()][0])?.[1] ?? 0;
    drawn.add(of(program).at + '|' + JSON.stringify([placesFor(this), [color?.[0] ?? 0, depths, samples], on.has(gl.BLEND) ? blend : 0, mask, on.has(gl.SAMPLE_ALPHA_TO_COVERAGE) ? 1 : 0]));
  };
  for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) hear(name, note);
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
  /** How it's drawn with, and in which kinds of tours: see kind.ts. */
  draws: Map<string, number>;
  /** Whether only the benchmarks came by it, or only the gallery with one of everything next to all kinds of lamps. */
  rare?: 'played' | 'seldom';
}

export default async ({ open, sleep, bots }: any) => {
  // What it's recorded from, even if someone changes a shader before this is done
  const from = await sourceOf();
  const found = new Map<string, Heard & Use>();
  const played = new Map<string, Heard & Use>();
  bots(12);
  // The benchmarks first, as they take longest
  const waiting = [...BENCHMARKS.map((one) => () => play(one)), ...[...TOURS.entries()].map((one) => () => record(...one))];
  await Promise.all(
    Array.from({ length: AT_ONCE }, async () => {
      for (let next = waiting.shift(); next; next = waiting.shift()) await next();
    }),
  );
  // What only they came by may be needed at any time, as they don't say when that was. What the tours know as well is known better.
  for (const [key, { draws, ...one }] of played) {
    const known = found.get(key);
    if (!known) found.set(key, { ...one, draws });
    else for (const [how, kinds] of draws) known.draws.set(how, (known.draws.get(how) ?? 0) | kinds);
  }
  console.log(`the benchmarks take ${played.size}, ${[...played.keys()].filter((key) => found.get(key)?.rare === 'played').length} of them only seen there`);
  async function play({ isPhone, settings }: (typeof BENCHMARKS)[number]) {
    const page = await open(isPhone ? 'phone' : 'computer', { init: LISTEN, args: ['--puppet', `--settings=${JSON.stringify(settings)}`], ...(isPhone && PHONE) });
    await runBenchmark(page, sleep);
    const heard = await hearAll(page);
    for (const one of heard.filter(({ vertex }) => !isNeverDrawn(vertex))) {
      const key = JSON.stringify(one);
      const all = played.get(key) ?? { ...one, rare: 'played', first: new Set(), seasons: new Set(), shadows: new Set([true, false]), scaled: new Set([true, false]), phone: new Set(), draws: new Map() };
      all.phone.add(isPhone);
      played.set(key, all);
    }
    // It goes through every quality, so which size a picture had isn't known either
    await noteDraws(page, heard, played, kindOf(true, isPhone) | kindOf(false, isPhone));
    await page.context().close();
  }
  /** A few at a time, as all of them are longer than what can be said at once. */
  async function hearAll(page: any) {
    const heard: Heard[] = [];
    const count: number = await page.evaluate('recorded.length');
    while (heard.length < count) heard.push(...(await page.evaluate(`recorded.slice(${heard.length}, ${heard.length + 20})`)));
    return heard;
  }
  async function noteDraws(page: any, heard: Heard[], all: Map<string, Heard & Use>, kinds: number) {
    for (const one of (await page.evaluate('[...drawn]')) as string[]) {
      const split = one.indexOf('|');
      const draws = all.get(JSON.stringify(heard[Number(one.slice(0, split))]))?.draws;
      const how = one.slice(split + 1);
      draws?.set(how, (draws.get(how) ?? 0) | kinds);
    }
  }
  async function record(i: number, { isPhone, looks: tour }: (typeof TOURS)[number]) {
    const args = ['--puppet', `--settings=${JSON.stringify({ auto_quality: false, smoothing: '4', ...tour[0] })}`];
    const page = await open(`tour ${i}`, { init: LISTEN, args, ...(isPhone && PHONE) });
    const tell = (what: object) => page.evaluate((text: string) => (window as any).puppet(text), JSON.stringify(what));
    const uses: { season: string | null; shadows: string; resolution: string; time: string; isMenu: boolean; isGallery: boolean; used: number[] }[] = [];
    // Godot also makes some that it never draws with, which takes as long
    let known = 0;
    // Whatever comes with an island is made once, so that it was spring by then has nothing to do with it
    const note = async ({ season, shadows, resolution, time }: (typeof tour)[number], isMenu: boolean, isNew = false, isGallery = false) => {
      const { used, count }: { used: number[]; count: number } = await page.evaluate('({ used: [...used], count: recorded.length })');
      const made = Array.from({ length: count - known }, (_, i) => known + i);
      uses.push({ season: isNew ? null : season, shadows, resolution, time, isMenu, isGallery, used: [...new Set([...used, ...made])] });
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
      await note(settings, false, true, true);
      await page.evaluate('used.clear()');
    }
    await tell({ join: `Tour ${i}` });
    await sleep(3000);
    await note(tour[0]!, false, true);
    for (const [at, settings] of tour.entries()) {
      for (const [x, z] of [FIRE, PLACES[at % PLACES.length]!])
        await look(settings, false, { me: { x, z }, emote: DOES[at % DOES.length], do: `world.set_light(${settings.time !== NOON.time})` });
    }
    // Those are the same in every season
    for (const page of PAGES) {
      await tell({ do: `Ui.show_page("${page}")` });
      await sleep(SETTLES);
      await note(tour[0]!, false, true);
    }
    const heard = await hearAll(page);
    for (const { season, shadows, resolution, time, isMenu, isGallery, used } of uses)
      for (const one of used.map((at) => heard[at]!).filter(({ vertex }) => !isNeverDrawn(vertex))) {
        const key = JSON.stringify(one);
        const all: Heard & Use = found.get(key) ?? {
          ...one,
          rare: 'seldom',
          first: new Set(),
          seasons: new Set(),
          shadows: new Set(),
          scaled: new Set(),
          phone: new Set(),
          draws: new Map(),
        };
        if (!isGallery) delete all.rare;
        if (isMenu) all.first.add(time);
        if (season) all.seasons.add(season);
        all.shadows.add(shadows !== 'off');
        all.scaled.add(resolution === SCALED);
        all.phone.add(isPhone);
        found.set(key, all);
      }
    await noteDraws(page, heard, found, kindOf(tour[0]!.resolution === SCALED, isPhone));
    await page.context().close();
    console.log(`${heard.length} shaders, ${found.size} different ones by now`);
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
  const ways = [...new Set([...found.values()].flatMap(({ draws }) => [...draws.keys()]))];
  const wayOf = new Map(ways.map((way, i) => [way, i]));
  const programs = [...found.values()].map(({ first, seasons: _, shadows, scaled, phone, draws, rare, ...others }) => ({
    ...others,
    ...(draws.size && { draws: [...draws].flatMap(([way, kinds]) => [wayOf.get(way)!, kinds]) }),
    vertex: parts(others.vertex),
    fragment: parts(others.fragment),
    ...(rare && { rare }),
    ...(first.size && { first: first.has(NOON.time) ? 'always' : 'dark' }),
    ...(!isForAll(seasonsOf.get(withoutLight(others))!) && { seasons: [...seasonsOf.get(withoutLight(others))!] }),
    ...(shadows.size === 1 && { shadows: [...shadows][0] }),
    ...(scaled.size === 1 && { scaled: [...scaled][0] }),
    ...(phone.size === 1 && { phone: [...phone][0] }),
  }));
  const packed = Bun.gzipSync(new TextEncoder().encode(JSON.stringify({ from, lines, ways: ways.map((way) => JSON.parse(way) as unknown), programs })), {
    level: 9,
  });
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
  console.log(
    `${programs.length} shaders, ${lines.length} lines, ${packed.length} bytes, drawn with in ${ways.length} ways, ${programs.reduce((sum, { draws = [] }) => sum + draws.length / 2, 0)} together`,
  );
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
