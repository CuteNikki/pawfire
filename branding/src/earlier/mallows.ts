// Number 7 again, as a marshmallow one recognizes: bun mallows.ts draws ../marshmallow-paws.png
import { png, svg } from '../draw';
import { C, CREAM, INK, line, oval, shape, toasted } from '../marks';
import { letters, word } from './words';

const PAD =
  'M256 262C312 262 344 306 372 342 402 380 384 440 332 440 302 440 284 428 256 428 228 428 210 440 180 440 128 440 110 380 140 342 168 306 200 262 256 262Z';
const TOES = [
  [110, 246, 45, 60, -24],
  [195, 152, 51, 69, -8],
  [317, 152, 51, 69, 8],
  [402, 246, 45, 60, 24],
] as const;
const FIRE =
  'M0 100C-60 100-92 62-92 16-92-20-70-42-64-78-42-64-30-46-26-28-20-62-8-92 4-132 32-96 46-60 40-22 52-32 60-46 64-64 86-34 94-10 94 18 94 64 60 100 0 100Z';
const SHADE = '#f3dcc4';
const at = (x: number, y: number, s: number, inside: string, turn = 0) =>
  `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${s})">${inside}</g>`;
const toe = ([x, y, w, h, turn]: (typeof TOES)[number]) =>
  `<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" transform="rotate(${turn} ${x} ${y})"/>`;
const around = (one: string, width = 15) => `<g fill="none" ${line(width)}>${one}</g>`;
const print = (fill: string) => `<g fill="${fill}">${TOES.map(toe).join('')}<path d="${PAD}"/></g>`;
const fire = (x: number, y: number, s: number, width = 14) =>
  at(x, y, s, shape(FIRE, C.fire, line(width / s))) +
  at(x, y + 26 * s, s * 0.7, shape(FIRE, C.glow)) +
  at(x, y + 52 * s, s * 0.4, shape(FIRE, C.light));
const stick = (from: [number, number], to: [number, number]) => {
  const d = `M${from.join(' ')}L${to.join(' ')}`;
  return `<path d="${d}" ${line(40)}/><path d="${d}" stroke="${C.wood}" stroke-width="13" stroke-linecap="round"/>`;
};

let count = 0;
/** One toasted piece with its line. */
const piece = (one: string, brown: number, light: number, more = '') =>
  toasted(one, `piece${count++}`, brown, light, more) + around(one);
const PAD_SHAPE = `<path d="${PAD}"/>`;
const puffy = () =>
  TOES.map((one) => piece(toe(one), 15, 32)).join('') +
  piece(
    PAD_SHAPE,
    18,
    42,
    oval(196, 372, 9, 6, '#eebd80') + oval(330, 384, 7, 5, '#eebd80') + oval(312, 366, 5, 4, '#eebd80'),
  );

/** A marshmallow seen a little from above, around 0,0: 2w wide. */
const can = (w: number, h: number, lid: number, round = 0.5) => {
  const body = `M${-w} ${-h}C${-w * 1.08} ${-h * 0.3} ${-w * 1.08} ${h * 0.3} ${-w} ${h - lid * round}C${-w * 0.9} ${h + lid} ${w * 0.9} ${h + lid} ${w} ${h - lid * round}C${w * 1.08} ${h * 0.3} ${w * 1.08} ${-h * 0.3} ${w} ${-h}C${w * 0.9} ${-h - lid * 1.35} ${-w * 0.9} ${-h - lid * 1.35} ${-w} ${-h}Z`;
  const id = `can${count++}`;
  const rim = `M${-w * 1.2} ${-h - lid * 2}H${w * 1.2}V${-h + lid * 0.2}`;
  return (
    `<clipPath id="${id}"><path d="${body}"/></clipPath><g clip-path="url(#${id})">` +
    shape(body, CREAM) +
    shape(`M${w * 0.62} ${-h}C${w * 0.8} 0 ${w * 0.78} ${h * 0.7} ${w * 0.3} ${h * 1.5}H${w * 1.3}V${-h}Z`, SHADE) +
    shape(
      `${rim}C${w * 0.8} ${-h + lid * 2.5} ${w * 0.5} ${-h + lid * 1.6} ${w * 0.1} ${-h + lid * 2.3} ${-w * 0.4} ${-h + lid * 2.8} ${-w * 0.7} ${-h + lid * 1.7} ${-w * 1.2} ${-h + lid * 1.9}Z`,
      '#eebd80',
    ) +
    shape(
      `${rim}C${w * 0.8} ${-h + lid * 1.5} ${w * 0.3} ${-h + lid * 1.1} ${-w * 0.1} ${-h + lid * 1.6} ${-w * 0.6} ${-h + lid * 1.7} ${-w * 0.8} ${-h + lid * 0.8} ${-w * 1.2} ${-h + lid * 0.9}Z`,
      C.toast,
    ) +
    `<ellipse cy="${-h}" rx="${w * 0.98}" ry="${lid}" fill="#eebd80"/><ellipse cy="${-h + lid * 0.08}" rx="${w * 0.72}" ry="${lid * 0.66}" fill="${CREAM}"/></g>` +
    shape(body, 'none', line(15))
  );
};
const five = () =>
  (
    [
      [104, 246, -22],
      [196, 142, -7],
      [316, 142, 7],
      [408, 246, 22],
    ] as const
  )
    .map(([x, y, turn]) => at(x, y, 1, can(40, 42, 13), turn))
    .join('') + at(256, 366, 1, can(112, 74, 30));
