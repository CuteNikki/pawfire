// Other letters and other colors for the name, next to the same paw: bun earlier/wordmarks.ts FOLDER_WITH_TYPEFACES PICTURE OUT letters|colors [FACE]
import * as fontkit from 'fontkit';
import { chromium } from 'playwright';

import { PAD, PAW, TOES } from '../marks';

const [FACES, PICTURE, OUT, WHAT, CHOSEN = 'fredoka'] = process.argv.slice(2);
if (!FACES || !PICTURE || !OUT) throw new Error('bun earlier/wordmarks.ts TYPEFACES PICTURE OUT letters|colors [FACE]');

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
function logo({ file, weight, gap = 0 }: (typeof LETTERS)[string], colors: Colors, edge = 13, deep = 8) {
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
    x += positions[i]!.xAdvance * scale + gap * EM;
  });
  const size = 0.41;
  const paws = [
    ...TOES.map(
      ([a, b, w, h, turn]) =>
        `<ellipse cx="${a}" cy="${b}" rx="${w}" ry="${h}" transform="rotate(${turn} ${a} ${b})"/>`,
    ),
    `<path d="${PAD}"/>`,
  ];
  const wide = PAW.width * size;
  const place = `translate(${-wide - 34 - (PAW.x - PAW.width / 2) * size} ${-440 * size + 3}) scale(${size})`;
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
  const [left, top] = [-wide - 34 - edge - 4, -218];
  const box = `${left} ${top} ${x - left + edge + 4} ${218 + 62}`;
  const icon = `<svg viewBox="0 0 512 512"><rect width="512" height="512" rx="116" fill="${colors.icon}"/><g transform="translate(256 262) scale(.72) translate(-256 -268)">${colors.line ? `<g fill="${colors.line}" stroke="${colors.line}" stroke-width="56" stroke-linejoin="round">${paws.join('')}<g transform="translate(0 18)">${paws.join('')}</g></g>` : ''}${mark.join('')}</g></svg>`;
  return { svg: `<svg viewBox="${box}">${inside}</svg>`, icon };
}

const picture = `data:image/webp;base64,${Buffer.from(await Bun.file(PICTURE).bytes()).toString('base64')}`;
const cell = (title: string, i: number, { svg, icon }: ReturnType<typeof logo>, dark: boolean) =>
  `<section><div class="scene">${svg}</div><div class="plain"><b>${WHAT === 'colors' ? String.fromCodePoint(65 + i) : i + 1}</b><span>${title}</span><div class="small ${dark ? 'on-dark' : ''}">${svg}</div>${icon}</div></section>`;
const cells =
  WHAT === 'colors'
    ? COLORS.map((colors, i) => cell(colors.title, i, logo(LETTERS[CHOSEN]!, colors), !colors.line))
    : Object.values(LETTERS).map((one, i) => cell(one.title, i, logo(one, NOW), false));
const browser = await chromium.launch({ channel: 'chrome', chromiumSandbox: true });
const page = await browser.newPage({ viewport: { width: 1840, height: 1000 } });
await page.setContent(`<style>
body{margin:0;padding:20px;display:grid;grid-template-columns:1fr 1fr;grid-auto-rows:max-content;gap:20px;background:#fff;font:500 24px Nunito,sans-serif;color:#2b2030}
section{border-radius:20px;overflow:hidden;border:2px solid #e8d9c6}
.scene{height:300px;background:url(${picture}) 50% 60%/cover;display:grid;place-items:center}.scene svg{width:640px;display:block}
.plain{height:92px;background:#fbeedd;display:flex;align-items:center;gap:18px;padding:0 24px}.plain b{font-size:36px}.plain span{flex:1}
.plain>svg{width:64px}.small{width:190px;display:grid}.on-dark{background:#453a6b;padding:8px;border-radius:10px}</style>${cells.join('')}`);
await page.screenshot({ path: OUT, fullPage: true });
await browser.close();
