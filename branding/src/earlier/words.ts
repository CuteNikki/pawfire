// The names in Fredoka, the game's own font, as shapes: a logo can't depend on a font being there.
import * as fontkit from 'fontkit';

import { C, CREAM, drop, INK, toasted } from '../marks';

const font = (fontkit.openSync(new URL('../fredoka.woff2', import.meta.url).pathname) as fontkit.Font).getVariation({
  wght: 700,
});
const EM = 200;
const SCALE = EM / font.unitsPerEm;
/** How far the letters go up and down in turns, and how much they lean, for them to dance a little. */
const HOP = 5;
const LEAN = 2.2;
/** The line around the letters, and how deep they are. */
const LINE = 26;
const DEEP = 13;
const GAP = 9;

export type Word = { inside: string; left: number; top: number; width: number; height: number };

/** `fire` is which i gets a flame for a dot. */
export function word(text: string, { fire = -1, em = 1, toast = false } = {}): Word {
  let x = 0;
  const letters: string[] = [];
  const browned: string[] = [];
  const extras: string[] = [];
  const box = { left: 1e9, top: 1e9, right: -1e9, bottom: -1e9 };
  [...text].forEach((letter, i) => {
    const glyph = font.glyphForCodePoint((i === fire ? 'ı' : letter).codePointAt(0)!);
    const wide = glyph.advanceWidth * SCALE;
    if (letter !== ' ') {
      const [hop, lean] = [i % 2 ? HOP : -HOP, i % 2 ? LEAN : -LEAN];
      const middle = x + wide / 2;
      const at = `translate(${middle.toFixed(1)} ${hop}) rotate(${lean})`;
      letters.push(
        `<path transform="${at} translate(${(-wide / 2).toFixed(1)} 0)" d="${glyph.path.scale(SCALE, -SCALE).toSVG()}"/>`,
      );
      if (toast) browned.push(toasted(letters.at(-1)!, `letter${i}`, 9, 20));
      const { minX, maxX, minY, maxY } = glyph.bbox;
      box.left = Math.min(box.left, x + minX * SCALE);
      box.right = Math.max(box.right, x + maxX * SCALE);
      box.top = Math.min(box.top, -maxY * SCALE);
      box.bottom = Math.max(box.bottom, -minY * SCALE);
      if (i === fire) {
        extras.push(drop(middle + 3, -137 + hop, 29, 4, LINE / 2));
        box.top = Math.min(box.top, -178);
      }
    }
    x += wide + GAP;
  });
  const all = letters.join('');
  const wrap = (inside: string) => `<g transform="scale(${em})">${inside}</g>`;
  const round = 'stroke-linejoin="round" stroke-linecap="round"';
  const edge = LINE / 2;
  return {
    inside: wrap(
      `<g fill="${INK}" stroke="${INK}" stroke-width="${LINE}" ${round}>${all}<g transform="translate(0 ${DEEP})">${all}</g></g>` +
        `<g fill="${C.glow}" transform="translate(0 ${DEEP * 0.55})">${all}</g><g fill="${CREAM}">${all}</g>${browned.join('')}${extras.join('')}`,
    ),
    left: (box.left - edge) * em,
    top: (box.top - edge - HOP) * em,
    width: (box.right - box.left + edge * 2) * em,
    height: (box.bottom - box.top + edge * 2 + DEEP + HOP * 2) * em,
  };
}

/** Plain letters, for numbers on a sheet. */
export function letters(text: string, size: number) {
  let x = 0;
  return [...text]
    .map((letter) => {
      const glyph = font.glyphForCodePoint(letter.codePointAt(0)!);
      const path = `<path transform="translate(${x} 0)" d="${glyph.path.scale(size / font.unitsPerEm, -size / font.unitsPerEm).toSVG()}"/>`;
      x += (glyph.advanceWidth * size) / font.unitsPerEm;
      return path;
    })
    .join('');
}
