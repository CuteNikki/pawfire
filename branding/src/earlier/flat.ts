// The simple ones, with the paw as part of the name: bun flat.ts draws ../flat.png
import * as fontkit from 'fontkit';

import { png, svg } from '../draw';
import { C, CREAM, INK, oval, shape } from '../marks';
import { letters } from './words';

const font = (fontkit.openSync(new URL('../fredoka.woff2', import.meta.url).pathname) as fontkit.Font).getVariation({
  wght: 650,
});
const EM = 200;
const S = EM / font.unitsPerEm;
const at = (x: number, y: number, s: number, inside: string, turn = 0) =>
  `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${s})">${inside}</g>`;

const FIRE =
  'M0 100C-60 100-92 62-92 16-92-20-70-42-64-78-42-64-30-46-26-28-20-62-8-92 4-132 32-96 46-60 40-22 52-32 60-46 64-64 86-34 94-10 94 18 94 64 60 100 0 100Z';
const DROP = 'M.12-1.25C.16-.72.72-.4.72.28.72.74.4 1 0 1-.4 1-.72.74-.72.28-.72-.22-.12-.5.12-1.25Z';
const TOES = [
  [-146, -32, 45, 60, -24],
  [-61, -126, 51, 69, -8],
  [61, -126, 51, 69, 8],
  [146, -32, 45, 60, 24],
] as const;
const toes = (fill: string) =>
  TOES.map(([x, y, w, h, turn]) => oval(x, y, w, h, fill, `transform="rotate(${turn} ${x} ${y})"`)).join('');
/** The paw of number 12, its middle at 0,0 and about 380 wide and high. */
const paw = (fill: string) => at(0, 20, 1, toes(fill) + at(0, 74, 1.02, shape(FIRE, fill)));
const flame = (x: number, y: number, size: number, fill: string) => at(x, y, size, shape(DROP, fill));

/** The outlines of a letter that go around the same way as its biggest one: holes go the other way. */
function withoutHoles(d: string) {
  const parts = d.split(/(?=M)/).map((part) => {
    const n = [...part.matchAll(/-?[\d.]+/g)].map(Number);
    let area = 0;
    for (let k = 0; k + 3 < n.length; k += 2) area += n[k]! * n[k + 3]! - n[k + 2]! * n[k + 1]!;
    return { part, area };
  });
  const biggest = parts.reduce((a, b) => (Math.abs(b.area) > Math.abs(a.area) ? b : a));
  return parts
    .filter(({ area }) => area * biggest.area > 0)
    .map(({ part }) => part)
    .join('');
}

type Spot = { x: number; wide: number; left: number; right: number; top: number; bottom: number };
/** The letters in a row, each in its color. `solid` ones have no hole, and a dotless i leaves its dot to others. */
function row(
  text: string,
  color: (i: number) => string,
  { solid = [] as number[], wider = {} as Record<number, number>, gap = 2 } = {},
) {
  let x = 0;
  const spots: Spot[] = [];
  const inside = [...text].map((letter, i) => {
    const glyph = font.glyphForCodePoint((letter === 'i' ? 'ı' : letter).codePointAt(0)!);
    x += wider[i] ?? 0;
    const { minX, maxX, minY, maxY } = glyph.bbox;
    spots.push({
      x,
      wide: glyph.advanceWidth * S,
      left: x + minX * S,
      right: x + maxX * S,
      top: -maxY * S,
      bottom: -minY * S,
    });
    let d = glyph.path.scale(S, -S).toSVG();
    if (solid.includes(i)) d = withoutHoles(d);
    const path = `<path transform="translate(${x} 0)" d="${d}" fill="${color(i)}"/>`;
    x += glyph.advanceWidth * S + gap;
    return path;
  });
  return { inside: inside.join(''), spots, right: spots.at(-1)!.right, left: spots[0]!.left };
}
const middle = ({ left, right }: Spot) => (left + right) / 2;

