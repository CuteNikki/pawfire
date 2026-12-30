// The pictures for the game's page on Steam and for libraries there: bun steam.ts FOLDER [PICTURES]. What's behind the logo are the scenes
// `steam-` of the film tool, and its scenes `shot-` are the screenshots: PICTURES=... bun run films steam shot. Sizes and rules:
// https://partner.steamgames.com/doc/store/assets
import { mkdirSync } from 'node:fs';
import { chromium } from 'playwright';

const [TO, FROM = TO] = process.argv.slice(2);
if (!TO) throw new Error('bun steam.ts FOLDER [PICTURES]');
mkdirSync(TO, { recursive: true });

const inline = async (path: string, type: string) =>
  `data:${type};base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;
const asImage = (svg: string) => `data:image/svg+xml;base64,${Buffer.from(svg).toString('base64')}`;
const WIDE = await Bun.file(new URL('../logo.svg', import.meta.url).pathname).text();
/** The paw above the word instead of in front of it, for upright pictures: both are where the wide one has them, in its own units. */
function stacked() {
  const word = WIDE.indexOf('<g transform="translate(229.');
  const paw = WIDE.slice(WIDE.indexOf('<g transform="translate(-16.'), word);
  const letters = WIDE.slice(word, WIDE.lastIndexOf('</g>'));
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 840 446"><g transform="translate(286 16) scale(1.25)">${paw}</g><g transform="translate(-212 236)">${letters}</g></svg>`;
}
const LOGO = asImage(WIDE);
const STACKED = asImage(stacked());

interface Picture {
  size: [width: number, height: number];
  /** Which scene is behind it, if any, how many times as large as it has to be, and around which spot, in shares of it. */
  scene?: string;
  zoom?: number;
  around?: [x: number, y: number];
  /** How wide the logo is, which is stacked on upright ones, and how far from the top, or in the middle. */
  logo?: number;
  top?: number;
}
const PICTURES: Record<string, Picture> = {
  'store/header_capsule': { size: [920, 430], scene: 'header', logo: 590, top: 14 },
  'store/small_capsule': { size: [462, 174], scene: 'behind', zoom: 1, around: [50, 78], logo: 440 },
  'store/main_capsule': { size: [1232, 706], scene: 'main', logo: 860, top: 52 },
  'store/vertical_capsule': { size: [748, 896], scene: 'tall', logo: 620, top: 40 },
  'store/page_background': { size: [1438, 810], scene: 'behind' },
  'library/library_capsule': { size: [600, 900], scene: 'library', logo: 530, top: 56 },
  'library/library_header': { size: [920, 430], scene: 'header', logo: 590, top: 14 },
  // No words are allowed on this one: Steam puts the logo on top
  'library/library_hero': { size: [3840, 1240], scene: 'hero' },
  'library/library_logo': { size: [1280, 306], logo: 1280 },
};

const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
for (const [name, { size, scene, zoom = 1, around = [50, 50], logo, top }] of Object.entries(PICTURES)) {
  const [width, height] = size;
  const page = await browser.newPage({ viewport: { width, height } });
  const at = `${around[0]}% ${around[1]}%`;
  const behind = scene
    ? `<img src="${await inline(`${FROM}/steam-${scene}.webp`, 'image/webp')}" style="inset:0;width:100%;height:100%;object-fit:cover;object-position:${at};transform:scale(${zoom});transform-origin:${at}">`
    : '';
  const place =
    top === undefined ? 'top:50%;transform:translate(-50%,-50%)' : `top:${top}px;transform:translateX(-50%)`;
  const front = logo ? `<img src="${width < height ? STACKED : LOGO}" style="left:50%;width:${logo}px;${place}">` : '';
  await page.setContent(`<style>body{margin:0;overflow:hidden}img{position:absolute}</style>${behind}${front}`);
  await page.evaluate(() => Promise.all([...document.images].map((one) => one.decode())));
  await page.screenshot({ path: `${TO}/${name}.png`, omitBackground: !scene });
  await page.close();
}
await browser.close();

/** What Steam shows first are the first four, when someone points at the game in a list. */
const SHOTS = [
  'evening',
  'dancing',
  'fishing',
  'aurora',
  'characters',
  'cooking',
  'christmas',
  'table',
  'hug',
  'crowd',
];
mkdirSync(`${TO}/screenshots`, { recursive: true });
await Promise.all(
  SHOTS.map((name, i) => {
    const to = `${TO}/screenshots/${String(i + 1).padStart(2, '0')}-${name}.jpg`;
    return Bun.$`ffmpeg -y -loglevel error -i ${FROM}/shot-${name}.webp -vf scale=out_range=pc,format=yuvj444p -q:v 1 ${to}`;
  }),
);
