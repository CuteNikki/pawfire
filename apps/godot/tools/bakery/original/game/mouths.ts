import type { Mouth, Species } from '@campfire/shared';

/**
 * Every mouth in every shape, as layers of paths: 0, 0 is the middle of the head's front, one unit is a degree, and y points up.
 * They always go from the inside out, so nothing sticks through anything: the inside of a mouth, what lies or stands in it, cut off
 * at its edge, then its lines, and over the lower one only a tongue that's out.
 */

/** What a mouth does right now. */
export const MOUTH_SHAPES = ['smile', 'grin', 'laugh', 'talk', 'blep', 'yawn', 'oh', 'pout', 'ouch', 'wail'] as const;
export type MouthShape = (typeof MOUTH_SHAPES)[number];
/** Two front teeth are what a fang is for a bunny or a mouse. */
export type MouthKind = Mouth | 'teeth';
export const mouthKind = (mouth: Mouth, species: Species): MouthKind =>
  mouth === 'fang' && (species === 'bunny' || species === 'mouse') ? 'teeth' : mouth;
/** Those that show their tongue already when they do nothing. */
export const SHOWS_TONGUE: ReadonlySet<Mouth> = new Set(['tongue', 'blep']);
/** Those in one curve, which goes along further down than the line from the nose. */
export const LOW_MOUTHS: ReadonlySet<Mouth> = new Set(['smile', 'underbite']);

export interface MouthLayer {
  path: string;
  fill?: 'mouth' | 'tongue' | 'tooth';
  /** How thick a line goes along it, over what it's filled with. */
  line?: number;
  /** Nothing of it is outside of this. */
  within?: string;
}

const { cos, max, sin } = Math;
type Spot = readonly [x: number, y: number];
/** From a spot past another one to a third, as a canvas bends its lines. */
type Bend = readonly [from: Spot, past: Spot, to: Spot];

const say = (spot: Spot) => spot.map((value) => value.toFixed(3)).join(' ');
const polygon = (spots: readonly Spot[]) => `M${spots.map(say).join('L')}Z`;
/** One bend after the other, as the rest of a path that's at the start of the first. */
const along = (bends: readonly Bend[]) => bends.map(([, past, to]) => `Q${say(past)} ${say(to)}`).join('');
const start = (bends: readonly Bend[]): Spot => bends[0]?.[0] ?? [0, 0];
const end = (bends: readonly Bend[]): Spot => bends.at(-1)?.[2] ?? [0, 0];
const lineOf = (bends: readonly Bend[]) => `M${say(start(bends))}${along(bends)}`;
const mirrored = ([x, y]: Spot): Spot => [-x, y];
const scaled = (bends: readonly Bend[], size: number): Bend[] =>
  bends.map((bend) => bend.map(([x, y]) => [x * size, y]) as unknown as Bend);
const mix = ([ax, ay]: Spot, [bx, by]: Spot, share: number): Spot => [ax + (bx - ax) * share, ay + (by - ay) * share];
/** The rest of a bend after a part of it. */
const after = ([from, past, to]: Bend, share: number): Bend => {
  const between = mix(past, to, share);
  return [mix(mix(from, past, share), between, share), between, to];
};
/** Two bends with a tip in the middle, from its left half. */
const both = ([from, past, to]: Bend): Bend[] => [
  [from, past, to],
  [to, mirrored(past), mirrored(from)],
];

/** Far below a mouth, far above and far to each side. */
const [LOW, HIGH, FAR] = [-40, -8, 16];
/** All there is on one side of a line, from where it starts to where it ends. */
const beyond = (bends: readonly Bend[], y: number) =>
  `${lineOf(bends)}L${say([FAR, end(bends)[1]])}L${say([FAR, y])}L${say([-FAR, y])}L${say([-FAR, start(bends)[1]])}Z`;

