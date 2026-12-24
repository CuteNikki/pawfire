// Paws to pick a logo from: bun paws.ts draws ../paws.png and one SVG for each in ../paws/
import { png, svg } from '../draw';
import { C, CREAM, drop, face, INK, line, oval, shape } from '../marks';
import { letters, word } from './words';

const PAD =
  'M256 262C312 262 344 306 372 342 402 380 384 440 332 440 302 440 284 428 256 428 228 428 210 440 180 440 128 440 110 380 140 342 168 306 200 262 256 262Z';
const PAD_IN =
  'M256 298C288 298 310 326 330 352 350 380 338 404 314 404 292 404 280 394 256 394 232 394 220 404 198 404 174 404 162 380 182 352 202 326 224 298 256 298Z';
/** Where the toes are: x, y, how wide and high, and how much they lean. */
const TOES = [
  [110, 246, 45, 60, -24],
  [195, 152, 51, 69, -8],
  [317, 152, 51, 69, 8],
  [402, 246, 45, 60, 24],
] as const;
/** A fire with three tips around 0,0, 230 high. */
const FIRE =
  'M0 100C-60 100-92 62-92 16-92-20-70-42-64-78-42-64-30-46-26-28-20-62-8-92 4-132 32-96 46-60 40-22 52-32 60-46 64-64 86-34 94-10 94 18 94 64 60 100 0 100Z';
const HEART =
  'M0 92C-66 50-104 10-104-34-104-72-78-92-52-92-28-92-8-78 0-58 8-78 28-92 52-92 78-92 104-72 104-34 104 10 66 50 0 92Z';

const at = (x: number, y: number, s: number, inside: string, turn = 0) =>
  `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${s})">${inside}</g>`;
const toes = (fill: string, more = line(15), grow = 1) =>
  TOES.map(([x, y, w, h, turn]) =>
    oval(x, y, w * grow, h * grow, fill, `transform="rotate(${turn} ${x} ${y})" ${more}`),
  ).join('');
const beans = (fill: string) => toes(fill, '', 0.52);
/** A fire in three tones, the outermost with a line if it has a width. */
const fire = (x: number, y: number, s: number, [out, mid, core]: readonly string[], width = 0) =>
  at(x, y, s, shape(FIRE, out!, width ? line(width / s) : '')) +
  at(x, y + 26 * s, s * 0.7, shape(FIRE, mid!)) +
  (core ? at(x, y + 52 * s, s * 0.4, shape(FIRE, core)) : '');
const HOT = [C.fire, C.glow, C.light] as const;
const flameToes = () =>
  [
    [113, 262, 58, -24, 1],
    [399, 262, 58, 24, -1],
    [196, 158, 71, -8, 1],
    [316, 158, 71, 8, -1],
  ]
    .map(([x, y, s, turn, flip]) => drop(x!, y!, s!, turn!, 15, flip!))
    .join('');
const log = (turn: number) =>
  at(
    256,
    446,
    1,
    `<rect x="-150" y="-22" width="300" height="44" rx="22" fill="${C.wood}" ${line(14)}/>` +
      oval(-128, 0, 11, 13, '#e0b080') +
      oval(128, 0, 11, 13, '#e0b080'),
    turn,
  );

