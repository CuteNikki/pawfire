// Other letters and other colors for the name, next to the same paw: bun earlier/wordmarks.ts FOLDER_WITH_TYPEFACES PICTURE OUT letters|colors|two [FACE]
// `two` shows the last two where a logo lives, on the covers for Steam: PICTURE is the folder with their scenes then.
import * as fontkit from 'fontkit';
import { chromium } from 'playwright';

import { PAD, PAW, TOES } from '../marks';

const [FACES, PICTURE, OUT, WHAT, CHOSEN = 'fredoka'] = process.argv.slice(2);
if (!FACES || !PICTURE || !OUT)
  throw new Error('bun earlier/wordmarks.ts TYPEFACES PICTURE OUT letters|colors|two [FACE]');

interface Colors {
  title: string;
  /** What the letters and the paw are filled with, from the top to the bottom. Flat steps if there are several. */
  letters: string[];
  paw: string[];
  line: string | null;
  flame: [outer: string, inner: string];
  /** What's behind it as an icon. */
  icon: string;
}
const NOW: Colors = {
  title: 'Now',
  letters: ['#fff6ea'],
  paw: ['#fff6ea'],
  line: '#2b2030',
  flame: ['#f5852f', '#ffe08a'],
  icon: '#453a6b',
};
/** The file, how heavy, and how much space between letters, in shares of their size. */
const LETTERS: Record<string, { file: string; weight?: number; gap?: number; title: string }> = {
  fredoka: {
    file: new URL('../fredoka.woff2', import.meta.url).pathname,
    weight: 700,
    gap: 0.05,
    title: 'As it is now, but straight',
  },
  caprasimo: { file: 'caprasimo', gap: 0.05, title: 'Caprasimo' },
  cherrybomb: { file: 'cherrybomb', gap: 0.05, title: 'Cherry Bomb' },
  dynapuff: { file: 'dynapuff', weight: 700, gap: 0.05, title: 'DynaPuff' },
  lilita: { file: 'lilita', gap: 0.05, title: 'Lilita' },
  chewy: { file: 'chewy', gap: 0.06, title: 'Chewy' },
};
const COLORS: Colors[] = [
  NOW,
  {
    title: 'Firelight: warm from below, wine line',
    letters: ['#fff3dc', '#ffdc9c', '#ffbf6b'],
    paw: ['#fff3dc', '#ffdc9c', '#ffbf6b'],
    line: '#4a1f33',
    flame: ['#f5702f', '#ffe08a'],
    icon: '#7a2f3f',
  },
  {
    title: 'Ember paw, cream name',
    letters: ['#fff6ea'],
    paw: ['#f5702f', '#ff9a3d', '#ffc65c'],
    line: '#3a1c33',
    flame: ['#f5702f', '#ffe08a'],
    icon: '#3f2a5c',
  },
  {
    title: 'Dusk: the sky of the pictures',
    letters: ['#fff1e6', '#ffd3c4', '#ffb3ae'],
    paw: ['#fff1e6', '#ffd3c4', '#ffb3ae'],
    line: '#4a2f6b',
    flame: ['#ff8a3d', '#ffe39a'],
    icon: '#8a5fa8',
  },
  {
    title: 'Cream with a rust line',
    letters: ['#fff6ea'],
    paw: ['#fff6ea'],
    line: '#b8431f',
    flame: ['#ffb02e', '#fff0b0'],
    icon: '#e8703a',
  },
  {
    title: 'Marshmallow and pine',
    letters: ['#fff6ea'],
    paw: ['#fff6ea'],
    line: '#1f4a45',
    flame: ['#f5852f', '#ffe08a'],
    icon: '#2f6b5e',
  },
  {
    title: 'Golden',
    letters: ['#ffd46b', '#ffb83f'],
    paw: ['#ffd46b', '#ffb83f'],
    line: '#5a2318',
    flame: ['#f0562a', '#fff0b0'],
    icon: '#5a2318',
  },
  {
    title: 'No line at all',
    letters: ['#fff6ea'],
    paw: ['#fff6ea'],
    line: null,
    flame: ['#ff8a3d', '#ffe08a'],
    icon: '#e8703a',
  },
];