const CAT: Bend = [
  [-8.4, -17.6],
  [-4.8, -23],
  [0, -18.4],
];
/** How high a wobbly line is and how far it bends up and down. A calmer one still reaches the line from the nose. */
const WOBBLY = [-20, 3.2] as const;
const CALM = [-19.2, 1.3] as const;
const wave = (size: number, [y, high]: readonly [number, number]): Bend[] =>
  [0, 1, 2, 3, 4].map((i) => [
    [(-8.5 + i * 3.4) * size, y],
    [(-6.8 + i * 3.4) * size, i % 2 ? y - high : y + high],
    [(-5.1 + i * 3.4) * size, y],
  ]);
/** The line of a closed mouth, `size` times as wide as usual, and maybe with its tongue out. */
function lipsOf(kind: MouthKind, size: number, isOut: boolean): Bend[] {
  switch (kind) {
    case 'smile':
      return [
        [
          [-7.4 * size, -18.8],
          [0, -25.4],
          [7.4 * size, -18.8],
        ],
      ];
    case 'underbite':
      return [
        [
          [-8.6 * size, -18],
          [0, -23.4],
          [8.6 * size, -18],
        ],
      ];
    case 'wobbly':
      return wave(size, isOut ? CALM : WOBBLY);
    case 'pout':
      return [
        [
          [-4.6 * size, -21.4],
          [0, -15.6],
          [4.6 * size, -21.4],
        ],
      ];
    case 'smirk':
      // Up on one side
      return scaled(
        [
          [
            [-5.4, -19.6],
            [-3.4, -22.2],
            [0, -18.6],
          ],
          [
            [0, -18.6],
            [6, -23.4],
            [10.4, -15.4],
          ],
        ],
        size,
      );
    default:
      return scaled(both(CAT), size);
  }
}

/** A tooth that points down from `top`, or up if its tip is above that. Its foot is wherever it's cut off. */
const pointed = (x: number, wide: number, top: number, tip: number): Spot[] => [
  [x - wide, top],
  [x, tip],
  [x + wide, top],
];
/**
 * The teeth of a mouth, from this high up down to `tip`, or up to it for lower ones: pointed ones are so far to the side, and so
 * wide to each side.
 */
function teethOf(kind: MouthKind, [aside, wide]: readonly [number, number], top: number, tip: number): string[] {
  switch (kind) {
    case 'fang':
      return [polygon(pointed(aside, wide, top, tip))];
    case 'fangs':
    case 'underbite':
      return [-1, 1].map((side) => polygon(pointed(side * aside, wide, top, tip)));
    case 'teeth':
      return [-1, 1].map((side) => {
        const to = side * wide;
        return `M${say([0, top])}L${say([0, tip])}L${say([to - side * 0.8, tip])}Q${say([to, tip])} ${say([to, tip + 0.8])}L${say([to, top])}Z`;
      });
    default:
      return [];
  }
}

/** A tongue from a spot down, so wide to each side and so long, leaning to its left by an angle. */
function tongueFrom([x, y]: Spot, wide: number, long: number, lean = 0) {
  const at = (across: number, down: number): Spot => [
    x + across * cos(lean) + down * sin(lean),
    y + across * sin(lean) - down * cos(lean),
  ];
  const bend = max(0, long - wide);
  const sides = `M${say(at(-wide, 0))}L${say(at(-wide, bend))}C${say(at(-wide, bend + wide * 1.33))} ${say(at(wide, bend + wide * 1.33))} ${say(at(wide, bend))}L${say(at(wide, 0))}`;
  return { path: sides, crease: `M${say(at(0, long * 0.3))}L${say(at(0, long * 0.62))}` };
}
/** The closest thing to an oval that a path can be. */
const oval = (x: number, y: number, wide: number, high: number) =>
  `M${say([x + wide, y])}A${say([wide, high])} 0 0 1 ${say([x - wide, y])}A${say([wide, high])} 0 0 1 ${say([x + wide, y])}Z`;

const [THIN, USUAL, OPEN] = [1.1, 2, 1.7];

/** An open mouth: what's in it, and what its line is. */
interface Opening {
  path: string;
  /** From so high to so low in its middle. */
  top: number;
  bottom: number;
  wide: number;
}