const PAWS: Record<string, () => string> = {
  'flame-toes': () => flameToes() + shape(PAD, C.fire, line(15)) + shape(PAD_IN, C.light),
  'fire-in-the-pad': () => toes(CREAM) + shape(PAD, CREAM, line(15)) + beans(C.fire) + fire(256, 360, 0.56, HOT),
  'paw-in-the-flame': () =>
    at(256, 284, 1.78, shape(FIRE, C.fire, line(8.5))) +
    at(256, 318, 1.38, shape(FIRE, C.glow)) +
    at(256, 344, 0.56, at(-256, -290, 1, toes(INK, '') + shape(PAD, INK))),
  campfire: () =>
    log(-14) +
    log(14) +
    [
      [120, 218, 46, -20, 1],
      [392, 218, 46, 20, -1],
      [200, 116, 54, -7, 1],
      [312, 116, 54, 7, -1],
    ]
      .map(([x, y, s, turn, flip]) => drop(x!, y!, s!, turn!, 14, flip!))
      .join('') +
    fire(256, 326, 1.02, HOT, 14),
  'little-face': () =>
    toes(C.fire) +
    toes(C.light, '', 0.5) +
    at(256, 352, 1.16, at(-256, -352, 1, shape(PAD, C.glow, line(13)))) +
    at(256, 366, 0.92, face(0, 0, 1)),
  'high-five': () => {
    const arm =
      'M150 446V300C104 288 92 226 122 194 134 128 196 104 226 128 250 92 314 94 334 130 372 116 414 160 404 212 426 262 402 296 362 304V446Q362 476 332 476H180Q150 476 150 446Z';
    return (
      shape(arm, CREAM) +
      shape(
        'M150 352 214 366 150 384ZM150 404 204 417 150 434ZM362 352 298 366 362 384ZM362 404 308 417 362 434Z',
        C.fire,
      ) +
      shape(arm, 'none', line(15)) +
      oval(168, 200, 24, 30, C.coral, 'transform="rotate(-22 168 200)"') +
      oval(256, 162, 26, 32, C.coral) +
      oval(346, 200, 24, 30, C.coral, 'transform="rotate(22 346 200)"') +
      at(256, 264, 0.62, at(-256, -350, 1, shape(PAD, C.coral)))
    );
  },
  toasted: () => {
    const toast = TOES.map(
      ([x, y, w, h, turn], i) =>
        `<clipPath id="toe${i}"><ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" transform="rotate(${turn} ${x} ${y})"/></clipPath><g clip-path="url(#toe${i})"><g transform="rotate(${turn} ${x} ${y})">${shape(`M${x - 70} ${y - 90}H${x + 70}V${y - 6}Q${x + 34} ${y + 22} ${x + 14} ${y - 4} ${x - 8} ${y - 24} ${x - 24} ${y + 4} ${x - 46} ${y + 22} ${x - 70} ${y - 8}Z`, C.toast)}</g></g>`,
    ).join('');
    return (
      toes(CREAM, '') +
      toast +
      toes('none') +
      shape(PAD, CREAM) +
      `<clipPath id="pad"><path d="${PAD}"/></clipPath><g clip-path="url(#pad)">${shape('M100 240H412V350C390 384 366 372 352 350 336 328 314 336 306 358 292 388 262 380 254 356 244 336 220 340 212 360 200 384 172 380 162 358 150 344 130 366 100 350Z', C.toast)}${shape('M100 240H412V300C340 290 300 310 256 300 200 290 160 312 100 300Z', C.char, 'opacity=".55"')}</g>` +
      shape(PAD, 'none', line(15))
    );
  },
  marshmallow: () =>
    at(
      300,
      230,
      1,
      `<path d="M0-60V250" ${line(34)}/><path d="M0-60V250" stroke="${C.wood}" stroke-width="12" stroke-linecap="round"/>` +
        `<clipPath id="mm"><rect x="-84" y="-190" width="168" height="170" rx="46"/></clipPath><rect x="-84" y="-190" width="168" height="170" rx="46" fill="${CREAM}"/><g clip-path="url(#mm)">${shape('M-90-200H90V-116C74-92 52-100 44-118 34-136 14-128 8-110-2-86-26-92-32-112-42-130-62-122-68-106-76-94-86-100-90-110Z', C.toast)}</g><rect x="-84" y="-190" width="168" height="170" rx="46" fill="none" ${line(15)}/>`,
      14,
    ) +
    at(
      262,
      356,
      1,
      shape(
        'M-190 128C-150 60-120 24-78 6-92-44-52-74-18-56 2-88 52-82 64-48 98-52 122-18 106 16 118 62 78 92 30 88-20 92-60 118-90 160Z',
        C.fire,
        line(15),
      ) + `<path d="M-14-52Q-22-26-10-4M60-44Q52-20 62 4" fill="none" ${line(12)}/>`,
    ),
  'night-window': () => {
    const all =
      TOES.map(
        ([x, y, w, h, turn]) =>
          `<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" transform="rotate(${turn} ${x} ${y})"/>`,
      ).join('') + `<path d="${PAD}"/>`;
    const star = (x: number, y: number, r: number) =>
      shape(
        `M${x} ${y - r}Q${x} ${y} ${x + r} ${y} ${x} ${y} ${x} ${y + r} ${x} ${y} ${x - r} ${y} ${x} ${y} ${x} ${y - r}Z`,
        C.light,
      );
    const pine = (x: number, y: number, s: number) =>
      at(x, y, s, shape('M0-100L34-44H18L50 6H26L62 60H-62L-26 6H-50L-18-44H-34Z', '#2f6b57'));
    return `<clipPath id="win">${all}</clipPath><g clip-path="url(#win)"><rect width="512" height="512" fill="${C.night}"/><circle cx="256" cy="390" r="196" fill="${C.dusk}"/><circle cx="256" cy="390" r="116" fill="${C.plum}"/>${star(186, 134, 20)}${star(212, 186, 10)}${star(108, 236, 14)}${star(400, 262, 12)}${shape('M352 146A34 34 0 1 1 312 108 28 28 0 0 0 352 146Z', C.light)}${pine(166, 384, 0.72)}${pine(346, 384, 0.72)}<path d="M80 420Q256 386 432 420V480H80Z" fill="#8a5644"/>${fire(256, 366, 0.46, HOT)}</g><g fill="none" ${line(16)}>${all}</g>`;
  },
  heart: () =>
    flameToes() +
    at(
      256,
      356,
      1.12,
      shape(HEART, C.ember, line(13)) +
        shape('M-52-66C-72-66-80-50-78-32', 'none', `stroke="${C.coral}" stroke-width="15" stroke-linecap="round"`),
    ),
  'on-fire': () =>
    at(256, 296, 2.02, shape(FIRE, C.fire, line(7.4))) +
    at(256, 330, 1.66, shape(FIRE, C.glow)) +
    at(
      256,
      344,
      0.7,
      at(-256, -290, 1, toes(CREAM, line(17)) + shape(PAD, CREAM, line(17)) + beans(C.coral) + shape(PAD_IN, C.coral)),
    ),
  simple: () =>
    `<circle cx="256" cy="256" r="236" fill="${C.ember}"/>` +
    at(256, 262, 0.8, at(-256, -278, 1, toes(CREAM, '') + at(256, 352, 1.02, shape(FIRE, CREAM)))),
};

