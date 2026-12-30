// The pictures that links to the website show, one for each page, out of its films: bun share.ts [FOLDER]. `bun run films share` runs it, too.
// It puts them where Next finds them, next to each page.
import { mkdirSync } from 'node:fs';
import { chromium } from 'playwright';

const WEB = new URL('../../apps/web/', import.meta.url).pathname;
const PICTURES = `${WEB}public/pictures/`;
const TO = process.argv[2];
const [WIDTH, HEIGHT] = [1200, 630];

const inline = async (path: string, type: string) =>
  `data:${type};base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;
const picture = (name: string) => inline(`${PICTURES}${name}.webp`, 'image/webp');
/** A moment of a film, in seconds. Those that are cut out come as two, one of how see-through they are, after two for whoever can't play them. */
async function moment(file: string, at: number, isCutOut = false) {
  const filter = isCutOut
    ? ['-filter_complex', '[0:2]format=gbrp[seen];[0:3]format=gray[alpha];[seen][alpha]alphamerge']
    : [];
  const run = Bun.spawn(
    [
      'ffmpeg',
      '-loglevel',
      'error',
      '-i',
      `${PICTURES}${file}`,
      ...filter,
      '-ss',
      String(at),
      '-frames:v',
      '1',
      '-c:v',
      'png',
      '-f',
      'image2pipe',
      '-',
    ],
    { stdout: 'pipe' },
  );
  return `data:image/png;base64,${Buffer.from(await new Response(run.stdout).bytes()).toString('base64')}`;
}

/** What fills all of it, `zoom` times as large as it has to be, around a spot in shares of it. */
const behind = (src: string, zoom = 1, x = 50, y = 50) =>
  `<img src="${src}" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover;object-position:${x}% ${y}%;transform:scale(${zoom});transform-origin:${x}% ${y}%">`;
const title = (words: string, place: string, size = 104) => `<h1 style="${place};font-size:${size}px">${words}</h1>`;
const LOGO = `<img class="logo" src="${await inline(new URL('../logo.png', import.meta.url).pathname, 'image/png')}">`;
/** Someone cut out, whose feet are at `bottom`. */
const someone = (src: string, left: number, bottom: number, height: number, turn = 0) =>
  `<img src="${src}" style="position:absolute;left:${left}px;bottom:${bottom}px;height:${height}px;transform:rotate(${turn}deg)">`;
const snapshot = (src: string, left: number, top: number, turn: number, from = '50% 50%') =>
  `<div class="snapshot" style="left:${left}px;top:${top}px;transform:rotate(${turn}deg)"><img src="${src}" style="object-position:${from}"></div>`;
const bubble = (words: string, place: string, side: 'left' | 'right') =>
  `<p class="bubble ${side}" style="${place}">${words}</p>`;
const key = (letter: string, left: number, top: number, wide = 84) =>
  `<kbd style="left:${left}px;top:${top}px;width:${wide}px">${letter}</kbd>`;

/** Each of these in its own clothes, from left to right, and the row behind them. */
const FRONT = ['fox-8', 'mouse-10', 'cat-9', 'axolotl-8', 'raccoon-9', 'bunny-2', 'dog-2'];
const BACK = ['deer-9', 'monkey-1', 'sheep-8', 'bear-5', 'redPanda-9', 'otter-1'];
const row = async (who: string[], left: number, gap: number, bottom: number, height: number) =>
  (await Promise.all(who.map((one) => picture(`animals/${one}`))))
    .map((src, i) => someone(src, left + i * gap, bottom, height))
    .join('');

