// __GL_SHADER_DISK_CACHE=0 bun tools/play.ts tools/shaders/late.ts --release: plays like someone new whose graphics driver knows nothing of
// the game yet, and says which shaders it had to compile by itself because they weren't there beforehand, which stops everything, and how
// long the longest frames took. Everything it names is missing in made/shaders.bin or came too late (tools/shaders/record.ts).
// With --phone as a phone, with --low without shadows and with a smaller picture.

const [WIDTH, HEIGHT] = [2560, 1353];
/** Frames that take longer than that can be seen, in ms. */
const LONG = 40;
/** What happens one after the other: what it's called, what the game is told, and for how long to look at it, in seconds. */
const STEPS: [string, object, number][] = [
  ['joins', { join: 'Late' }, 9],
  ['walks to the pier', { me: { x: -26, z: 60 } }, 3],
  ['looks at the lighthouse', { me: { x: 36, z: -88 } }, 3],
  ['night', { settings: { time: 'night' } }, 4],
  ['back to the fire', { me: { x: 3, z: 3 }, emote: 'dance' }, 3],
  ['storm', { settings: { weather: 'storm' } }, 5],
  ['noon', { settings: { time: 'noon', weather: 'clear' } }, 4],
  ['winter', { settings: { season: 'winter' } }, 6],
  ['halloween', { settings: { season: 'halloween', time: 'night' } }, 6],
  ['spring', { settings: { season: 'spring', time: 'sunset' } }, 6],
  ['cries', { emote: 'cry' }, 2],
];
const PHONE = { width: 390, height: 844, isMobile: true, hasTouch: true, deviceScaleFactor: 3 };
const LOW = { shadows: 'off', resolution: 'most' };

/** Runs in the page before the game does. */
const LISTEN = `(() => {
  const all = WebGL2RenderingContext.prototype;
  const hear = (name, then) => { const own = all[name]; all[name] = function (...args) { then.call(this, ...args); return own.apply(this, args); }; };
  window.links = []; window.frames = []; window.prepared = [];
  hear('shaderSource', (shader, text) => { shader.said = text; });
  hear('attachShader', (program, shader) => { (program.says ??= []).push(shader.said); });
  hear('linkProgram', (program) => (program.at = performance.now()) && links.push({ at: performance.now(), says: program.says.join('\\n'), made: window.pawfireShaders?.made() ?? 0 }));
  // What the game itself waits for in there, instead of the browser or the graphics card
  window.waits = [];
  for (const name of Object.getOwnPropertyNames(all)) {
    if (!/^(get|clientWait|readPixels|finish|draw|useProgram|link|compile|tex|buffer|blit|check)/.test(name) || typeof Object.getOwnPropertyDescriptor(all, name).value !== 'function') continue;
    const own = all[name];
    all[name] = function (...args) { const from = performance.now(); const answer = own.apply(this, args); const took = performance.now() - from; if (took > 5) waits.push([from, took, name, args[0]?.at]); return answer; };
  }
  const next = window.requestAnimationFrame.bind(window);
  let busy = 0;
  window.requestAnimationFrame = (then) => next((now) => { const from = performance.now(); then(now); busy += performance.now() - from; });
  let was = false;
  setInterval(() => { const is = window.pawfireShaders?.areComing ?? false; if (is !== was) prepared.push([performance.now(), is]); was = is; }, 4);
  let last = 0;
  const tick = (now) => { if (last) frames.push([now, now - last, busy]); last = now; busy = 0; next(tick); };
  next(tick);
})()`;

/** The numbers a shader takes that no other has say best which one it is. */
const nameOf = (text: string) =>
  text
    .match(/uniform MaterialUniforms[^{]*\{([\s\S]*?)\}/)?.[1]
    ?.match(/m_\w+/g)
    ?.slice(-7)
    .join(' ')
    .replaceAll('m_', '') ?? 'one of Godot itself';
const LIGHT = /^#define (DISABLE_LIGHT_(?:DIRECTIONAL|OMNI)|SHADOW_MODE\w+|USE_ADDITIVE_LIGHTING|ADDITIVE_\w+|BASE_PASS|MODE_RENDER_DEPTH|APPLY_TONEMAPPING|USE_INSTANCING)\s*$/gm;

export default async ({ open, sleep }: any) => {
  const isPhone = process.argv.includes('--phone');
  const settings = { auto_quality: false, season: 'camp', ...(process.argv.includes('--low') && LOW) };
  const page = await open('late', { init: LISTEN, width: WIDTH, height: HEIGHT, args: ['--puppet', `--settings=${JSON.stringify(settings)}`], ...(isPhone && PHONE) });
  const tell = (what: object) => page.evaluate((text: string) => (window as any).puppet(text), JSON.stringify(what));
  await page.until(/^ARRIVED/, 120);
  await sleep(6000);
  let count = 0;
  for (const [called, what, seconds] of STEPS) {
    const from: { at: number; made: number } = await page.evaluate('({ at: performance.now(), made: pawfireShaders.made() })');
    await tell(what);
    await sleep(seconds * 1000);
    const { late, frames, waits, prepared }: { prepared: [number, boolean][]; late: { at: number; says: string }[]; frames: [number, number, number][]; waits: [number, number, string, number?][] } = await page.evaluate(`({
      late: links.filter((one, i) => one.at >= ${from.at} && (links[i + 1]?.made ?? pawfireShaders.made()) > one.made),
      frames: frames.filter(([at]) => at >= ${from.at}),
      prepared: prepared.filter(([at]) => at >= ${from.at}),
      waits: waits.filter(([at]) => at >= ${from.at}),
    })`);
    const long = frames.filter(([, took]) => took > LONG);
    console.log(`${called}: ${late.length} late, frames over ${LONG} ms: ${long.map(([at, took, busy]) => `${Math.round(took)} (${((at - from.at) / 1000).toFixed(1)} s, ${Math.round(busy)} of it the game)`).join(', ') || 'none'}`);
    if (prepared.length) console.log(`  shaders were prepared: ${prepared.map(([at, is]) => `${is ? 'from' : 'until'} ${((at - from.at) / 1000).toFixed(1)} s`).join(' ')}`);
    for (const [at, took, name, linked] of waits) console.log(`  ${((at - from.at) / 1000).toFixed(1)} s waited ${Math.round(took)} for ${name}${linked ? ` of one that was begun ${Math.round(at - linked)} ms before` : ''}`);
    for (const { at, says } of late) console.log(`  ${((at - from.at) / 1000).toFixed(1)} s ${nameOf(says)} | ${[...new Set([...says.matchAll(LIGHT)].map(([, name]) => name))].join(' ')}`);
    count += late.length;
  }
  await page.shot('late');
  console.log(`${count} shaders came late`);
};
