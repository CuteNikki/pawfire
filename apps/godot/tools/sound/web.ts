/** The Godot version in a browser nobody sees or hears, for looking at what it plays. */
import { mkdirSync } from 'node:fs';
import { chromium, type Page } from '../../../pawfire/branding/src/node_modules/playwright-core';

export const ROOT = `${import.meta.dir}/../..`;
export const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const OUT = `${ROOT}/build/sound-web`;

export function exportGame() {
  mkdirSync(OUT, { recursive: true });
  const run = (...args: string[]) => {
    const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, ...args]);
    const problems = `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line));
    if (problems.length) console.log(problems.join('\n'));
  };
  run('--export-debug', 'Web', `${OUT}/index.html`);
  run('--script', 'tools/sound/pack.gd', '--', `${OUT}/sounds.pck`);
}

export function serve(more: Record<string, () => Response | Promise<Response>> = {}) {
  return Bun.serve({
    port: 0,
    hostname: '127.0.0.1',
    async fetch(request) {
      const { pathname } = new URL(request.url);
      if (more[pathname]) return more[pathname]();
      const file = Bun.file(`${OUT}${pathname === '/' ? '/index.html' : pathname}`);
      return (await file.exists()) ? new Response(file) : new Response(null, { status: 404 });
    },
  });
}

export const launch = () =>
  chromium.launch({
    channel: 'chrome',
    headless: true,
    args: ['--mute-audio', '--disable-features=LocalNetworkAccessChecks', '--enable-gpu', '--ignore-gpu-blocklist', '--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'],
  });

/** Runs in the page before anything else, and keeps an eye on whatever goes to the speakers. */
function listen() {
  const taps: { ears: AnalyserNode[]; into: GainNode; context: BaseAudioContext }[] = [];
  const connect = AudioNode.prototype.connect as (this: AudioNode, ...args: unknown[]) => unknown;
  AudioNode.prototype.connect = function (this: AudioNode, ...args: unknown[]) {
    const [to] = args;
    if (!(to instanceof AudioDestinationNode)) return connect.apply(this, args);
    let tap = taps.find(({ context }) => context === this.context);
    if (!tap) {
      const into = new GainNode(this.context, { channelCount: 2, channelCountMode: 'explicit' });
      const splitter = new ChannelSplitterNode(this.context, { numberOfOutputs: 2 });
      const ears = [0, 1].map((ear) => {
        const analyser = new AnalyserNode(this.context, { fftSize: 32768 });
        connect.call(splitter, analyser, ear);
        return analyser;
      });
      connect.call(into, splitter);
      connect.call(into, to);
      tap = { ears, into, context: this.context };
      taps.push(tap);
    }
    connect.call(this, tap.into);
    return to;
  } as typeof AudioNode.prototype.connect;
  /** How high both ears went in the last 0.7 seconds, for everything that plays. */
  Object.assign(window, {
    heard: () =>
      taps.map(({ ears }) =>
        ears.map((ear) => {
          const samples = new Float32Array(ear.fftSize);
          ear.getFloatTimeDomainData(samples);
          return samples.reduce((most, one) => Math.max(most, Math.abs(one)), 0);
        }),
      ),
  });
}
export const heard = (page: Page) => page.evaluate(() => (window as unknown as { heard: () => number[][] }).heard());

/** Opens a scene, and clicks on it once it runs, as browsers want that before they play anything. */
export async function open(browser: Awaited<ReturnType<typeof launch>>, url: string, scene: string, onLine: (line: string, page: Page) => void, args: string[] = []) {
  const context = await browser.newContext({ viewport: { width: 640, height: 360 }, permissions: ['microphone'] });
  const page = await context.newPage();
  await page.addInitScript(listen);
  await page.route('**/index.html', async (route) => {
    const text = await (await route.fetch()).text();
    await route.fulfill({ body: text.replace('"args":[]', `"args":${JSON.stringify(['--', `--scene=${scene}`, ...args])}`), contentType: 'text/html' });
  });
  page.on('console', (message) => onLine(message.text(), page));
  page.on('pageerror', (error) => console.log('page:', error.message));
  await page.goto(`${url}index.html`);
  await page.waitForSelector('#status', { state: 'detached', timeout: 30_000 }).catch(() => {});
  await Bun.sleep(1500);
  await page.mouse.click(300, 200);
  return page;
}
