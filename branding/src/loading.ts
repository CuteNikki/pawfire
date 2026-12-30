/**
 * Films the paw of the loading screen filling up, straight from the game's own page, as one loop: `bun loading.ts`.
 * Needs ffmpeg and Chrome.
 */
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chromium } from 'playwright';

const PAGE = join(import.meta.dir, '../../apps/godot/tools/page');
const OUT = join(import.meta.dir, '../loading');
const SIZE = 512;
/** GIFs count in hundredths of a second, so this is one that comes out even. */
const FPS = 25;
/**
 * The game's light rises with how much of it is there. Here it goes all the way up in this many seconds, with a moment of
 * rest at both ends.
 */
const RISES = 1.8;
const rising = (from: string) => `0%, 8% { transform: translateY(${from}) } 85%, 100% { transform: translateY(0) }`;
const STYLE = `
  #loading > div { width: ${SIZE * 0.86}px; height: ${SIZE * 0.86}px }
  body > :not(#loading), #loading > p { display: none }
  #loading .light { animation: light ${RISES}s ease-in-out infinite alternate }
  #loading .lit { animation: lit ${RISES}s ease-in-out infinite alternate }
  @keyframes light { ${rising('100%')} }
  @keyframes lit { ${rising('-100%')} }
`;

const html = await Bun.file(join(PAGE, 'shell.html')).text();
const picture = async (name: string) =>
  `data:image/svg+xml;base64,${Buffer.from(await Bun.file(join(PAGE, name)).arrayBuffer()).toString('base64')}`;
const page = html
  .replace(/<script[\s\S]*?<\/script>/g, '')
  // What Godot fills in, which would be text on the page
  .replaceAll(/\$GODOT\w+/g, '')
  .replace('paw.svg', await picture('paw.svg'))
  .replace('paw-lit.svg', await picture('paw-lit.svg'));

const frames = await mkdtemp(join(tmpdir(), 'pawfire-'));
const browser = await chromium.launch({ channel: 'chrome' });
const view = await browser.newPage({ viewport: { width: SIZE, height: SIZE } });
await view.setContent(page);
await view.addStyleTag({ content: STYLE });

/** Up and down again. */
const length = await view.evaluate(() => {
  const all = document.getAnimations();
  for (const one of all) one.pause();
  return Number(all[0]?.effect?.getTiming().duration) * 2;
});
const count = Math.round((length / 1000) * FPS);

for (const [kind, seeThrough] of [
  ['cream', false],
  ['clear', true],
] as const) {
  if (seeThrough) await view.addStyleTag({ content: '#loading, html, body { background: none !important }' });
  for (let i = 0; i < count; i++) {
    await view.evaluate(
      (time) => {
        for (const one of document.getAnimations()) one.currentTime = time;
      },
      (i / count) * length,
    );
    await view.screenshot({
      path: join(frames, `${kind}-${String(i).padStart(3, '0')}.png`),
      omitBackground: seeThrough,
    });
  }
}
await browser.close();

await Bun.$`mkdir -p ${OUT}`;
const from = (kind: string) => ['-framerate', String(FPS), '-i', join(frames, `${kind}-%03d.png`)];
const gif = (reserve: number) =>
  `split[a][b];[a]palettegen=reserve_transparent=${reserve}:stats_mode=full[p];[b][p]paletteuse=dither=none:alpha_threshold=128`;
await Promise.all([
  Bun.$`ffmpeg -v error -y ${from('cream')} -filter_complex ${gif(0)} -loop 0 ${join(OUT, 'paw.gif')}`,
  Bun.$`ffmpeg -v error -y ${from('clear')} -filter_complex ${gif(1)} -loop 0 ${join(OUT, 'paw-see-through.gif')}`,
  Bun.$`ffmpeg -v error -y ${from('clear')} -c:v libwebp_anim -lossless 1 -loop 0 ${join(OUT, 'paw-see-through.webp')}`,
]);
await rm(frames, { recursive: true });
console.log(`${count} pictures, ${length / 1000} s`);