/** What each is drawn in: the name, the fire, and what's behind them. */
type Inks = { ink: string; hot: string; paper: string };
type Logo = {
  inside: string;
  box: [left: number, top: number, right: number, bottom: number];
  icon: (inks: Inks) => string;
};
const round =
  (inside: string) =>
  ({ hot, paper }: Inks) =>
    `<circle r="256" fill="${hot}"/>` + inside.replaceAll('PAPER', paper);
const pawIcon = round(at(0, 0, 0.86, paw('PAPER')));

const LOGOS: ((inks: Inks) => Logo)[] = [
  // Number 12 as it was, with a name as plain as it is
  ({ ink, hot, paper }) => {
    const r = row('Pawfire', () => ink);
    return {
      inside:
        r.inside +
        flame(middle(r.spots[4]!), -138, 19, hot) +
        at(-118, -68, 0.36, round(at(0, 0, 0.86, paw('PAPER')))({ ink, hot, paper })),
      box: [-212, -165, r.right, 26],
      icon: pawIcon,
    };
  },
  // All in one color, without the circle
  ({ hot }) => {
    const r = row('Pawfire', () => hot);
    return {
      inside: r.inside + flame(middle(r.spots[4]!), -138, 19, hot) + at(-96, -72, 0.44, paw(hot)),
      box: [-182, -165, r.right, 14],
      icon: pawIcon,
    };
  },
  // The paw is the dot of the i
  ({ ink, hot }) => {
    const r = row('Pawfire', () => ink, { wider: { 4: 8, 5: 8 } });
    return {
      inside: r.inside + at(middle(r.spots[4]!) + 6, -162, 0.2, paw(hot)),
      box: [0, -205, r.right, 4],
      icon: pawIcon,
    };
  },
  // The a is the paw: toes above it, and a fire inside
  ({ ink, hot, paper }) => {
    const r = row('Pawfire', (i) => (i === 1 ? hot : ink), { solid: [1], wider: { 1: 10, 2: 8 } });
    const a = r.spots[1]!;
    const top = at(middle(a), -96, 0.345, toes(hot));
    const icon = ({ hot, paper }: Inks) => {
      const one = row('a', () => paper, { solid: [0] });
      const s = one.spots[0]!;
      return (
        `<circle r="256" fill="${hot}"/>` +
        at(
          -middle(s) * 2.1,
          158,
          2.1,
          one.inside + at(middle(s), -96, 0.345, toes(paper)) + at(middle(s) - 6, -50, 0.31, shape(FIRE, hot)),
        )
      );
    };
    return {
      inside:
        r.inside + top + at(middle(a) - 6, -50, 0.31, shape(FIRE, paper)) + flame(middle(r.spots[4]!), -138, 19, ink),
      box: [0, -168, r.right, 4],
      icon,
    };
  },
  // A paw print in the P
  ({ ink, hot, paper }) => {
    const r = row('Pawfire', (i) => (i > 2 ? hot : ink), { solid: [0] });
    const p = r.spots[0]!;
    const icon = ({ hot, paper }: Inks) => {
      const one = row('P', () => paper, { solid: [0] });
      const s = one.spots[0]!;
      return (
        `<circle r="256" fill="${hot}"/>` +
        at(-middle(s) * 2.3, 168, 2.3, one.inside + at(middle(s) + 3, -92, 0.185, paw(hot)))
      );
    };
    return {
      inside: r.inside + at(middle(p) + 3, -92, 0.185, paw(paper)) + flame(middle(r.spots[4]!), -138, 19, hot),
      box: [0, -165, r.right, 4],
      icon,
    };
  },
  // One badge around both
  ({ hot, paper }) => {
    const r = row('Pawfire', () => paper);
    return {
      inside:
        `<rect x="-206" y="-190" width="${r.right + 206 + 52}" height="232" rx="116" fill="${hot}"/>` +
        r.inside +
        flame(middle(r.spots[4]!), -138, 19, paper) +
        at(-96, -74, 0.4, paw(paper)),
      box: [-206, -190, r.right + 52, 42],
      icon: pawIcon,
    };
  },
  // The name is the pad, with the toes above it
  ({ hot, paper }) => {
    const r = row('Pawfire', () => paper);
    const c = (r.left + r.right) / 2;
    const w = r.right - r.left;
    const pad = `M${c} -214C${c + w * 0.36} -214 ${c + w * 0.66} -120 ${c + w * 0.66} -30 ${c + w * 0.66} 66 ${c + w * 0.4} 70 ${c} 48 ${c - w * 0.4} 70 ${c - w * 0.66} 66 ${c - w * 0.66} -30 ${c - w * 0.66} -120 ${c - w * 0.36} -214 ${c} -214Z`;
    const drops = [
      [-0.56, -238, 62, -28],
      [-0.2, -318, 74, -8],
      [0.2, -318, 74, 8],
      [0.56, -238, 62, 28],
    ]
      .map(([x, y, s, turn]) =>
        at(c + w * x!, y!, 1, `<g transform="scale(${s! * (x! > 0 ? -1 : 1)} ${s})">${shape(DROP, hot)}</g>`, turn),
      )
      .join('');
    return {
      inside: shape(pad, hot) + drops + r.inside + flame(middle(r.spots[4]!), -138, 19, paper),
      box: [c - w * 0.7, -412, c + w * 0.7, 66],
      icon: pawIcon,
    };
  },
  // Small letters, the p's and a's holes and the i's dot are flames
  ({ ink, hot }) => {
    const r = row('pawfire', (i) => (i > 2 ? hot : ink), { solid: [0, 1] });
    const [p, a, , , i] = r.spots;
    const holes = [middle(p!) + 5, middle(a!) - 5].map((x) => at(x, -50, 0.27, shape(FIRE, hot))).join('');
    const icon = ({ hot, paper }: Inks) => {
      const one = row('p', () => paper, { solid: [0] });
      const s = one.spots[0]!;
      return (
        `<circle r="256" fill="${hot}"/>` +
        at(-middle(s) * 2.3, 74, 2.3, one.inside + at(middle(s) + 5, -50, 0.27, shape(FIRE, hot)))
      );
    };
    return { inside: r.inside + holes + flame(middle(i!), -138, 19, hot), box: [0, -165, r.right, 45], icon };
  },
];