/** A marshmallow with a paw print toasted into its side. */
const printed = () => can(150, 136, 36) + at(-256 * 0.46, 66 - 320 * 0.46, 0.46, print(C.char));

const PICKS: Record<string, () => string> = {
  // Same paw, brown along its edges, and on a stick
  'on-a-stick': () => at(24, -18, 0.92, stick([256, 420], [256, 548]) + puffy()),
  // Each part of it is a marshmallow
  'five-marshmallows': () => at(0, -10, 1, five()),
  // The same over the fire
  'five-over-the-fire': () => fire(256, 414, 0.8) + at(71, -34, 0.72, five()),
  // One marshmallow with a paw print, on a stick
  'print-on-a-stick': () => at(256, 214, 1, stick([0, 150], [0, 274]) + printed(), 8),
  // A s'more with the paw on top
  smore: () =>
    `<rect x="56" y="404" width="400" height="66" rx="26" fill="#e0a566" ${line(15)}/>` +
    [130, 214, 298, 382].map((x) => oval(x, 438, 7, 7, C.char)).join('') +
    shape('M84 404Q84 358 124 358H388Q428 358 428 404Z', '#6b3f2c', line(15)) +
    at(41, -6, 0.84, puffy()),
};

const [COLUMNS, WIDE, HIGH] = [3, 700, 640];
const name = word('Pawfire', { fire: 4, toast: true });
const cells = Object.values(PICKS).map((draw, i) => {
  const mark = draw();
  return at(
    (i % COLUMNS) * WIDE,
    Math.floor(i / COLUMNS) * HIGH,
    1,
    `<rect x="12" y="12" width="${WIDE - 24}" height="${HIGH - 24}" rx="36" fill="${i % 2 ? C.dusk : '#f7d3b2'}"/>` +
      at(190, 40, 320 / 512, mark) +
      at(560, 130, 80 / 512, mark) +
      at(576, 240, 48 / 512, mark) +
      at(584, 316, 32 / 512, mark) +
      at(60, 440, 150 / 512, mark) +
      at(210, 452, 0.56, `<g transform="translate(${-name.left} ${-name.top})">${name.inside}</g>`) +
      `<g fill="${i % 2 ? CREAM : INK}" transform="translate(40 76)">${letters(`7${'abcdef'[i]}`, 44)}</g>`,
  );
});
const [day, plain] = [PICKS['print-on-a-stick']!(), PICKS['five-marshmallows']!()];
cells.push(
  at(
    2 * WIDE,
    HIGH,
    1,
    `<rect x="12" y="12" width="${WIDE - 24}" height="${HIGH - 24}" rx="36" fill="${C.fire}"/>` +
      [day, plain, PICKS['on-a-stick']!()]
        .map(
          (mark, i) =>
            `<circle cx="${140 + i * 210}" cy="220" r="92" fill="${C.dusk}"/>` +
            at(140 + i * 210 - 66, 220 - 66, 132 / 512, mark),
        )
        .join('') +
      at(90, 390, 0.7, `<g transform="translate(${-name.left} ${-name.top})">${name.inside}</g>`),
  ),
);
const size = [COLUMNS * WIDE, Math.ceil(cells.length / COLUMNS) * HIGH] as const;
await Bun.write(
  new URL('../../earlier/marshmallow-paws.png', import.meta.url).pathname,
  png(svg(...size, `<rect width="${size[0]}" height="${size[1]}" fill="#f3dcc4"/>${cells.join('')}`), size[0]),
);