/** What's inside of an open mouth, in order, and its edge. */
const filled = ({ path, bottom, top, wide }: Opening, teeth: MouthLayer[], hasTongue = true): MouthLayer[] => [
  { path, fill: 'mouth' },
  ...(hasTongue
    ? [{ path: oval(0, bottom, wide * 0.8, (top - bottom) * 0.42), fill: 'tongue', within: path } as const]
    : []),
  ...teeth.map((tooth) => ({ ...tooth, within: path })),
  { path, line: OPEN },
];
const asTeeth = (paths: string[]): MouthLayer[] => paths.map((path) => ({ path, fill: 'tooth', line: THIN }));

/** Below a line that goes from one side to the other, down to this deep in the middle. */
function below(bends: readonly Bend[], bottom: number, round = 1): Opening {
  const [[ax, ay], [bx, by]] = [start(bends), end(bends)];
  // Three quarters of the way to where a curve like this is drawn
  const deep = (bottom - (ay + by) / 8) / 0.75;
  return {
    path: `${lineOf(bends)}C${say([bx * round, deep])} ${say([ax * round, deep])} ${say([ax, ay])}Z`,
    top: (ay + by) / 2,
    bottom,
    wide: (bx - ax) / 2,
  };
}

/** All teeth from cheek to cheek, so high in the middle. With its tongue out, only the upper ones show. */
function allTeeth(size: number, high: number, isOut: boolean): MouthLayer[] {
  const wide = 9.6 * size;
  const upper: Bend[] = [
    [
      [-wide, -17],
      [0, -20.6],
      [wide, -17],
    ],
  ];
  const opening = below(upper, -18.8 - high, 0.72);
  const edge = -18.8 - (isOut ? high * 0.42 : 0);
  const row = isOut
    ? `M${say([-wide, HIGH])}L${say([-wide, -17])}Q${say([0, edge * 2 + 17])} ${say([wide, -17])}L${say([wide, HIGH])}Z`
    : opening.path;
  const gaps = [-0.56, -0.19, 0.19, 0.56].map((x) => `M${say([x * wide, HIGH])}L${say([x * wide, LOW])}`).join('');
  return [
    { path: opening.path, fill: 'mouth' },
    { path: row, fill: 'tooth', ...(isOut && { line: THIN }), within: opening.path },
    ...(isOut
      ? [
          {
            path: [-0.56, -0.19, 0.19, 0.56]
              .map((x) => `M${say([x * wide, HIGH])}L${say([x * wide, edge + 0.4 + x * x * 5])}`)
              .join(''),
            line: 0.8,
            within: opening.path,
          },
        ]
      : [{ path: gaps, line: 0.8, within: opening.path }]),
    { path: opening.path, line: OPEN },
  ];
}

/** Those with single teeth, which take some room. */
const HAS_TEETH: ReadonlySet<MouthKind> = new Set(['fang', 'fangs', 'teeth', 'underbite']);

/** Just above the line of a mouth, where its upper teeth begin. */
const GUMS = -18.9;

