// The name next to the paw or below it, in DynaPuff
import * as fontkit from 'fontkit';

import { C, CREAM, drop, INK, line, oval, paw, PAW } from './marks';

export const FONT = (fontkit.openSync(new URL('dynapuff.ttf', import.meta.url).pathname) as fontkit.Font).getVariation({
  wght: 700,
});
/** How high the P is, how much room is between letters, and how much more the flame needs next to the f. */
const [HIGH, GAP, ROOM] = [140, 10, 6];
/** The line around everything, and how much further it goes down. */
const [EDGE, DEEP] = [13, 8];
/** How far the tip of the flame is above the line that the letters stand on. */
const TIP = 192;

/** The letters, standing on 0 from 0 to the right, and where the flame goes. */
function letters() {
  // The i has no dot, that's the flame
  const { glyphs, positions } = FONT.layout('Pawfıre', { liga: false, dlig: false, clig: false });
  const scale = HIGH / glyphs[0]!.bbox.maxY;
  let x = 0;
  let paths = '';
  let flame = { x: 0, y: 0 };
  glyphs.forEach((glyph, i) => {
    const { minX, maxX, maxY } = glyph.bbox;
    if (i === 4) flame = { x: x + ((minX + maxX) / 2) * scale, y: -maxY * scale - 44 };
    paths += `<path transform="translate(${x} 0)" d="${glyph.path.scale(scale, -scale).toSVG()}"/>`;
    x += positions[i]!.xAdvance * scale + (i === 3 ? GAP + ROOM : GAP);
  });
  return { paths, flame, width: x - GAP };
}

interface Look {
  /** The paw glows like a fire. */
  lit?: boolean;
  /** The paw is above the name, for upright pictures. */
  stacked?: boolean;
  /** Without lines, for dark backgrounds. */
  plain?: boolean;
}
export function logo({ lit = false, stacked = false, plain = false }: Look = {}) {
  const { paths, flame, width } = letters();
  const [edge, deep] = plain ? [0, 0] : [EDGE, DEEP];
  const size = stacked ? 0.62 : 0.41;
  const wide = PAW.width * size;
  const at = stacked ? { x: width / 2, y: -315 } : { x: -wide / 2 - 34, y: -70 };
  // The larger the paw, the thinner its line: nothing may shine through between the toes
  const between = plain ? '' : oval(256, 240, 112, 46, INK);
  const mark = `<g transform="translate(${at.x - PAW.x * size} ${at.y - PAW.y * size}) scale(${size})">${between}${paw({ edge: edge / size, deep: deep / size, lit })}</g>`;
  const fire = drop(flame.x, flame.y, 29, 3, 0);
  const behind = drop(flame.x, flame.y, 29, 3, edge * 2).replace(new RegExp(`${C.fire}|${C.light}`, 'g'), INK);
  // Everything's line is there twice, the second time further down
  const dark = plain
    ? ''
    : `<g fill="${INK}" ${line(edge * 2)}>${paths}<g transform="translate(0 ${deep})">${paths}</g></g>${behind}<g transform="translate(0 ${deep})">${behind}</g>`;
  const left = stacked ? 0 : at.x - wide / 2;
  const top = stacked ? at.y - (PAW.height / 2) * size : -TIP;
  return {
    inside: `<g transform="translate(${edge - left} ${edge - top})">${mark}${dark}<g fill="${CREAM}">${paths}</g>${fire}</g>`,
    width: width - left + edge * 2,
    // The flame sticks out at the top. As much room below has the letters in the middle wherever the logo is centered.
    height: stacked ? -top + edge * 2 + deep : 2 * (TIP + edge) - HIGH + deep,
  };
}
