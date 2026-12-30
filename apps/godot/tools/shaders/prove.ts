// bun tools/play.ts tools/shaders/prove.ts --release: plays the whole benchmark, as a phone and as a computer, and says which shaders the
// browser had to make that made/shaders.bin doesn't have. Each of them stops the game for whoever sees it first, for seconds on a phone if
// there are many. Only if there's none does this remember that this very state of the game is fine, which export.sh asks for: check.ts knows
// when a shader changed, but not when the game begins to use one in another way, such as with a bigger picture. Takes about 5 minutes.
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';

import { BENCHMARKS, runBenchmark } from './benchmark';
import { RECORDING } from './check';
import { nameOf } from './name';
import { isNeverDrawn } from './never';
import { PROVEN, stateOf } from './proven';

/** Runs in the page before the game does. */
const LISTEN = `(() => {
  const all = WebGL2RenderingContext.prototype;
  const hear = (name, then) => { const own = all[name]; all[name] = function (...args) { then.call(this, ...args); return own.apply(this, args); }; };
  window.linked = [];
  hear('shaderSource', (shader, text) => { shader.said = text; });
  hear('attachShader', (program, shader) => (program.says ??= []).push(shader.said ?? ''));
  hear('linkProgram', (program) => linked.push({ at: performance.now(), says: program.says }));
})()`;
/** So little is only there for page.ts to hand over in place of what's never drawn. */
const TINY = 400;

export default async ({ open, sleep }: any) => {
  const state = stateOf();
  const { lines, programs } = JSON.parse(
    new TextDecoder().decode(Bun.gunzipSync(await Bun.file(RECORDING).bytes())),
  ) as {
    lines: string[];
    programs: { vertex: number[]; fragment: number[] }[];
  };
  const textOf = (parts: number[]) => {
    const found: string[] = [];
    for (let i = 0; i < parts.length; i += 2) found.push(...lines.slice(parts[i]!, parts[i]! + parts[i + 1]!));
    return found.join('\n');
  };
  const known = new Set(
    programs.flatMap(({ vertex, fragment }) => [textOf(vertex) + textOf(fragment), textOf(fragment) + textOf(vertex)]),
  );
  let missing = 0;
  await Promise.all(
    BENCHMARKS.map(async ({ isPhone, settings }) => {
      const called = isPhone ? 'phone' : 'computer';
      const args = ['--puppet', `--settings=${JSON.stringify(settings)}`];
      const size = isPhone
        ? { width: 402, height: 714, isMobile: true, hasTouch: true, deviceScaleFactor: 3 }
        : { width: 1600, height: 900 };
      const page = await open(called, { init: LISTEN, args, ...size });
      await runBenchmark(page, sleep);
      const texts: { at: number; says: string[] }[] = [];
      const count: number = await page.evaluate('linked.length');
      while (texts.length < count)
        texts.push(...(await page.evaluate(`linked.slice(${texts.length}, ${texts.length + 20})`)));
      const unknown = texts.filter(
        ({ says }) => says.join('').length > TINY && !says.some(isNeverDrawn) && !known.has(says.join('')),
      );
      console.log(`${called}: ${count} shaders, ${unknown.length} of them not in made/shaders.bin`);
      for (const { at, says } of unknown) console.log(`  after ${Math.round(at / 1000)} s: ${nameOf(says.join('\n'))}`);
      missing += unknown.length;
    }),
  );
  if (missing) return console.log('NOT PROVEN: record again (tools/shaders/record.ts), or have it look at more');
  if (!state)
    return console.log(
      'Nothing is missing, but some files here are changed and not committed, so nobody could tell what that was about',
    );
  mkdirSync(dirname(PROVEN), { recursive: true });
  await Bun.write(PROVEN, `${state}\n${(await Bun.file(PROVEN).exists()) ? await Bun.file(PROVEN).text() : ''}`);
  console.log(`PROVEN: ${state}`);
};