/** Open by so much below the middle of its line, or all of it. */
function opened(kind: MouthKind, size: number, depth: number, isOut = false): MouthLayer[] {
  // The teeth stay together, only that there's more of them to see
  if (kind === 'grin') return allTeeth(0.9 + (size - 0.9) * 0.6, 4.6 + depth * 0.55, isOut);
  if (kind === 'wobbly') return filled(below(wave(size * 0.8, CALM), -20 - depth, 0.9), [], !isOut);
  if (kind === 'smile' || kind === 'underbite') {
    const wide = 5.8 * size;
    const upper: Bend = [
      [-wide, -19.2],
      [0, -20.8],
      [wide, -19.2],
    ];
    // Lower teeth stand on its edge
    const teeth = teethOf(kind, [2.9 * size, 2 * size], -20.2 - depth, -19.6 - depth * 0.36);
    return filled(below([upper], -20 - depth, 0.92), asTeeth(teeth), !isOut);
  }
  if (kind === 'smirk') {
    // Up on the same side as its line, all the way from one corner to the other
    const lips: Bend[] = [
      [
        [-5.2, -20],
        [-2.4, -21],
        [0, -18.8],
      ],
      [
        [0, -18.8],
        [4.6, -21.2],
        [8.4, -16.2],
      ],
    ];
    return filled(below(scaled(lips, size), -20 - depth, 0.95), [], !isOut);
  }
  const lips = scaled(both(CAT), size);
  // Teeth need more room
  const isWide = HAS_TEETH.has(kind);
  const upper = both(after(lips[0] as Bend, isWide ? 0.24 : 0.5));
  const isFlat = kind === 'teeth';
  const tip = max(-20.4 - depth * (isFlat ? 0.5 : 0.72), -25.8);
  const teeth = teethOf(kind, isFlat ? [0, 2.5 * size] : [3.9 * size, 2.7 * size], GUMS, tip);
  return [
    ...filled(below(upper, -20.2 - depth, isWide ? 0.8 : 1), asTeeth(teeth), !isOut),
    { path: lineOf(lips), line: USUAL },
  ];
}

/** Where a tongue comes out of a closed mouth, how far to its left it leans, and how wide it is to each side if it has less room. */
const TONGUES: Partial<Record<MouthKind, readonly [x: number, y: number, lean: number, wide?: number]>> = {
  blep: [4.4, -18.4, 0.24],
  smile: [1.8, -20.6, 0.08],
  smirk: [4.2, -18.8, 0.12],
  wobbly: [3.4, -19.4, 0],
  underbite: [0, -20, 0],
  // From behind the teeth, out beside them
  teeth: [2.7, -18.4, 0.38, 2.5],
};
function closed(kind: MouthKind, isOut: boolean): MouthLayer[] {
  // Nobody pouts with their tongue out
  const [drawn, size] = kind === 'pout' && isOut ? (['cat', 0.75] as const) : [kind, kind === 'tiny' ? 0.62 : 1];
  if (drawn === 'grin') return allTeeth(1, 6.4, false);
  const lips = lipsOf(drawn, size, isOut);
  const [x, y, lean, narrow] = TONGUES[drawn] ?? [0, -17.8, 0];
  const wide = narrow ?? (isOut ? 3 : 2.5) * (size < 1 ? 0.8 : 1);
  const tongue = tongueFrom([x, y], wide, isOut ? 9 : 7.2, lean).path;
  // Upper teeth hang from the line, and lower ones stand on it
  const teeth =
    drawn === 'underbite'
      ? teethOf(drawn, [4.3, 2.6], -22, -16)
      : teethOf(drawn, drawn === 'teeth' ? [0, 2.7] : [4.4, 2.7], GUMS, drawn === 'teeth' ? -24.6 : -25.6);
  return [
    ...(isOut || drawn === 'tongue' || drawn === 'blep'
      ? [{ path: tongue, fill: 'tongue', line: 1.5, within: beyond(lips, LOW) } as const]
      : []),
    ...asTeeth(teeth).map((tooth) => ({ ...tooth, within: beyond(lips, drawn === 'underbite' ? HIGH : LOW) })),
    { path: lineOf(lips), line: USUAL },
    // A lip that sticks out
    ...(drawn === 'pout' ? [{ path: `M${say([-1.9, -24])}Q${say([0, -25.4])} ${say([1.9, -24])}`, line: USUAL }] : []),
  ];
}

/** Wide open with a yawn, with the teeth there are to see then. */
function yawning(kind: MouthKind): MouthLayer[] {
  const [top, high] = [-18.4, 5.4];
  const opening = { path: oval(0, top - high, 4.4, high), top, bottom: top - high * 2, wide: 4.4 };
  const teeth =
    kind === 'underbite'
      ? teethOf(kind, [2.1, 1.7], -29.2, -24.2)
      : kind === 'grin'
        ? [`M${say([-6, HIGH])}L${say([-6, -20.8])}Q${say([0, -22.2])} ${say([6, -20.8])}L${say([6, HIGH])}Z`]
        : teethOf(kind, kind === 'teeth' ? [0, 2.2] : [2.2, 1.9], -18.6, kind === 'teeth' ? -21.9 : -23.6);
  return filled(opening, asTeeth(teeth));
}