const DROP = 'M.12-1.25C.16-.72.72-.4.72.28.72.74.4 1 0 1-.4 1-.72.74-.72.28-.72-.22-.12-.5.12-1.25Z';
const EM = 200;
let count = 0;
/** Letters and paw as one drawing, with a line of the same width around both. */
function logo({ file, weight, gap = 0 }: (typeof LETTERS)[string], colors: Colors, stacked = false) {
  const [edge, deep] = [13, 8];
  const opened = fontkit.openSync(file.startsWith('/') ? file : `${FACES}/${file}.ttf`) as fontkit.Font;
  const font = weight ? opened.getVariation({ wght: weight }) : opened;
  const has = font.hasGlyphForCodePoint(305);
  const { glyphs, positions } = font.layout(has ? 'Pawfıre' : 'Pawfire', { liga: false, dlig: false, clig: false });
  // As high as each other, whatever they count from
  const scale = (0.7 * EM) / glyphs[0]!.bbox.maxY;
  let x = 0;
  let letters = '';
  let flame = { x: 0, y: 0 };
  glyphs.forEach((glyph, i) => {
    let parts = glyph.path.scale(scale, -scale).toSVG().split(/(?=M)/).filter(Boolean);
    const { minX, maxX } = glyph.bbox;
    if (i === 4) {
      const top = (part: string) => Math.min(...(part.match(/-?[\d.]+/g) ?? []).map(Number).filter((_, n) => n % 2));
      if (!has) parts = parts.filter((part) => top(part) > Math.min(...parts.map(top)) + 1 || parts.length === 1);
      flame = { x: x + ((minX + maxX) / 2) * scale, y: Math.min(...parts.map(top)) };
    }
    letters += `<path transform="translate(${x} 0)" d="${parts.join('')}"/>`;
    // The flame needs room next to the f
    x += positions[i]!.xAdvance * scale + (i === 3 ? gap + 0.03 : gap) * EM;
  });
  x -= gap * EM;
  const size = stacked ? 0.62 : 0.41;
  const paws = [
    ...TOES.map(
      ([a, b, w, h, turn]) =>
        `<ellipse cx="${a}" cy="${b}" rx="${w}" ry="${h}" transform="rotate(${turn} ${a} ${b})"/>`,
    ),
    `<path d="${PAD}"/>`,
  ];
  const wide = PAW.width * size;
  const place = stacked
    ? `translate(${x / 2 - PAW.x * size} ${-440 * size - 205}) scale(${size})`
    : `translate(${-wide - 34 - (PAW.x - PAW.width / 2) * size} ${-440 * size + 3}) scale(${size})`;
  const drop = `<path transform="translate(${flame.x} ${flame.y - 44}) rotate(3) scale(29)" d="${DROP}"/>`;
  const around = colors.line
    ? `<g fill="${colors.line}" stroke="${colors.line}" stroke-width="${edge * 2}" stroke-linejoin="round">${letters}</g>` +
      `<g fill="${colors.line}" stroke="${colors.line}" stroke-width="${(edge * 2) / size}" stroke-linejoin="round" transform="${place}">${paws.join('')}</g>` +
      `<g fill="${colors.line}" stroke="${colors.line}" stroke-width="${(edge * 2) / 29}" stroke-linejoin="round">${drop}</g>`
    : '';
  const steps = (tones: string[], one: string, top: number, height: number, shares: number[]) => {
    const id = `c${count++}`;
    return (
      `<clipPath id="${id}">${one}</clipPath><g clip-path="url(#${id})">` +
      tones
        .map(
          (tone, i) =>
            `<rect x="-600" y="${i ? top + height * (shares[i] ?? 0) : -900}" width="3000" height="3000" fill="${tone}"/>`,
        )
        .join('') +
      `</g>`
    );
  };
  const shares = [0, 0.42, 0.74];
  const mark = paws.map((one, i) => {
    const [top, height] = i < 4 ? [TOES[i]![1] - TOES[i]![3], TOES[i]![3] * 2] : [262, 180];
    return steps(colors.paw, one, top, height, shares);
  });
  const inside =
    (colors.line && deep ? `<g transform="translate(0 ${deep})">${around}</g>` : '') +
    around +
    steps(colors.letters, letters, -0.7 * EM, 0.7 * EM, shares) +
    `<g transform="${place}">${mark.join('')}</g>` +
    `<g fill="${colors.flame[0]}">${drop}</g><path transform="translate(${flame.x} ${flame.y - 34}) rotate(3) scale(15)" d="${DROP}" fill="${colors.flame[1]}"/>`;
  const [left, top] = stacked ? [-edge - 4, -456] : [-wide - 34 - edge - 4, -218];
  const box = `${left} ${top} ${x - left + edge + 4} ${62 - top}`;
  const icon = `<svg viewBox="0 0 512 512"><rect width="512" height="512" rx="116" fill="${colors.icon}"/><g transform="translate(256 262) scale(.72) translate(-256 -268)">${colors.line ? `<g fill="${colors.line}" stroke="${colors.line}" stroke-width="56" stroke-linejoin="round">${paws.join('')}<g transform="translate(0 18)">${paws.join('')}</g></g>` : ''}${mark.join('')}</g></svg>`;
  return { svg: `<svg viewBox="${box}">${inside}</svg>`, icon };
}

