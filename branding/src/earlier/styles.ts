// What the paw could be filled with, in the logo: bun earlier/styles.ts draws ../../earlier/paw-styles.png
import { png, svg } from '../draw';
import { C, CREAM, INK, line, oval, PAD, PAW, shape, TOES } from '../marks';
import { name, STYLES } from './names';

const DROP = 'M.12-1.25C.16-.72.72-.4.72.28.72.74.4 1 0 1-.4 1-.72.74-.72.28-.72-.22-.12-.5.12-1.25Z';
const FIRE =
  'M0 100C-60 100-92 62-92 16-92-20-70-42-64-78-42-64-30-46-26-28-20-62-8-92 4-132 32-96 46-60 40-22 52-32 60-46 64-64 86-34 94-10 94 18 94 64 60 100 0 100Z';
const HEART =
  'M0 92C-66 50-104 10-104-34-104-72-78-92-52-92-28-92-8-78 0-58 8-78 28-92 52-92 78-92 104-72 104-34 104 10 66 50 0 92Z';
const PINK = '#f49a94';
const at = (x: number, y: number, s: number | string, inside: string, turn = 0) =>
  `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${s})">${inside}</g>`;
const toe = ([x, y, w, h, turn]: (typeof TOES)[number]) =>
  `<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" transform="rotate(${turn} ${x} ${y})"/>`;
const ROUND = [...TOES.map(toe), `<path d="${PAD}"/>`];
/** Drops in place of toes. */
const FLAMES = [
  [112, 256, 56, -24, 1],
  [400, 256, 56, 24, -1],
  [194, 156, 70, -8, 1],
  [318, 156, 70, 8, -1],
] as const;
/** A path moved, turned and sized itself, so that lines around it keep their width. It may only have M, C and Z. */
const moved = (d: string, x: number, y: number, wide: number, high = wide, turn = 0) => {
  const [sin, cos] = [Math.sin((turn / 180) * Math.PI), Math.cos((turn / 180) * Math.PI)];
  const spots = d.replace(/-?\d*\.?\d+[ ,]?-?\d*\.?\d+/g, (pair) => {
    const [a = 0, b = 0] = (pair.match(/-?\d*\.?\d+/g) ?? []).map(Number);
    return ` ${(x + a * wide * cos - b * high * sin).toFixed(2)} ${(y + a * wide * sin + b * high * cos).toFixed(2)}`;
  });
  return `<path d="${spots}"/>`;
};
const flames = (inner: number, down: number) =>
  FLAMES.map(([x, y, s, turn, flip]) => {
    const lean = (turn / 180) * Math.PI;
    return moved(DROP, x - Math.sin(lean) * down * s, y + Math.cos(lean) * down * s, s * inner * flip, s * inner, turn);
  });

let count = 0;
type Mark = { parts: string[]; inside: string };
const clipped = (one: string, inside: string) =>
  `<clipPath id="s${++count}">${one}</clipPath><g clip-path="url(#s${count})">${inside}</g>`;
const fill = (color: string, one: string) => `<g fill="${color}">${one}</g>`;
/** Every part in one color, with the same part in others shifted up or down on top. */
const layered = (
  parts: string[],
  base: string | ((i: number) => string),
  layers: [string | ((i: number) => string), number][],
) =>
  parts
    .map((one, i) => {
      const pick = (color: string | ((i: number) => string)) => (typeof color === 'string' ? color : color(i));
      return clipped(
        one,
        fill(pick(base), one) +
          layers
            .map(([color, down]) =>
              fill(pick(color), `<g transform="translate(0 ${down * (i < 4 ? 0.72 : 1)})">${one}</g>`),
            )
            .join(''),
      );
    })
    .join('');
const fire = (x: number, y: number, s: number) =>
  at(x, y, s, shape(FIRE, C.fire)) +
  at(x, y + 27 * s, s * 0.68, shape(FIRE, C.glow)) +
  at(x, y + 54 * s, s * 0.36, shape(FIRE, C.light));

const night = () => {
  const star = (x: number, y: number, r: number) =>
    shape(
      `M${x} ${y - r}Q${x} ${y} ${x + r} ${y} ${x} ${y} ${x} ${y + r} ${x} ${y} ${x - r} ${y} ${x} ${y} ${x} ${y - r}Z`,
      C.light,
    );
  const pine = (x: number) =>
    at(x, 384, 0.72, shape('M0-100L34-44H18L50 6H26L62 60H-62L-26 6H-50L-18-44H-34Z', '#3f7d63'));
  return (
    `<rect width="512" height="512" fill="#4a4fa0"/><circle cx="256" cy="390" r="190" fill="#7a5bb0"/><circle cx="256" cy="390" r="120" fill="#a877b8"/>` +
    star(184, 134, 22) +
    star(212, 182, 11) +
    star(108, 238, 17) +
    star(402, 250, 17) +
    shape('M352 150A36 36 0 1 1 310 110 30 30 0 0 0 352 150Z', C.light) +
    pine(166) +
    pine(346) +
    `<path d="M80 416Q256 384 432 416V480H80Z" fill="#a8694a"/>` +
    fire(256, 366, 0.46)
  );
};
const FRIENDS = ['#f0883c', '#9aa0ad', '#f3a3a8', '#a4623c', CREAM];
const FRIENDS_DARK = ['#d96a28', '#7d8392', '#e07f88', '#854a2b', '#f0d9c2'];