/** All that a mouth is drawn from, from the inside out. */
export function mouthLayers(shape: MouthShape, kind: MouthKind): MouthLayer[] {
  const small = kind === 'tiny' || kind === 'pout' ? 0.62 : 1;
  // Whoever pouts still smiles about something funny
  const open = kind === 'pout' || kind === 'tiny' || kind === 'tongue' || kind === 'blep' ? 'cat' : kind;
  switch (shape) {
    case 'smile':
      return closed(kind, false);
    case 'grin':
      return opened(open, small, 6 * small);
    case 'laugh':
      return opened(open, 1.3 * small, 9.5 * small);
    case 'talk':
      // A bit more, for teeth to be seen
      return opened(open, 0.9 * small, (HAS_TEETH.has(open) ? 5.2 : 4) * small);
    case 'blep': {
      // It's out already if nothing happens, so there it's all the way out of an open mouth, over the lower lip
      const isAll = kind === 'tongue' || kind === 'blep';
      if (!isAll && kind !== 'grin') return closed(kind, true);
      const { path, crease } = tongueFrom([0, isAll ? -22.6 : -22.2], isAll ? 3.3 : 3, isAll ? 10 : 8.4);
      return [
        ...opened(open, 1.1, 6, true),
        { path, fill: 'tongue', line: 1.5 },
        ...(isAll ? [{ path: crease, line: 0.9 }] : []),
      ];
    }
    case 'yawn':
      return yawning(kind);
    case 'oh':
      return filled({ path: oval(0, -21.1, 2.3, 2.7), top: -18.4, bottom: -23.8, wide: 2.3 }, []);
    case 'pout':
      return [{ path: `M${say([-4.2, -20.7])}Q${say([0, -16.3])} ${say([4.2, -20.7])}`, line: USUAL }];
    case 'ouch': {
      // Lips pressed together, trembling
      const lips = [0, 1, 2, 3, 4].map((i): Bend => {
        const [x, y] = [-7.5 + i * 3, i % 2 ? -23.6 : -16.8];
        return [
          [x, i === 0 ? -20.8 : -20.2],
          [x + 1.5, y],
          [x + 3, i === 4 ? -20.8 : -20.2],
        ];
      });
      return [{ path: lineOf(lips), line: USUAL }];
    }
    case 'wail': {
      // Wide open, with corners that hang down and a lip that trembles
      const lip: Spot[] = [
        [5.4, -28],
        [3.6, -25.6],
        [1.8, -23.4],
        [0, -25.6],
        [-1.8, -28],
        [-3.6, -25.6],
        [-5.4, -23.4],
        [-7.6, -25.2],
      ];
      const edge = [0, 2, 4, 6].map((i) => `Q${say(lip[i] as Spot)} ${say(lip[i + 1] as Spot)}`).join('');
      const path = `M${say([-7.6, -25.2])}C${say([-6.4, -16.2])} ${say([6.4, -16.2])} ${say([7.6, -25.2])}${edge}Z`;
      return filled({ path, top: -18.4, bottom: -27.2, wide: 6.2 }, []);
    }
  }
}

/** With what's drawn one after the other, on a canvas. */
export function drawLayers(
  context: CanvasRenderingContext2D,
  layers: readonly MouthLayer[],
  colors: Record<NonNullable<MouthLayer['fill']>, string>,
) {
  for (const { path, fill, line, within } of layers) {
    const shape = new Path2D(path);
    context.save();
    if (within) context.clip(new Path2D(within));
    if (fill) {
      context.fillStyle = colors[fill];
      context.fill(shape);
    }
    if (line) {
      context.lineWidth = line;
      context.stroke(shape);
    }
    context.restore();
  }
}