const PAGES: Record<string, () => Promise<string>> = {
  '': async () =>
    behind(await picture('hero-winter-night-wide'), 1, 50, 100) +
    LOGO.replace('class="logo"', 'class="logo" id="large"'),
  game: async () =>
    [
      behind(await picture('place-camp-day')),
      title('Fish. Cook. Dance.<br>Or do nothing at all.', 'left:0;right:0;top:44px;text-align:center', 84),
      snapshot(await picture('fishing'), 40, 278, -5, '30% 50%'),
      snapshot(await picture('dancing'), 776, 278, 5, '40% 50%'),
      snapshot(await picture('cooking'), 408, 256, -1, '45% 50%'),
    ].join(''),
  characters: async () =>
    [
      '<div class="glow"></div>',
      await row(BACK, 92, 158, 178, 300),
      await row(FRONT, -22, 158, -34, 370),
      title('Who will you be?', 'left:48px;top:40px', 100),
    ].join(''),
  guide: async () =>
    [
      behind(await picture('page-guide-day'), 1.5, 0, 92),
      title('How to play', 'left:64px;top:56px', 112),
      someone(await moment('animals/raccoon-9.avif', 1.2, true), 690, -70, 640),
      key('W', 158, 262),
      key('A', 64, 356),
      key('S', 158, 356),
      key('D', 252, 356),
      key('Space', 392, 356, 220),
    ].join(''),
  news: async () =>
    behind(await picture('dock')) + title("What's new", 'left:0;right:0;top:50px;text-align:center', 120),
  help: async () =>
    [
      '<div class="glow"></div>',
      someone(await moment('nothing-here.avif', 1.2, true), 330, -70, 640),
      bubble('How do I meet my friends?', 'left:56px;top:92px', 'right'),
      bubble('Do I need an account?', 'left:72px;top:300px', 'right'),
      bubble('Does it cost anything?', 'right:60px;top:70px', 'left'),
      bubble("I'm stuck!", 'right:170px;top:228px', 'left'),
      bubble('Is there a map?', 'right:36px;top:404px', 'left'),
    ].join(''),
  download: async () =>
    [
      behind(await picture('page-download-day'), 1.1, 0, 0),
      title('Get the game', 'left:64px;top:56px', 104),
      `<p class="below" style="left:66px;top:188px">For Windows and Linux</p>`,
      `<div class="window" style="left:400px;top:258px"><i></i><img src="${await picture('hero-summer-day-wide')}"></div>`,
    ].join(''),
  rules: async () => behind(await moment('hug.mp4', 7.5), 1, 50, 0) + title('Being kind', 'left:48px;bottom:40px', 84),
};

const STYLE = `
@font-face { font-family: Fredoka; src: url(${await inline(new URL('fredoka.woff2', import.meta.url).pathname, 'font/woff2')}); font-weight: 300 700 }
* { margin: 0; box-sizing: border-box }
body { position: relative; width: ${WIDTH}px; height: ${HEIGHT}px; overflow: hidden; font-family: Fredoka; color: #fff6e9 }
.logo { position: absolute; right: 32px; bottom: 26px; width: 210px }
.game .logo { right: auto; left: 50%; bottom: 16px; transform: translateX(-50%) }
.characters .logo { top: 72px; bottom: auto; width: 250px }
.download .logo { top: 72px; bottom: auto; width: 250px }
.guide .logo { right: auto; left: 60px }
#large { inset: 44px auto auto 50%; width: 660px; transform: translateX(-50%) }
h1 { position: absolute; font-weight: 700; line-height: 1.08; letter-spacing: -.01em; -webkit-text-stroke: 20px #2b2130; paint-order: stroke fill; stroke-linejoin: round }
.below { position: absolute; font-size: 44px; font-weight: 600; -webkit-text-stroke: 12px #2b2130; paint-order: stroke fill }
.glow { position: absolute; inset: 0; background: radial-gradient(circle at 50% 62%, #ffcf8a, #f29a52 48%, #c4481c) }
.snapshot { position: absolute; padding: 12px 12px 34px; border-radius: 10px; background: #fff6e9; box-shadow: 0 14px 34px #2b213066 }
.snapshot img { display: block; width: 360px; height: 236px; object-fit: cover; border-radius: 4px }
.bubble { position: absolute; padding: 16px 28px 18px; border-radius: 30px; background: #fff6e9; color: #2b2130; font-size: 33px; font-weight: 500; white-space: nowrap; box-shadow: 0 8px 22px #2b213040 }
.right { border-bottom-right-radius: 6px }
.left { border-bottom-left-radius: 6px }
kbd { position: absolute; display: grid; place-items: center; height: 84px; border-radius: 20px; border: 5px solid #2b2130; border-bottom-width: 13px; background: #fff6e9; color: #2b2130; font: 600 38px Fredoka }
.window { position: absolute; width: 900px; border: 5px solid #2b2130; border-radius: 20px; background: #2b2130; overflow: hidden; box-shadow: 0 20px 50px #2b213080 }
.window i { display: block; height: 34px; background: radial-gradient(circle at 20px 15px, #f07a4a 7px, transparent 8px), radial-gradient(circle at 44px 15px, #f6c667 7px, transparent 8px), radial-gradient(circle at 68px 15px, #8cc084 7px, transparent 8px) }
.window img { display: block; width: 100%; height: 326px; object-fit: cover; object-position: 50% 96% }
`;

const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
const page = await browser.newPage({ viewport: { width: WIDTH, height: HEIGHT } });
for (const [name, draw] of Object.entries(PAGES)) {
  const has = await draw();
  await page.setContent(`<style>${STYLE}</style><body class="${name}">${has}${name ? LOGO : ''}`);
  await page.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].map((one) => one.decode())]));
  if (TO) mkdirSync(TO, { recursive: true });
  const path = TO ? `${TO}/${name || 'home'}.jpg` : `${WEB}src/app/${name ? `${name}/` : ''}opengraph-image.jpg`;
  await page.screenshot({ path, type: 'jpeg', quality: 90 });
}
await browser.close();
