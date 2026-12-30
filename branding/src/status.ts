// The pictures in someone's status at Discord, out of those of the website's animals: bun status.ts. `bun run films share` runs it, too.
// The game knows them by the names they have here: see game/net/discord/discord_status.gd.
import { mkdirSync, readdirSync } from 'node:fs';
import { chromium } from 'playwright';

const PICTURES = new URL('../../apps/web/public/pictures/', import.meta.url).pathname;
const SIZE = 256;
/** What of an animal's picture is seen, from its left and its top: the head, as Discord shows it round and tiny. */
const HEAD = { x: 95, y: 65, size: 620 };
const PLAIN = '-0.webp';
/** How wide those pictures are. */
const WIDTH = 810;

const inline = async (path: string, type: string) =>
  `data:${type};base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;

const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
const page = await browser.newPage();
mkdirSync(`${PICTURES}status`, { recursive: true });
async function take(name: string, size: number, content: string) {
  await page.setViewportSize({ width: size, height: size });
  await page.setContent(`<style>body { margin: 0; overflow: hidden } img { position: absolute }</style>${content}`);
  await page.locator('img').evaluate((image: HTMLImageElement) => image.decode());
  await page.screenshot({ path: `${PICTURES}status/${name}.png`, omitBackground: true });
}

const icon = await inline(new URL('../icon.png', import.meta.url).pathname, 'image/png');
await take('pawfire', SIZE * 2, `<img src="${icon}" width="${SIZE * 2}">`);
const scale = SIZE / HEAD.size;
for (const file of readdirSync(`${PICTURES}animals`).filter((one) => one.endsWith(PLAIN))) {
  const src = await inline(`${PICTURES}animals/${file}`, 'image/webp');
  const place = `left:${-HEAD.x * scale}px;top:${-HEAD.y * scale}px;width:${WIDTH * scale}px`;
  await take(
    file.replace(PLAIN, ''),
    SIZE,
    `<body style="background:radial-gradient(circle at 50% 40%,#fff3dc,#ffcf94)"><img src="${src}" style="${place}">`,
  );
}
await browser.close();