const MARKS: (() => Mark)[] = [
  // Just like the letters
  () => ({ parts: ROUND, inside: fill(CREAM, ROUND.join('')) }),
  // Pink beans
  () => ({
    parts: ROUND,
    inside:
      layered(ROUND, '#e97f7c', [[PINK, -13]]) +
      fill(
        '#fbc3bd',
        oval(182, 128, 12, 17, 'inherit', 'transform="rotate(20 182 128)"').replace('fill="inherit"', '') +
          oval(304, 128, 12, 17, 'inherit', 'transform="rotate(20 304 128)"').replace('fill="inherit"', '') +
          '<ellipse cx="206" cy="312" rx="13" ry="25" transform="rotate(48 206 312)"/>',
      ),
  }),
  // Fire: brightest at the bottom
  () => ({
    parts: ROUND,
    inside: layered(ROUND, C.fire, [
      [C.glow, 34],
      [C.light, 74],
    ]),
  }),
  // The i's flame as toes, over a cream pad
  () => {
    const parts = [...flames(1, 0), ROUND[4]!];
    return {
      parts,
      inside:
        fill(C.fire, parts.slice(0, 4).join('')) + fill(C.light, flames(0.55, 0.36).join('')) + fill(CREAM, ROUND[4]!),
    };
  },
  // Flame toes, and a pad that glows
  () => {
    const parts = [...flames(1, 0), ROUND[4]!];
    return {
      parts,
      inside:
        fill(C.fire, parts.slice(0, 4).join('')) +
        fill(C.light, flames(0.55, 0.36).join('')) +
        clipped(
          ROUND[4]!,
          fill(C.fire, ROUND[4]!) +
            fill(C.glow, `<g transform="translate(0 30)">${ROUND[4]}</g>`) +
            fill(C.light, `<g transform="translate(0 66)">${ROUND[4]}</g>`),
        ),
    };
  },
  // A fire in the pad
  () => ({ parts: ROUND, inside: fill(CREAM, ROUND.join('')) + fire(256, 364, 0.62) }),
  // Lit by a fire below
  () => ({
    parts: ROUND,
    inside: layered(ROUND, '#ffc27a', [
      ['#ffe3b8', -14],
      [CREAM, -30],
    ]),
  }),
  // The camp at night
  () => ({ parts: ROUND, inside: clipped(ROUND.join(''), night()) }),
  // Each toe another friend's fur
  () => ({ parts: ROUND, inside: layered(ROUND, (i) => FRIENDS_DARK[i]!, [[(i) => FRIENDS[i]!, -13]]) }),
  // A heart for a pad
  () => {
    const heart = moved(HEART, 256, 352, 1.16);
    const parts = [...ROUND.slice(0, 4), heart];
    return {
      parts,
      inside:
        layered(parts.slice(0, 4), CREAM, []) +
        clipped(heart, fill('#d9483f', heart) + fill('#ee6a5c', `<g transform="translate(0 -16)">${heart}</g>`)),
    };
  },
  // Ginger with stripes
  () => ({
    parts: ROUND,
    inside:
      layered(ROUND, '#e0702c', [['#f5953f', -13]]) +
      clipped(
        ROUND.join(''),
        fill(
          '#c9561f',
          `<path d="M240 250H272L262 318Q256 328 250 318ZM186 274 214 262 220 316Q216 326 208 318ZM326 274 298 262 292 316Q296 326 304 318ZM184 76H206L200 124Q195 132 190 124ZM306 76H328L322 124Q317 132 312 124ZM82 186 104 178 112 222Q109 230 102 225ZM430 186 408 178 400 222Q403 230 410 225Z"/>`,
        ),
      ),
  }),
  // One plain orange, as the dot on the i
  () => ({ parts: ROUND, inside: fill(C.fire, ROUND.join('')) }),
];

const style = STYLES[0]!;
const draw = ({ parts, inside }: Mark, edge: number, deep: number) => {
  const all = parts.join('');
  return `<g fill="${INK}" ${line(edge * 2)}>${all}<g transform="translate(0 ${deep})">${all}</g></g>${inside}`;
};
const [COLUMNS, WIDE, HIGH] = [3, 700, 400];
const letters = name(style);
const cells = MARKS.map((make, i) => {
  const s = 0.47;
  const mark = draw(make(), style.edge / s, style.deep / s);
  const wide = PAW.width * s + style.edge * 2;
  const logo =
    at(style.edge - (PAW.x - PAW.width / 2) * s, 110 - PAW.y * s, s, mark) +
    at(wide + 16 - letters.left, 184, 1, letters.inside);
  const [x, y] = [(i % COLUMNS) * WIDE, Math.floor(i / COLUMNS) * HIGH];
  const icon = (cx: number, r: number) =>
    `<circle cx="${cx}" cy="306" r="${r}" fill="${C.dusk}"/>` +
    at(cx - PAW.x * (r / 330), 306 - 268 * (r / 330), r / 330, mark);
  return at(
    x,
    y,
    1,
    `<rect x="10" y="10" width="${WIDE - 20}" height="${HIGH - 20}" rx="32" fill="#fbeedd"/>` +
      at(76, 44, 590 / (wide + 16 + letters.width), logo) +
      icon(150, 60) +
      icon(260, 34) +
      icon(328, 18) +
      at(450, 262, 190 / (wide + 16 + letters.width), logo) +
      `<text x="30" y="58" font-family="Noto Sans" font-weight="bold" font-size="32" fill="${INK}">${i + 1}</text>`,
  );
});
const size = [COLUMNS * WIDE, Math.ceil(MARKS.length / COLUMNS) * HIGH] as const;
await Bun.write(
  new URL('../../earlier/paw-styles.png', import.meta.url).pathname,
  png(svg(...size, `<rect width="${size[0]}" height="${size[1]}" fill="#ecd3b8"/>${cells.join('')}`), size[0]),
);
