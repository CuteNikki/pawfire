// bun tools/compare/pictures/take.ts '[{"name":"noon","hour":12}]' or the name of a file with it: the same moment in Pawfire's own sky
// (tools/compare/page.ts) and in Godot (tests/scenes/sky.gd), and how far their colors are apart. Saves
// build/compare/<name>.png: Pawfire, Godot, and where they differ, eight times as much. See moment.ts for all there is to set.
// --no-export takes what was exported last.
import { mkdirSync } from 'node:fs';
import { chromium } from '../../../../pawfire/branding/src/node_modules/playwright-core';
import { USUAL, type Moment } from './moment';

const ROOT = `${import.meta.dir}/../../..`;
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const [GAME, OUT] = [`${ROOT}/build/compare-web`, `${ROOT}/build/compare`];
for (const folder of [GAME, OUT]) mkdirSync(folder, { recursive: true });
// Or Godot would import all pictures
await Bun.write(`${ROOT}/build/.gdignore`, '');
const given = process.argv[2] ?? '[]';
const all: Moment[] = [JSON.parse(/^\s*[[{]/.test(given) ? given : await Bun.file(given).text())].flat().map((one) => ({ ...USUAL, ...one }));

const page = await Bun.build({ entrypoints: [`${import.meta.dir}/page.ts`], outdir: GAME, target: 'browser', define: { 'import.meta.env.DEV': 'false' } });
if (!page.success) throw new Error(page.logs.join('\n'));
if (!process.argv.includes('--no-export')) {
  const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--export-debug', 'Web with tests', `${GAME}/game.html`]);
  const problems = `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line) && !/livekit|dynamic_library/.test(line));
  if (problems.length) console.log(problems.join('\n'));
}
const server = Bun.serve({
  port: 0,
  hostname: '127.0.0.1',
  async fetch(request) {
    const { pathname } = new URL(request.url);
    if (pathname === '/') return new Response('<!doctype html><style>*{margin:0}canvas{display:block}</style><script type="module" src="/page.js"></script>', { headers: { 'content-type': 'text/html' } });
    const file = Bun.file(`${GAME}${pathname}`);
    return (await file.exists()) ? new Response(file) : new Response(null, { status: 404 });
  },
});
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist'] });
const url = (png: Buffer) => `data:image/png;base64,${png.toString('base64')}`;

async function pawfire(spec: Moment) {
  const tab = await browser.newPage({ viewport: { width: spec.width, height: spec.height } });
  tab.on('console', (message) => console.log('pawfire:', message.text()));
  tab.on('pageerror', (error) => console.log('pawfire:', error.stack));
  await tab.goto(String(server.url));
  await tab.waitForFunction(() => 'show' in window);
  await tab.evaluate((spec) => (window as any).show(spec), spec);
  const png = await tab.screenshot();
  await tab.close();
  return png;
}
async function godot(spec: Moment) {
  const tab = await browser.newPage({ viewport: { width: spec.width, height: spec.height } });
  await tab.route('**/game.html', async (route) => {
    const text = await (await route.fetch()).text();
    const args = ['--', `--shot=${JSON.stringify(spec)}`, '--scene=res://tests/scenes/sky.tscn'];
    await route.fulfill({ body: text.replace('"args":[]', `"args":${JSON.stringify(args)}`), contentType: 'text/html' });
  });
  let [isReady, isBroken] = [false, false];
  tab.on('console', (message) => {
    const text = message.text();
    if (text.startsWith('SHOT')) isReady = true;
    else if (!/^Godot Engine|OpenGL API|^\s*$|^Build config|404/.test(text)) console.log(text);
  });
  tab.on('pageerror', (error) => {
    isBroken = true;
    console.log('godot:', error.message);
  });
  await tab.goto(`${server.url}game.html`);
  for (let i = 0; i < 300 && !isReady && !isBroken; i++) await Bun.sleep(50);
  if (!isReady) console.log('It never said SHOT');
  const png = await tab.screenshot();
  await tab.close();
  return png;
}
for (const spec of all) {
  const [theirs, mine] = [await pawfire(spec), await godot(spec)];
  const sheet = await browser.newPage({ viewport: { width: spec.width * 3, height: spec.height } });
  await sheet.setContent('<style>*{margin:0}canvas{display:block}</style>');
  const off = await sheet.evaluate(async (urls) => {
    const images = await Promise.all(urls.map(async (src) => {
      const image = new Image();
      image.src = src;
      await image.decode();
      return image;
    }));
    const { width, height } = images[0]!;
    const canvas = document.createElement('canvas');
    Object.assign(canvas, { width: width * 3, height });
    document.body.append(canvas);
    const context = canvas.getContext('2d')!;
    images.forEach((image, i) => context.drawImage(image, i * width, 0));
    const [a, b, c] = [0, 1, 2].map((i) => context.getImageData(i * width, 0, width, height)) as [ImageData, ImageData, ImageData];
    const counts = Array<number>(256).fill(0);
    let sum = 0;
    // By rows, from the top down
    const rows = Array<number>(8).fill(0);
    for (let i = 0; i < a.data.length; i += 4) {
      let most = 0;
      for (let k = 0; k < 3; k++) {
        const far = Math.abs(a.data[i + k]! - b.data[i + k]!);
        most = Math.max(most, far);
        c.data[i + k] = far * 8;
      }
      c.data[i + 3] = 255;
      counts[most]!++;
      sum += most;
      rows[Math.floor((i / 4 / width / height) * 8)]! += most;
    }
    context.putImageData(c, width * 2, 0);
    const pixels = width * height;
    const over = (steps: number) => Math.round((counts.slice(steps + 1).reduce((sum, one) => sum + one, 0) / pixels) * 1000) / 10;
    return { mean: Math.round((sum / pixels) * 100) / 100, over2: over(2), over8: over(8), over32: over(32), rows: rows.map((one) => Math.round((one / pixels) * 80) / 10) };
  }, [url(theirs), url(mine)]);
  await sheet.screenshot({ path: `${OUT}/${spec.name}.png` });
  await sheet.close();
  console.log(`${spec.name}: ${off.mean} steps apart on average, more than 2 in ${off.over2}%, 8 in ${off.over8}%, 32 in ${off.over32}%; by rows ${off.rows.join(' ')}`);
}
await browser.close();
await server.stop(true);
process.exit();
