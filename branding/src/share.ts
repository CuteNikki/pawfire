// The pictures that links to the website show, one for each page and each article of the news, out of its films: bun share.ts [FOLDER].
// `bun run films share` runs it, too. It puts them where Next finds them, next to each page, and those of the news in public/pictures/news.
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { chromium } from 'playwright';

import { NEWS } from '../../apps/web/src/content/news';
import { CREAM, INK } from './marks';
import { FONT } from './names';

const WEB = new URL('../../apps/web/', import.meta.url).pathname;
/** As in apps/godot/tools/film/film.ts, which puts them there. */
const PICTURES = process.env.PICTURES ?? `${WEB}public/pictures/`;
const TO = process.argv[2];
const [WIDTH, HEIGHT] = [1200, 630];

const inline = async (path: string, type: string) =>
  `data:${type};base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;
const picture = (name: string) => inline(`${PICTURES}${name}.webp`, 'image/webp');
/** A moment of a film, in seconds. */
async function moment(file: string, at: number) {
  const run = Bun.spawn(
    [
      'ffmpeg',
      '-loglevel',
      'error',
      '-i',
      `${PICTURES}${file}`,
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

/** How much room is between letters and how thick the line is, in shares of how high they are, and how much further that goes down. */
const [GAP, EDGE, DEEP] = [0.06, 0.1, 0.06];
/** Words in the logo's letters, `high` as a capital one. The line fills the holes in them: in those, it would leave only a dot open. */
function title(words: string, high = 60) {
  const scale = high / FONT.layout('H').glyphs[0]!.bbox.maxY;
  let [letters, filled] = ['', ''];
  words.split('\n').forEach((line, i) => {
    const { glyphs, positions } = FONT.layout(line, { liga: false, dlig: false, clig: false });
    let x = 0;
    glyphs.forEach((glyph, k) => {
      const at = `transform="translate(${x + positions[k]!.xOffset * scale} ${high * (0.5 + i * 1.5)})"`;
      const parts = glyph.path.scale(scale, -scale).toSVG().split(/(?=M)/).filter(Boolean);
      // Holes are drawn the other way around than what they are in
      const areas = parts.map(areaOf);
      const outer = Math.sign(areas.reduce((most, one) => (Math.abs(one) > Math.abs(most) ? one : most), 0));
      letters += `<path ${at} d="${parts.join('')}"/>`;
      filled += `<path ${at} d="${parts.filter((_, n) => Math.sign(areas[n]!) === outer).join('')}"/>`;
      x += positions[k]!.xAdvance * scale + GAP * high;
    });
  });
  const around = `${filled}<g transform="translate(0 ${DEEP * high})">${filled}</g>`;
  return `<svg class="title"><g fill="${INK}" stroke="${INK}" stroke-width="${EDGE * high * 2}" stroke-linejoin="round">${around}</g><g fill="${CREAM}">${letters}</g></svg>`;
}
/** How large what a line goes around is, less than 0 if it goes the other way. Only roughly, from one end of a curve to the next. */
function areaOf(path: string) {
  const ends = path
    .match(/[MLQC][^A-Z]*/g)!
    .map((one) => (one.match(/-?[\d.]+/g) ?? []).slice(-2).map(Number) as [number, number]);
  return ends.reduce((sum, [x, y], i) => {
    const [nextX, nextY] = ends[(i + 1) % ends.length]!;
    return sum + x * nextY - nextX * y;
  }, 0);
}
const LOGO = `<img class="logo" src="${await inline(new URL('../logo.png', import.meta.url).pathname, 'image/png')}">`;
const photoOf = (src: string, from = '50% 50%') => `<img class="photo" src="${src}" style="object-position:${from}">`;
const photo = async (name: string, from?: string) => photoOf(await picture(name), from);
const windowed = async (name: string) => `<i></i>${await photo(name, '50% 100%')}`;

/**
 * All but the first one are made the same way: the camp under a calm sky, for the title, a card that shows what it's about, and someone who
 * stands next to it.
 */
interface Drawing {
  season: 'spring' | 'summer' | 'fall' | 'winter';
  who: string;
  card: () => Promise<string>;
}
async function draw({ season, who, card }: Drawing) {
  const camp = await picture(`news-${season}`);
  return `<img class="camp" src="${camp}"><img class="camp calm" src="${camp}"><div class="card">${await card()}</div><img class="who" src="${await picture(`animals/${who}`)}">`;
}

const PAGES: Record<string, Drawing & { title: string }> = {
  game: {
    title: 'Fish. Cook. Dance.',
    season: 'summer',
    who: 'dog-0',
    card: async () =>
      `<div class="four">${(
        await Promise.all([
          photo('fishing', '30% 50%'),
          photo('cooking', '45% 50%'),
          photo('dancing', '40% 50%'),
          photo('swimming-day'),
        ])
      ).join('')}</div>`,
  },
  characters: {
    title: 'Who will you be?',
    season: 'spring',
    who: 'axolotl-9',
    card: async () => {
      const heads = ['sheep-3', 'monkey-9', 'mouse-10', 'deer-9', 'bear-5', 'bunny-11'].map(
        async (one) => `<span><img src="${await picture(`animals/${one}`)}"></span>`,
      );
      return `<div class="heads">${(await Promise.all(heads)).join('')}</div>`;
    },
  },
  guide: {
    title: 'How to play',
    season: 'fall',
    who: 'raccoon-10',
    card: async () =>
      `<div class="keys">${['W', 'A', 'S', 'D', 'Space'].map((key) => `<kbd class="${key}">${key}</kbd>`).join('')}</div>`,
  },
  news: { title: "What's new?", season: 'winter', who: 'mouse-11', card: () => photo('sea-weather-day') },
  help: {
    title: 'Any questions?',
    season: 'summer',
    who: 'cat-10',
    card: async () =>
      `<div class="chat asks">${['How do I meet my friends?', 'Is it free?', 'Do I need an account?'].map((words) => `<p>${words}</p>`).join('')}</div>`,
  },
  download: { title: 'Get the game', season: 'spring', who: 'redPanda-6', card: () => windowed('hero-fall-day-wide') },
  rules: { title: 'Being kind', season: 'fall', who: 'otter-1', card: async () => photoOf(await moment('hug.mp4', 4)) },
};

const ARTICLES: Record<string, Drawing> = {
  'jump-in': { season: 'summer', who: 'otter-3', card: () => photo('river-day', '40% 50%') },
  'easier-chat': {
    season: 'spring',
    who: 'monkey-9',
    card: async () =>
      `<div class="chat">${['/dnace', 'Did you mean <b>/dance</b>?', 'Yes, that one'].map((words) => `<p>${words}</p>`).join('')}</div>`,
  },
  'kinder-camps': { season: 'winter', who: 'sheep-1', card: () => photo('hug') },
  program: { season: 'fall', who: 'raccoon-9', card: () => windowed('hero-summer-day-wide') },
  rebuilt: { season: 'spring', who: 'dog-2', card: () => photo('fishing') },
  wardrobe: { season: 'summer', who: 'bunny-5', card: () => photo('wardrobe', '50% 60%') },
  sounds: { season: 'fall', who: 'fox-0', card: () => photo('cooking') },
  'your-camp': { season: 'summer', who: 'bear-4', card: () => photo('islands') },
  holidays: { season: 'winter', who: 'redPanda-9', card: () => photo('christmas', '50% 92%') },
  'one-cat': { season: 'fall', who: 'cat-0', card: () => photo('dock', '50% 100%') },
  online: { season: 'spring', who: 'deer-9', card: () => photo('crowd', '50% 70%') },
};

const STYLE = `
@font-face { font-family: Fredoka; src: url(${await inline(new URL('fredoka.woff2', import.meta.url).pathname, 'font/woff2')}); font-weight: 300 700 }
* { margin: 0; box-sizing: border-box }
body { position: relative; width: ${WIDTH}px; height: ${HEIGHT}px; overflow: hidden; font-family: Fredoka; color: #fff6e9 }
.logo { position: absolute; left: 50%; top: 52px; width: 644px; transform: translateX(-50%) }
.title { position: absolute; left: 52px; top: 95px; overflow: visible }
.camp { position: absolute; left: 0; top: 0; width: 100%; height: 100%; object-fit: cover }
/* Without the lines of the clouds, where the title is. Past the edges it would get darker, so it's larger than what's seen. */
.calm { transform: scale(1.1); filter: blur(28px); mask: linear-gradient(#000 190px, transparent 290px) }
.card { position: absolute; left: 52px; top: 190px; display: flex; flex-direction: column; width: 700px; height: 394px; padding: 12px; border-radius: 30px; background: #fff6e9; color: ${INK}; box-shadow: 0 18px 44px #2b213066 }
.who { position: absolute; left: 772px; bottom: -36px; height: 520px }
main .card { top: 92px; width: 740px; height: 446px }
main .who { left: 790px; height: 560px }
.photo { display: block; width: 100%; min-height: 0; flex: 1; object-fit: cover; border-radius: 20px }
.card i { height: 32px; margin-top: -6px; background: linear-gradient(45deg, transparent 44%, ${INK} 44% 56%, transparent 56%) right 14px top 7px / 15px 15px no-repeat, linear-gradient(-45deg, transparent 44%, ${INK} 44% 56%, transparent 56%) right 14px top 7px / 15px 15px no-repeat, linear-gradient(${INK}, ${INK}) right 48px top 13px / 16px 3px no-repeat }
.chat { display: grid; gap: 20px; margin: auto 28px; font-size: 42px; font-weight: 500 }
.chat p { justify-self: end; padding: 14px 28px 16px; border-radius: 28px 28px 6px 28px; background: #ffd9a8 }
.chat p:nth-child(2) { justify-self: start; border-radius: 28px 28px 28px 6px; background: #f3e3cf }
.asks p:nth-child(odd) { justify-self: start; border-radius: 28px 28px 28px 6px }
.asks p:nth-child(2) { justify-self: end; border-radius: 28px 28px 6px 28px }
.four { display: grid; grid-template: 1fr 1fr / 1fr 1fr; flex: 1; gap: 12px; min-height: 0 }
.four .photo { height: 100% }
.heads { display: grid; grid-template: 1fr 1fr / repeat(3, 1fr); flex: 1; gap: 12px; min-height: 0 }
.heads span { position: relative; overflow: hidden; border-radius: 20px; background: #ffd9a8 }
.heads img { position: absolute; left: 50%; top: -34px; height: 330px; transform: translateX(-50%) }
.keys { display: grid; grid-template-columns: repeat(3, 92px) 1fr; gap: 14px; align-items: center; margin: auto 44px }
.keys .W { grid-column: 2 }
.keys .A { grid-column: 1 }
.keys .Space { margin-left: 22px }
kbd { display: grid; place-items: center; height: 92px; border-radius: 20px; border: 5px solid ${INK}; border-bottom-width: 13px; background: #fff; font: 600 40px Fredoka }
`;

const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
const tab = await browser.newPage({ viewport: { width: WIDTH, height: HEIGHT } });
async function save(path: string, has: string) {
  await tab.setContent(`<style>${STYLE}</style>${has}`);
  await tab.evaluate(() => Promise.all([document.fonts.ready, ...[...document.images].map((one) => one.decode())]));
  mkdirSync(dirname(path), { recursive: true });
  await tab.screenshot({ path, type: 'jpeg', quality: 90 });
}
await save(
  TO ? `${TO}/home.jpg` : `${WEB}src/app/opengraph-image.jpg`,
  `<img class="camp" src="${await picture('hero-winter-night-wide')}" style="object-position:50% 100%">${LOGO}`,
);
// What shows a link says `Pawfire` next to it, so there's no logo on the others
for (const [name, page] of Object.entries(PAGES))
  await save(
    TO ? `${TO}/${name}.jpg` : `${WEB}src/app/${name}/opengraph-image.jpg`,
    (await draw(page)) + title(page.title, 54),
  );
for (const { id, title: words } of NEWS) {
  const has = await draw(ARTICLES[id]!);
  const path = `${TO ?? PICTURES}/news/${id}`;
  await save(`${path}.jpg`, has + title(words, 54));
  // On the website, the title is below it
  await save(`${path}-plain.jpg`, `<main>${has}</main>`);
}
await browser.close();