const inline = async (path: string) =>
  `data:image/webp;base64,${Buffer.from(await Bun.file(path).bytes()).toString('base64')}`;
const picture = WHAT === 'two' ? '' : await inline(PICTURE);
const cell = (title: string, i: number, { svg, icon }: ReturnType<typeof logo>, dark: boolean) =>
  `<section><div class="scene">${svg}</div><div class="plain"><b>${WHAT === 'colors' ? String.fromCodePoint(65 + i) : i + 1}</b><span>${title}</span><div class="small ${dark ? 'on-dark' : ''}">${svg}</div>${icon}</div></section>`;
const cells =
  WHAT === 'colors'
    ? COLORS.map((colors, i) => cell(colors.title, i, logo(LETTERS[CHOSEN]!, colors), !colors.line))
    : Object.values(LETTERS).map((one, i) => cell(one.title, i, logo(one, NOW), false));

/** One of the last two on everything a logo is on: covers, lists, upright, the website and the dark menus. */
async function everywhere(one: (typeof LETTERS)[string]) {
  const wide = logo(one, NOW);
  const scene = async (name: string) => `background-image:url(${await inline(`${PICTURE}/steam-${name}.webp`)})`;
  return `<section class="all"><h1>${one.title}</h1>
<div class="cover header" style="${await scene('header')}">${wide.svg}</div>
<div class="row"><div class="cover upright" style="${await scene('library')}">${logo(one, NOW, true).svg}</div>
<div class="column"><div class="cover list" style="${await scene('behind')}">${wide.svg}</div>
<div class="cover list tiny" style="${await scene('behind')}">${wide.svg}</div>
<div class="site">${wide.svg}<i>Download</i><i>News</i></div>
<div class="menu">${logo(one, { ...NOW, line: '#75608a' }).svg}</div></div></div></section>`;
}
const TWO = `body{margin:0;padding:24px;display:grid;grid-template-columns:repeat(2,920px);gap:24px;background:#fff;font:600 22px Nunito,sans-serif;color:#2b2030}
.all{display:grid;gap:20px}h1{margin:0;font-size:34px}svg{display:block}.cover{background-size:cover;background-position:50%;display:grid;place-items:center;border-radius:12px}
.header{height:430px;align-items:start}.header svg{width:590px;margin-top:14px}
.row{display:grid;grid-template-columns:400px 1fr;gap:20px}.upright{height:600px;align-items:start}.upright svg{width:350px;margin-top:34px}
.column{display:grid;gap:20px;align-content:space-between;justify-items:start}.list{width:462px;height:174px;background-position:50% 78%}.list svg{width:440px}.tiny{width:120px;height:45px;border-radius:4px}.tiny svg{width:114px}
.site{width:100%;box-sizing:border-box;height:84px;background:#fbeedd;border-radius:12px;display:flex;align-items:center;gap:28px;padding:0 24px}.site svg{width:170px}.site i{font-style:normal}
.menu{width:100%;height:190px;background:#2b2030;border-radius:12px;display:grid;place-items:center}.menu svg{width:380px}`;
const SHEET = `
body{margin:0;padding:20px;display:grid;grid-template-columns:1fr 1fr;grid-auto-rows:max-content;gap:20px;background:#fff;font:500 24px Nunito,sans-serif;color:#2b2030}
section{border-radius:20px;overflow:hidden;border:2px solid #e8d9c6}
.scene{height:300px;background:url(${picture}) 50% 60%/cover;display:grid;place-items:center}.scene svg{width:640px;display:block}
.plain{height:92px;background:#fbeedd;display:flex;align-items:center;gap:18px;padding:0 24px}.plain b{font-size:36px}.plain span{flex:1}
.plain>svg{width:64px}.small{width:190px;display:grid}.on-dark{background:#453a6b;padding:8px;border-radius:10px}`;

const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
const page = await browser.newPage({ viewport: { width: WHAT === 'two' ? 1912 : 1840, height: 1000 } });
const shown = WHAT === 'two' ? await Promise.all([LETTERS.dynapuff!, LETTERS.chewy!].map(everywhere)) : cells;
await page.setContent(`<style>${WHAT === 'two' ? TWO : SHEET}</style>${shown.join('')}`);
await page.screenshot({ path: OUT, fullPage: true });
await browser.close();