// The sheet: each of them big, with the name, and as small as in a tab
const [COLUMNS, WIDE, HIGH] = [4, 500, 610];
const name = word('Pawfire', { fire: 4 });
const cells = Object.entries(PAWS).map(([, draw], i) => {
  const paw = draw();
  const small = (x: number, size: number) => at(x, 424 - size / 2, size / 512, paw);
  const logo =
    at(66, 492, 0.17, paw) +
    at(162, 500, 0.36, `<g transform="translate(${-name.left} ${-name.top})">${name.inside}</g>`);
  return at(
    (i % COLUMNS) * WIDE,
    Math.floor(i / COLUMNS) * HIGH,
    1,
    `<rect x="12" y="12" width="${WIDE - 24}" height="${HIGH - 24}" rx="36" fill="${CREAM}"/>` +
      at(110, 52, 320 / 512, paw) +
      small(196, 52) +
      small(268, 32) +
      small(320, 16) +
      logo +
      `<g fill="${INK}" transform="translate(40 74)">${letters(String(i + 1), 44)}</g>`,
  );
});
const size = [COLUMNS * WIDE, Math.ceil(cells.length / COLUMNS) * HIGH] as const;
const out = new URL('../../earlier/', import.meta.url).pathname;
await Bun.write(
  `${out}paws.png`,
  png(svg(...size, `<rect width="${size[0]}" height="${size[1]}" fill="#f3dcc4"/>${cells.join('')}`), size[0]),
);
await Promise.all(
  Object.entries(PAWS).map(([key, draw], i) =>
    Bun.write(`${out}paws/${String(i + 1).padStart(2, '0')}-${key}.svg`, svg(512, 512, draw())),
  ),
);