const DAY: Inks = { ink: INK, hot: C.ember, paper: CREAM };
const DARK: Inks = { ink: CREAM, hot: C.fire, paper: C.night };
const [WIDE, HIGH] = [1200, 460];
const fit = ({ inside, box: [l, t, r, b] }: Logo, x: number, y: number, w: number, h: number) => {
  const s = Math.min(w / (r - l), h / (b - t));
  return at(x - ((l + r) / 2) * s, y - ((t + b) / 2) * s, s, inside);
};
const cells = LOGOS.map((make, i) => {
  const day = make(DAY);
  return at(
    (i % 2) * WIDE,
    Math.floor(i / 2) * HIGH,
    1,
    `<rect x="12" y="12" width="${WIDE - 24}" height="${HIGH - 24}" rx="36" fill="${CREAM}"/><path d="M810 12H1152a36 36 0 0 1 36 36V${HIGH - 48}a36 36 0 0 1-36 36H810Z" fill="${C.night}"/>` +
      fit(day, 420, 236, 620, 270) +
      fit(make(DARK), 999, 130, 290, 120) +
      at(920, 316, 0.23, day.icon(DAY)) +
      at(1030, 316, 0.1, day.icon(DAY)) +
      at(1096, 316, 0.05, day.icon(DAY)) +
      `<g fill="${INK}" transform="translate(40 76)">${letters('ABCDEFGH'[i]!, 44)}</g>`,
  );
});
const size = [WIDE * 2, Math.ceil(LOGOS.length / 2) * HIGH] as const;
await Bun.write(
  new URL('../../earlier/flat.png', import.meta.url).pathname,
  png(svg(...size, `<rect width="${size[0]}" height="${size[1]}" fill="#f3dcc4"/>${cells.join('')}`), size[0]),
);
