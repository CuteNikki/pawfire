// The name in Fredoka, as it was until December 2026: bun earlier/names.ts draws ../../earlier/names.png
import * as fontkit from 'fontkit';

import { png, svg } from '../draw';
import { C, CREAM, drop, INK, line, paw, PAW } from '../marks';

const LIGHT = '#eebd80';
export type Style = {
  weight: number;
  gap: number;
  hop: number;
  lean: number;
  edge: number;
  deep: number;
  fill: string;
  toast: number;
  solid?: boolean;
};
export const STYLES: Style[] = [
  // Only cream, with a bit of depth
  { weight: 700, gap: 13, hop: 4, lean: 1.8, edge: 13, deep: 9, fill: CREAM, toast: 0 },
  // A little brown along the top only
  { weight: 700, gap: 13, hop: 4, lean: 1.8, edge: 13, deep: 9, fill: CREAM, toast: 13 },
  // Straight, slimmer, and wider apart
  { weight: 620, gap: 16, hop: 0, lean: 0, edge: 12, deep: 0, fill: CREAM, toast: 11 },
  // Flat and dark, without any line
  { weight: 650, gap: 3, hop: 0, lean: 0, edge: 0, deep: 0, fill: INK, toast: 0 },
];
const EM = 200;
let count = 0;

export function name(style: Style, fill = style.fill) {
  const font = (fontkit.openSync(new URL('../fredoka.woff2', import.meta.url).pathname) as fontkit.Font).getVariation({
    wght: style.weight,
  });
  const scale = EM / font.unitsPerEm;
  let x = 0;
  let [all, brown, dot] = ['', '', ''];
  [...'Pawfıre'].forEach((letter, i) => {
    const glyph = font.glyphForCodePoint(letter.codePointAt(0)!);
    const wide = glyph.advanceWidth * scale;
    const [hop, lean] = [i % 2 ? style.hop : -style.hop, i % 2 ? style.lean : -style.lean];
    const at = `translate(${x + wide / 2} ${hop}) rotate(${lean}) translate(${-wide / 2} 0)`;
    const d = glyph.path.scale(scale, -scale).toSVG();
    all += `<path transform="${at}" d="${d}"/>`;
    if (style.toast) {
      // Everything below its upper edge is cream again, holes and all, so that they stay clean
      const { minX, maxX, minY, maxY } = glyph.bbox;
      const [l, r, t, b] = [minX * scale, maxX * scale, -maxY * scale, -minY * scale];
      const id = `n${count++}`;
      const layer = (color: string, down: number) =>
        `<g fill="${color}"><path transform="translate(0 ${down})" d="${d}"/><rect x="${l - 9}" y="${t + 34}" width="${r - l + 18}" height="${b - t}"/></g>`;
      brown += `<g transform="${at}"><clipPath id="${id}"><path d="${d}"/></clipPath><g clip-path="url(#${id})"><rect x="${l - 9}" y="${t - 9}" width="${r - l + 18}" height="60" fill="${C.toast}"/>${layer(LIGHT, style.toast * 0.5)}${layer(CREAM, style.toast)}</g></g>`;
    }
    if (letter === 'ı')
      dot = style.edge
        ? drop(x + wide / 2 + 2, -140 + hop, 31, 3, style.edge)
        : `<path transform="translate(${x + wide / 2} -138) scale(20)" d="M.12-1.25C.16-.72.72-.4.72.28.72.74.4 1 0 1-.4 1-.72.74-.72.28-.72-.22-.12-.5.12-1.25Z" fill="${C.fire}"/>`;
    x += wide + style.gap;
  });
  const dark = style.edge
    ? `<g fill="${INK}" ${line(style.edge * 2)}>${all}${style.deep ? `<g transform="translate(0 ${style.deep})">${all}</g>` : ''}</g>`
    : '';
  return {
    inside: `${dark}<g fill="${fill}">${all}</g>${brown}${dot}`,
    left: -style.edge + 8,
    top: -190,
    width: x - style.gap + style.edge * 2 - 14,
    height: 190 + style.edge + style.deep + 6,
  };
}

const at = (x: number, y: number, s: number, inside: string) =>
  `<g transform="translate(${x} ${y}) scale(${s})">${inside}</g>`;
/** The paw with the name right of it, from 0,0: 210 high. */
export function logo(style: Style, { fill, lit }: { fill?: string; lit?: boolean } = {}) {
  const [n, s] = [name(style, fill), 0.47];
  const { edge, deep } = style;
  const wide = PAW.width * s + edge * 2;
  const left = edge - (PAW.x - PAW.width / 2) * s;
  const own = paw({ edge: edge / s, deep: deep / s, lit });
  return {
    inside: at(left, 110 - PAW.y * s, s, own) + at(wide + 16 - n.left, 184, 1, n.inside),
    width: wide + 16 + n.width,
    height: 218,
  };
}

if (import.meta.main) {
  const [W, H] = [2100, 330];
  const cells = STYLES.map((style, i) => {
    const grounds = ['#fbeedd', C.night, C.fire];
    return grounds
      .map((ground, k) => {
        const one = logo(style, { fill: i === 3 && k === 1 ? CREAM : undefined });
        const [x, y] = [k * 700, i * H];
        return (
          `<rect x="${x}" y="${y}" width="700" height="${H}" fill="${ground}"/>` +
          at(x + 40, y + 44, 460 / one.width, one.inside) +
          at(x + 40, y + 236, 150 / one.width, one.inside) +
          at(x + 240, y + 244, 90 / one.width, one.inside)
        );
      })
      .join('');
  });
  await Bun.write(
    new URL('../../earlier/names.png', import.meta.url).pathname,
    png(svg(W, H * STYLES.length, cells.join('')), 2100),
  );
}
