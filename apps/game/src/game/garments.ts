import * as THREE from 'three';

import { FOOT, inkAlong } from './bands';
import { ARM, bendWithBody, BODY, SHIN, TORSO } from './cat-shapes';
import {
  abs,
  band,
  at as byLevel,
  capFolds,
  cos,
  crease,
  drape,
  folds,
  hemLine,
  hypot,
  level,
  markLine,
  max,
  min,
  NO_LINE,
  PI,
  reach,
  sheet,
  sin,
  smooth,
  traced,
  valleys,
  type Drape,
  type Flat,
} from './drafts/kit';
import { ball, cut, join, measure, mirrored, sculpt, stick, type Field, type Vector } from './sculpt';
import {
  between,
  button,
  CREAM,
  cutAt,
  dot,
  GOLD,
  grow,
  INK,
  keep,
  onto,
  patch,
  piece,
  rim,
  thinLine,
  union,
  wire,
} from './sewing';
import { OUTLINE_WIDTH } from './toon';

/** The clothes that came later. They're made of the same parts as those in wardrobe.ts, which hands them over. */
export type LaterClothes = 'pinafore' | 'hoodie' | 'pyjamas' | 'vest' | 'robe' | 'dragon' | 'sailor' | 'coat';
export interface Garment {
  /** What there's no fur to see of, on the body and on an arm, as solid shapes. */
  covers: { body: Field; arm?: Field };
  body: () => THREE.BufferGeometry[];
  /** The same without a thick collar, for below a scarf or a bandana. */
  tied?: () => THREE.BufferGeometry[];
  /** Whether each leg has its own part of it. */
  hasLegs?: true;
  /** On an arm that hangs down from its shoulder. */
  sleeve?: () => THREE.BufferGeometry[];
  /** For what doesn't follow the closest joints. */
  bends?: (geometry: THREE.BufferGeometry) => THREE.BufferGeometry;
}
/** What other clothes are made with. */
export interface Tools {
  SHOULDERS: Field;
  BIB: Field;
  STRAPS: Field;
  trouserLeg: (by: number) => Field;
  HEM: (z: number) => number;
  sewnOn: (x0: number, y0: number, across: number, up: number, round: number) => Field;
  hem: (around: Field, by: number) => THREE.BufferGeometry;
  wrist: (around: Field, by: number) => THREE.BufferGeometry;
  sculptThing: (field: Field, cell?: number, high?: number) => THREE.BufferGeometry;
  sculptArm: (field: Field) => THREE.BufferGeometry;
  top: (by: number, neck: number, neckMore: number, waist?: number, waistMore?: number) => Field;
  step: (y: number, height: number) => number;
  HOOD_FRONT: number;
  HOOD_HIGH: number;
  HOOD_BACK: number;
}
/** How far each stands off: in front of the chest, at the tail, and where an arm and its sleeve hang. */
const OFF: Record<LaterClothes, [chest: number, tail: number, besideArm: number, sleeve: number]> = {
  // What hangs loosely gives way to a paw
  pinafore: [0.02, 0.068, 0.049, 0],
  hoodie: [0.024, 0.02, 0.022, 0.022],
  pyjamas: [0.026, 0.026, 0.035, 0.022],
  vest: [0.04, 0.045, 0.037, 0],
  robe: [0.03, 0.055, 0.036, 0.03],
  dragon: [0.024, 0.022, 0.022, 0.022],
  sailor: [0.022, 0.014, 0.016, 0.02],
  coat: [0.036, 0.06, 0.045, 0.037],
};
const offOf = <T>(of: (off: (typeof OFF)[LaterClothes]) => T) =>
  Object.fromEntries(Object.entries(OFF).map(([kind, off]) => [kind, of(off)])) as Record<LaterClothes, T>;
/** The same as in wardrobe.ts. */
export const LATER_THICKNESS = offOf(([chest]) => chest);
export const LATER_TAIL_OUT = offOf(([, tail]) => tail);
export const LATER_BESIDE_ARM = offOf(([, , body, sleeve]) => ({ body, sleeve }));
/** A coat's neck goes on up into the head, or whoever looks up would show fur. */
const IN_HEAD = 0.605;
const BIG_LOW: Vector = [-0.42, 0.03, -0.42];
const BIG_HIGH: Vector = [0.42, 0.62, 0.36];
export const sculptBig = (field: Field, cell = 0.0125) =>
  markLine(sculpt(field, BIG_LOW, BIG_HIGH, cell), field, OUTLINE_WIDTH);
/** Ink where one thing ends on another, everywhere around the body. */
export const inkOn = (around: Field, below: Field, by = 0.004, cell = 0.0105) =>
  rim(around, below, by, BIG_LOW, BIG_HIGH, cell);
export const spotOn = (field: Field, x: number, y: number, z: number, by = 0) =>
  onto(field, new THREE.Vector3(x, y, z), by);

/** Something flat on the front of the body, as seen from there. */
const inFront = (ground: Field) => (x: number, y: number, by: number) => {
  let z = 0.35;
  for (let i = 0; i < 24; i++) z -= ground(x, y, z) * 0.8;
  const { at, out } = onto(ground, new THREE.Vector3(x, y, z), 0);
  return at.addScaledVector(out, by);
};
const sewn = (ground: Field, shape: (x: number, y: number) => number, middle: Flat, thick = 0.006, step = 0.011) =>
  thinLine(sheet({ place: inFront(ground), outline: traced(shape, middle, step), thick, under: 0.008 }), 0.6);
/** A pocket with a line of ink all around it on the cloth: a usual one would only be there in bits, on something this flat. */
function pocketOn(
  ground: Field,
  shape: (x: number, y: number) => number,
  middle: Flat,
  thick: number,
  step: number,
  color: Parameters<typeof piece>[1],
) {
  const outline = traced(shape, middle, step);
  const foot = outline.map(([x, y]) => inFront(ground)(x, y, 0));
  const inside = inFront(ground)(...middle, 0);
  return [
    piece(thinLine(sheet({ place: inFront(ground), outline, thick }), NO_LINE), color),
    inkAlong(ground, foot, (spot) => spot.clone().sub(inside), true, POCKET_LINE),
  ];
}
const POCKET_LINE = 0.0065;
/** Without a line where nobody should see one. */
function noLineAt(geometry: THREE.BufferGeometry, where: Field) {
  const [position, fold] = [geometry.getAttribute('position'), geometry.getAttribute('fold')];
  for (let i = 0; i < position.count; i++)
    if (where(position.getX(i), position.getY(i), position.getZ(i)) < 0) fold.setX(i, NO_LINE);
  return geometry;
}
/** Printed on, so there's no line around it. */
const print = (ground: Field, shape: (x: number, y: number) => number, middle: Flat, step = 0.011) =>
  thinLine(
    sheet({ place: inFront(ground), outline: traced(shape, middle, step), thick: 0.0035, under: 0.008 }),
    NO_LINE,
  );
const roundButton = (
  ground: Field,
  x: number,
  y: number,
  dye: 'mark' | 'dark' | 'own',
  { color = CREAM, size = 0.014, by = 0.002 } = {},
) => {
  const { at, out } = spotOn(ground, x, y, 0.3, by);
  return button(at, out, [size, 0.009], dye, color);
};
export const oval =
  (cx: number, cy: number, across: number, up: number, turn = 0) =>
  (x: number, y: number) => {
    const [p, q] = [x - cx, y - cy];
    const [u, v] = [p * cos(turn) + q * sin(turn), q * cos(turn) - p * sin(turn)];
    return (hypot(u / across, v / up) - 1) * min(across, up);
  };

/** Where the belly is widest: cloth hangs straight down from there, or a bit further out, instead of going back in between the legs. */
const WIDEST = 0.28;
/**
 * The body in cloth that hangs: so far off above the belly, straight down below it, and then out more and more. `flare` is how much it
 * goes out for each metre at first, and `swing` how much more for each metre further down.
 */
const hanging = (by: number, flare: number, swing: number): Field => {
  const [side, front] = [0.2007 + by, 0.1728 + by];
  const column: Field = (x, y, z) => {
    const down = max(0, WIDEST - y);
    return max((hypot(x, (z * side) / front) - side - down * flare - down ** 2 * swing) * 0.84, y - WIDEST);
  };
  return union(grow(BODY, by), column);
};
/** Everything that hangs with a flare, for the tests: how far out it is in a direction and at a height, and from where to where. */
export const flares: Record<
  string,
  { far: (angle: number, y: number) => number; from: number; to: (angle: number) => number }
> = {};
export const flareOf = ({ far, top, low }: Drape) => ({
  far: (angle: number, y: number) => far(angle, (top(angle) - y) / (top(angle) - low(angle))),
  to: low,
});
/** What hangs down loosely, for the bakery: from how high up, down to where, and how easily it moves, from 0 to 1. */
export const HANGS: Record<string, [from: number, to: number, moves: number]> = {
  pinafore: [0.33, 0.12, 0.4],
  robe: [0.262, 0.1, 0.3],
  coat: [0.29, 0.12, 0.25],
};
const flareIn = (field: Field, to: number) => ({
  far: (angle: number, y: number) => reach(field, angle, y, 0),
  from: WIDEST,
  to: () => to,
});
/**
 * Its corners go along with the hips, and with the legs only a little, as it's wide enough for them to move in it. In front it's so much
 * more: that lies in the lap of someone who sits.
 */
const LEGS = 0.1;
const hangs =
  (below: number, lap: number) =>
  (geometry: THREE.BufferGeometry): THREE.BufferGeometry => {
    bendWithBody(geometry);
    const [position, joints, weights] = ['position', 'skinIndex', 'skinWeight'].map((name) =>
      geometry.getAttribute(name),
    ) as [THREE.BufferAttribute, THREE.BufferAttribute, THREE.BufferAttribute];
    for (let i = 0; i < position.count; i++) {
      const [x, y] = [position.getX(i), position.getY(i)];
      const own = 1 - smooth(y, below - 0.03, below);
      if (!own) continue;
      const chest = smooth(y, 0.23, 0.43);
      const leg = (LEGS + (lap - LEGS) * smooth(position.getZ(i), 0, 0.14)) * (1 - smooth(y, 0.13, 0.3));
      const left = smooth(x, -0.1, 0.1);
      const wanted = [(1 - leg) * (1 - chest), (1 - leg) * chest, leg * left, leg * (1 - left)];
      const before = [0, 6, 4, 5].map((joint) =>
        [0, 1, 2, 3].reduce(
          (sum, slot) => sum + (joints.getComponent(i, slot) === joint ? weights.getComponent(i, slot) : 0),
          0,
        ),
      );
      joints.setXYZW(i, 0, 6, 4, 5);
      const [a, b, c, d] = wanted.map((share, k) => share * own + before[k]! * (1 - own)) as [
        number,
        number,
        number,
        number,
      ];
      const total = a + b + c + d;
      weights.setXYZW(i, a / total, b / total, c / total, d / total);
    }
    return geometry;
  };
/** How close to the middle of the back an angle is, from 0 to 1, where tails are. */
export const atTail = (angle: number, wide: number) => {
  const off = abs((((angle % (PI * 2)) + PI * 2) % (PI * 2)) - PI) / wide;
  return off < 1 ? (0.5 + 0.5 * cos(off * PI)) ** 0.8 : 0;
};

export function laterGarments(tools: Tools) {
  const { SHOULDERS, BIB, STRAPS, trouserLeg, HEM, sewnOn, hem, wrist, top, step } = tools;
  const sculptThing: Tools['sculptThing'] = (...of) => capFolds(tools.sculptThing(...of));
  const sculptArm: Tools['sculptArm'] = (...of) => capFolds(tools.sculptArm(...of));
  const { HOOD_FRONT, HOOD_HIGH, HOOD_BACK } = tools;
  const made: Partial<Record<LaterClothes, Garment>> = {};

  /** Turned up around the ankles, with a gap between them. */
  const cuffsOf = (around: Field, up: number, hemAt = HEM) =>
    [(_: number, y: number, z: number) => abs(y - hemAt(z) - 0.008) - up, (x: number) => 0.008 - abs(x)].reduce(
      (kept, only) => cut(0.02, kept, (x, y, z) => -only(x, y, z)),
      around,
    );
  const legSeams = (cloth: Field) =>
    [1, -1].map((side) =>
      wire(
        [0.115, 0.145, 0.175, 0.205].map((y) => spotOn(cloth, 0, y, side * 0.2).at),
        0.0055,
      ),
    );
  /**
   * A hood folded back, as the raincoat's: its edge is a soft roll which here goes all the way around the neck and closes in front, and a
   * bag hangs from it.
   */
  const foldedHood = (dye: 'printed' | 'plain', edgeDye: 'dark' | 'mark' | 'printed') => {
    const edge = Array.from({ length: 33 }, (_, i) => i * 11.25).map((degrees): [Vector, number] => {
      const [aside, back] = [sin((degrees * PI) / 180), -cos((degrees * PI) / 180)];
      const behind = smooth(back, -0.2, 1);
      return [
        [
          aside * 0.158,
          0.476 + (HOOD_FRONT - 0.476) * smooth(back, -1, 0.1) + (HOOD_HIGH - HOOD_FRONT) * behind,
          -0.012 - back * (back > 0 ? HOOD_BACK : 0.15),
        ],
        0.019 + behind * 0.015,
      ];
    });
    const roll = join(0.012, ...edge.slice(1).map(([to, thick], i) => stick(edge[i]![0], to, edge[i]![1], thick)));
    const bag = cut(
      0.012,
      join(
        0.06,
        ball([0, HOOD_HIGH - 0.042, -0.164], [0.15, 0.066, 0.086]),
        ball([0, HOOD_HIGH - 0.087, -0.178], [0.075, 0.045, 0.064]),
      ),
      ball([0, HOOD_HIGH + 0.028, -0.15], [0.13, 0.05, 0.062]),
    );
    const inside = new THREE.CircleGeometry(1, 16, 0, PI)
      .rotateX(-PI / 2)
      .scale(0.158, 1, HOOD_BACK)
      .translate(0, HOOD_HIGH + 0.002, -0.012);
    return {
      field: union(roll, bag),
      pieces: [
        piece(sculptThing(bag, 0.0145), dye),
        piece(sculptThing(roll, 0.0125), edgeDye),
        piece(thinLine(inside, 1), 'own', INK),
      ],
    };
  };
  /** A skirt below a waistband: a cloth with folds that get deeper towards its hem. */
  interface Skirt {
    waist: number;
    low: number;
    /** How much further out its hem is than its waist, and how much of that comes only towards the hem: 1 is a cone. */
    flare: number;
    hollow: number;
    folds: number;
    deepest: number;
    arch?: number;
    lining?: number;
  }
  const DEEP = 0.93;
  const waists = new Map<number, number>();
  const waistAt = (angle: number) => {
    const known = waists.get(angle) ?? reach(TORSO, angle, 0.352, 0.017, DEEP);
    waists.set(angle, known);
    return known;
  };
  const skirt = ({ waist, low, flare, hollow, folds: times, deepest, arch = 0, lining = 1 }: Skirt): Drape => ({
    // Steeply down from the waistband, and out more and more: never a bulge, not in its folds and over a tail either
    far: (angle, down) =>
      waistAt(angle) +
      (flare + folds(angle, times) * deepest * (1 - 0.9 * atTail(angle, 0.7)) + 0.016 * atTail(angle, 1.1)) *
        down ** hollow,
    top: () => waist,
    low: (angle) => low - 0.003 * folds(angle, times) + arch * atTail(angle, 0.62),
    thick: 0.009,
    deep: DEEP,
    lining,
    around: [96, 48, 24],
    rows: [11, 6, 4],
  });

  // A dungaree dress
  {
    const waist = between(grow(TORSO, 0.0215), 0.343, 0.373);
    const cloth = keep(BIB, (_, y) => 0.335 - y);
    const heart = (x: number, y: number) => {
      const [a, b] = [abs(x) / 0.029, (y - 0.386) / 0.029];
      return (hypot(a * 0.95, b - 0.75 * Math.sqrt(a + 0.002)) - 1) * 0.02;
    };
    const SHAPE = { waist: 0.36, low: 0.152, flare: 0.1, hollow: 1.6, folds: 11, deepest: 0.014, arch: 0.07 };
    const outer = skirt(SHAPE);
    flares.pinafore = { ...flareOf(outer), from: SHAPE.waist };
    /** It goes on where the outer one ends, right behind that, or its hem would be a step at the sides. */
    // Only a strip there: any more would come through in the lap of someone who sits.
    const begins = (angle: number) => outer.low(angle) + 0.03;
    const below: Drape = {
      ...outer,
      far: (angle, down) => {
        const [top, low, from] = [outer.top(angle), outer.low(angle), begins(angle)];
        const there = (top - from + (from - low + 0.02) * down) / (top - low);
        return outer.far(angle, there) - byLevel([0.0105, 0.0135, 0.016]);
      },
      top: begins,
      rows: [5, 4, 3],
      low: (angle) => outer.low(angle) - 0.02,
      lining: 0.45,
    };
    /** Below 0 from so far above the hem of the outer one. */
    const pastHem =
      (above: number): Field =>
      (x, y, z) =>
        y - outer.low(Math.atan2(x, z / DEEP)) - above;
    const edges = union(BIB, STRAPS, waist);
    made.pinafore = {
      covers: { body: union(BIB, between(grow(BODY, 0.019), 0.235, 0.355)) },
      bends: hangs(0.34, 0.25),
      body: () => [
        piece(sculptThing(cloth), 'printed'),
        // Its line along the hem is drawn on: the other one is right behind it
        piece(noLineAt(drape(outer), pastHem(0.004)), 'printed'),
        piece(hemLine(outer), 'own', INK),
        ...valleys(SHAPE.folds).map((angle, i) => piece(crease(outer, angle, 0.5 + (i % 2) * 0.17), 'dark')),
        // A light one below it that peeks out just as far everywhere
        piece(
          noLineAt(drape(below), (...at) => -pastHem(0.002)(...at)),
          'mark',
        ),
        patch(sculptThing(waist, 0.0105)),
        rim(
          // It runs out along the band, below the arms
          (x, y, z) => edges(x, y, z) + OUTLINE_WIDTH * smooth(abs(x), 0.095, 0.15) * (1 - smooth(y, 0.385, 0.41)),
          keep(SHOULDERS, (_, y) => 0.355 - y),
          0.006,
          BIG_LOW,
          BIG_HIGH,
          0.0095,
        ),
        patch(sculptThing(STRAPS, 0.0095)),
        piece(print(grow(SHOULDERS, 0.012), heart, [0, 0.39], 0.0075), 'mark'),
        ...[-0.08, 0.08].flatMap((x) => {
          const { at, out } = spotOn(STRAPS, x, 0.402, 0.16, 0.002);
          return button(at, out, [0.017, 0.009], 'own', GOLD);
        }),
      ],
    };
  }

  // A hoodie
  {
    const cloth = between(top(0.021, 1, 0, 0.205, 0.004), 0.165, IN_HEAD);
    const sleeve = between((x, y, z) => ARM(x, y, z) - 0.016 - 0.005 * (1 - step(y, -0.136)), -0.182, 0.1);
    const pouch = (x: number, y: number) => {
      const [a, b] = [abs(x) - 0.082 - max(0, 0.285 - y) * 0.55 + 0.014, abs(y - 0.262) - 0.045 + 0.014];
      return hypot(max(a, 0), max(b, 0)) + min(0, max(a, b)) - 0.014;
    };
    const paw = [
      [0, 0.338, 0.028, 0.0225],
      [-0.0385, 0.366, 0.012, 0.015],
      [-0.0145, 0.388, 0.012, 0.015],
      [0.0145, 0.388, 0.012, 0.015],
      [0.0385, 0.366, 0.012, 0.015],
    ] as const;
    made.hoodie = {
      covers: { body: cloth, arm: sleeve },
      body: () => {
        const hood = foldedHood('printed', 'printed');
        const [waist, rest] = cutAt(sculptThing(cloth, 0.0125, IN_HEAD + 0.02), 0.205);
        return [
          piece(rest, 'printed'),
          piece(waist, 'ribbed'),
          hem(cloth, 0.012),
          ...hood.pieces,
          inkOn(
            hood.field,
            keep(cloth, (_, y) => y - 0.468),
            0.004,
            0.0125,
          ),
          ...pocketOn(cloth, pouch, [0, 0.262], 0.008, 0.016, 'dark'),
          ...paw.map(([x, y, a, b]) => piece(print(cloth, oval(x, y, a, b), [x, y], 0.008), 'mark')),
          ...[-1, 1].flatMap((side) => {
            const spots = [0.468, 0.451, 0.434, 0.418].map(
              (y, i) => spotOn(cloth, side * (0.056 + i * 0.003), y, 0.25, 0.007).at,
            );
            return [
              piece(wire(spots, 0.006), 'mark'),
              piece(dot(spots[3]!, new THREE.Vector3(0, 0, 1), [0.01, 0.01]), 'mark'),
            ];
          }),
        ];
      },
      sleeve: () => {
        const [cuff, rest] = cutAt(sculptArm(sleeve), -0.136);
        return [piece(rest, 'printed'), piece(cuff, 'ribbed'), wrist(sleeve, 0.007)];
      },
    };
  }

  // Pajamas
  {
    const closed = between(
      join(
        0.02,
        grow(BODY, 0.02),
        keep(hanging(0.022, 0.05, 0.8), (_, y) => y - 0.3),
      ),
      0.19,
      0.492,
    );
    // Open between its lapels, where fur is seen
    const shirt = keep(closed, (x, y, z) => (z > 0 ? ((y - 0.376) * 0.62 - abs(x)) * 0.85 : -1));
    const legs = keep(
      join(0.03, grow(TORSO, 0.012), trouserLeg(0.016)),
      (_, y, z) => HEM(z) - y,
      (_, y) => y - 0.25,
    );
    const cuffs = cuffsOf(grow(join(0.06, TORSO, mirrored(SHIN)), 0.03), 0.017);
    const sleeve = between((x, y, z) => ARM(x, y, z) - 0.014 - 0.006 * smooth(-y, 0, 0.14), -0.168, 0.1);
    /** Two lapels that are folded open, and a collar around the neck. */
    const lapel = (side: number) => (x: number, y: number) => {
      const across = x * side;
      return max(
        0.004 + max(0, y - 0.385) * 0.45 - across,
        across - 0.05 - max(0, y - 0.385) * 0.55,
        0.372 + across * 0.72 - y,
        y - 0.468,
      );
    };
    const collar = between(grow(TORSO, 0.033), 0.446, 0.498, 0.014);
    const open: Field = (x, y, z) => (z > 0.03 ? 0.034 + max(0, y - 0.45) * 0.45 - abs(x) : -1);
    const pocket = sewnOn(0.09, 0.345, 0.027, 0.027, 0.01);
    const trim = sewnOn(0.09, 0.368, 0.029, 0.006, 0.005);
    made.pyjamas = {
      covers: { body: union(shirt, legs), arm: sleeve },
      hasLegs: true,
      body: () => [
        piece(sculptThing(shirt), 'printed'),
        piece(sculptThing(legs), 'printed'),
        inkOn(
          shirt,
          keep(legs, (_, y) => y - 0.23),
          0.008,
        ),
        piece(sculptThing(cuffs, 0.0105), 'mark'),
        inkOn(
          union(legs, cuffs),
          keep(trouserLeg(0), (_, y) => y - 0.17),
          0.014,
        ),
        piece(sculptThing(keep(collar, open), 0.0095), 'mark'),
        inkOn(
          keep(collar, open),
          keep(shirt, (_, y) => y - 0.47),
          0.005,
        ),
        ...[-1, 1].map((side) => piece(sewn(closed, lapel(side), [side * 0.045, 0.435], 0.0085, 0.009), 'mark')),
        ...legSeams(legs).map((seam) => patch(seam)),
        piece(
          thinLine(
            wire(
              [0.37, 0.33, 0.28, 0.235, 0.202].map((y) => spotOn(closed, 0.027, y, 0.3, 0.001).at),
              0.0045,
            ),
            1,
          ),
          'mark',
        ),
        ...[0.345, 0.29, 0.235].flatMap((y) => roundButton(closed, 0, y, 'mark')),
        ...pocketOn(
          closed,
          (x, y) => (x < 0 ? 1 : min(pocket(x, y, 0), trim(x, y, 0))),
          [0.09, 0.345],
          0.006,
          0.01,
          'printed',
        ),
        piece(
          thinLine(
            sewn(closed, (x, y) => (x < 0 ? 1 : trim(x, y, 0)), [0.09, 0.368], 0.01, 0.007),
            NO_LINE,
          ),
          'mark',
        ),
      ],
      sleeve: () => {
        const [cuff, rest] = cutAt(sculptArm(sleeve), -0.142);
        return [piece(rest, 'printed'), piece(cuff, 'mark'), wrist(sleeve, 0.01)];
      },
    };
  }

  // A puffer vest
  {
    const PUFF = 0.066;
    const puffs = (y: number) => 0.022 + 0.013 * abs(sin(((y - 0.185) / PUFF) * PI)) ** 0.75;
    const offSeam = (y: number) => abs(((y - 0.185 + PUFF * 1.5) % PUFF) - PUFF / 2);
    const opening = (y: number) => 0.012 + max(0, y - 0.4) * 0.35;
    /** An arm comes out of a round hole, with room to turn in it. */
    const HOLE = mirrored(stick([0.1, 0.416, 0], [0.34, 0.37, 0], 0.074, 0.092));
    const whole = between((x, y, z) => (BODY(x, y, z) - puffs(y)) * 0.85, 0.187, 0.449);
    const holed = cut(0.026, whole, HOLE);
    const vest = keep(holed, (x, y, z) => (z > 0 ? opening(y) - abs(x) : -1));
    // The seams between its puffs
    const seams = keep(
      grow(BODY, 0.0315),
      (_, y) => offSeam(y) - 0.0035,
      (_, y) => 0.23 - y,
      (_, y) => y - 0.42,
      (x, y, z) => (z > 0 ? opening(y) + 0.012 - abs(x) : -1),
      (x, y, z) => 0.012 - HOLE(x, y, z),
    );
    // A soft edge around the holes, right on the vest
    const edging = keep(
      grow(BODY, 0.025),
      (x, y, z) => abs(HOLE(x, y, z) - 0.006) - 0.011,
      (_, y) => y - 0.47,
    );
    /** The line around a hole is drawn on: that of its inside would only be there in bits, between an arm and its edge. */
    const inHole: Field = (x, y, z) => HOLE(x, y, z) - 0.014;
    const holeLine = keep(
      grow(BODY, 0.027),
      (x, y, z) => abs(HOLE(x, y, z) + 0.008) - 0.005,
      (_, y) => y - 0.47,
    );
    const collar = keep(
      (x: number, y: number, z: number) => hypot(hypot(x, z * 1.05) - 0.149, (y - 0.468) * 0.95) - 0.027,
      (x, _, z) => (z > 0 ? 0.03 - abs(x) : -1),
    );
    made.vest = {
      covers: {
        body: keep(
          grow(BODY, 0.02),
          (_, y) => 0.19 - y,
          (_, y) => y - 0.45,
          (x, _, z) => (z > 0 ? 0.03 - abs(x) : -1),
          (x, y, z) => 0.012 - HOLE(x, y, z),
        ),
      },
      body: () => [
        piece(
          // Lines inside of its seams would only be there in bits
          noLineAt(
            measure(sculptThing(vest, 0.0105), 'fold', (_, y) => NO_LINE * (1 - smooth(offSeam(y), 0.008, 0.02))),
            inHole,
          ),
          'printed',
        ),
        piece(thinLine(sculptThing(seams, 0.0065), NO_LINE), 'dark'),
        piece(thinLine(sculptThing(edging, 0.0085), NO_LINE), 'dark'),
        piece(thinLine(sculptThing(holeLine, 0.0065), NO_LINE), 'own', INK),
        piece(sculptThing(collar, 0.0105), 'printed'),
        inkOn(
          union(vest, edging),
          keep(BODY, (x, y) => (y > 0.25 ? abs(x) - 0.06 : -1)),
          0.006,
        ),
        // The zip along both edges
        ...[-1, 1].map((side) =>
          piece(
            thinLine(
              wire(
                [0.2, 0.26, 0.32, 0.38, 0.435].map((y) => spotOn(BODY, side * (opening(y) + 0.008), y, 0.3, 0.031).at),
                0.0065,
              ),
              1,
            ),
            'mark',
          ),
        ),
        ...[-1, 1].map((side) =>
          piece(
            thinLine(
              wire(
                (
                  [
                    [0.092, 0.236],
                    [0.106, 0.26],
                    [0.12, 0.284],
                  ] as const
                ).map(([x, y]) => spotOn(BODY, side * x, y, 0.3, 0.036).at),
                0.0055,
              ),
              1,
            ),
            'mark',
          ),
        ),
      ],
    };
  }

  // A robe for a summer festival
  {
    // Open in front, down to where the two halves of its collar cross
    const hung = hanging(0.021, 0.05, 1.1);
    flares.robe = flareIn(hung, 0.12);
    const whole = between(hung, 0.1, 0.492, 0.014);
    const robe = keep(whole, (x, y, z) => (z > 0 ? (y - 0.374 - abs(x)) * 0.7 : -1));
    /** Its collar's middle line on one side, from the neck down across the chest into the sash. */
    const lineOf = (side: number): Vector[] => [
      [side * -0.006, 0.487, -0.142],
      [side * 0.055, 0.487, -0.13],
      [side * 0.107, 0.487, -0.085],
      [side * 0.137, 0.486, 0],
      [side * 0.105, 0.462, 0.1],
      [side * 0.06, 0.418, 0.15],
      [side * 0.012, 0.36, 0.17],
      [side * -0.034, 0.3, 0.18],
    ];
    /** Behind the neck both halves lie at the same height, so that they look like one. */
    const collarOf = (side: number, by: number) =>
      band(
        (x, y, z) => whole(x, y, z) - by * smooth(z, -0.12, 0.05) - (by && 0.0006),
        lineOf(side).map((spot) => new THREE.Vector3(...spot)),
        { half: 0.0185, thick: byLevel([0.008, 0.014, 0.024]), sink: 0.012 },
      );
    /** All around it, level. */
    const around = (y: number, on: Field) =>
      Array.from({ length: 24 }, (_, i) => {
        const angle = (i / 24) * PI * 2;
        const far = reach(on, angle, y, 0);
        return new THREE.Vector3(sin(angle) * far, y, cos(angle) * far * 0.92);
      });
    // Shapes from further away are rougher than its trims are thick, and the ink beside them would cover them
    const SASH = { y: 0.297, half: 0.035 };
    const sashThick = () => byLevel([0.012, 0.018, 0.03]);
    const bow = join(
      0.012,
      // High enough for a short tail to come out below it
      mirrored(stick([0.02, 0.35, -0.203], [0.085, 0.379, -0.196], 0.02, 0.036, 0.55)),
      mirrored(stick([0.02, 0.341, -0.204], [0.098, 0.318, -0.196], 0.016, 0.024, 0.5)),
      ball([0, 0.347, -0.206], [0.025, 0.027, 0.026]),
    );
    const sleeve = between((x, y, z) => (ARM(x, y, z) - 0.014 - 0.036 * smooth(-y, 0, 0.15)) * 0.85, -0.15, 0.1, 0.014);
    made.robe = {
      covers: { body: robe, arm: between(grow(ARM, 0.01), -0.13, 0.1) },
      bends: hangs(0.25, 0.3),
      body: () => [
        piece(sculptBig(robe), 'printed'),
        inkOn(
          robe,
          keep(BODY, (_, y) => y - 0.2),
          0.016,
          0.012,
        ),
        piece(thinLine(collarOf(-1, 0), 0.6), 'mark'),
        piece(thinLine(collarOf(1, 0.005), 0.6), 'mark'),
        piece(
          band(whole, around(SASH.y, whole), { half: SASH.half, thick: sashThick(), isClosed: true, line: FOOT }),
          'mark',
        ),
        ...(level()
          ? []
          : [
              inkOn(
                keep(grow(whole, sashThick()), (_, y) => abs(y - SASH.y) - SASH.half),
                robe,
                0.004,
              ),
            ]),
        ...(level() < 2
          ? [
              patch(
                band(grow(whole, sashThick() - 0.001), around(SASH.y, whole), {
                  half: 0.0085,
                  thick: level() ? 0.012 : 0.007,
                  isClosed: true,
                }),
              ),
            ]
          : []),
        piece(sculptBig(bow, 0.0105), 'mark'),
        // Where it's wrapped over
        piece(
          thinLine(
            wire(
              [0.268, 0.22, 0.17, 0.13, 0.108].map((y, i) => spotOn(robe, -0.045 - i * 0.004, y, 0.3).at),
              0.005,
            ),
            1,
          ),
          'dark',
        ),
      ],
      sleeve: () => {
        const cloth = markLine(
          sculpt(sleeve, [-0.17, -0.31, -0.17], [0.17, 0.12, 0.17], 0.0115),
          sleeve,
          OUTLINE_WIDTH,
        );
        // Its top is inside of the robe, where its line would come through in spots
        return [
          piece(
            noLineAt(cloth, (_, y) => -0.005 - y),
            'printed',
          ),
          // Only down at its opening: further up this would come out through the cloth
          rim(
            sleeve,
            keep(ARM, (_, y) => y + 0.1),
            0.02,
            [-0.17, -0.31, -0.17],
            [0.17, 0.12, 0.17],
            0.0095,
          ),
        ];
      },
    };
  }

  // A dragon onesie
  {
    // Down over the feet, for it to be one piece from the hood to the toes
    const hemAt = (z: number) => HEM(z) - 0.042;
    const cloth = keep(
      grow(BODY, 0.02),
      (_, y, z) => hemAt(z) - y,
      (_, y) => y - IN_HEAD,
    );
    const cuffs = cuffsOf(grow(BODY, 0.032), 0.017, hemAt);
    const belly = oval(0, 0.29, 0.1, 0.13);
    const sleeve = between((x, y, z) => ARM(x, y, z) - 0.016 - 0.005 * (1 - step(y, -0.136)), -0.182, 0.1);
    /** Round and soft, out of something in a direction: what it looks like, and about where it is. */
    const cone = (on: Field, near: Vector, to: Vector, long: number, thick: number) => {
      const { at } = spotOn(on, ...near, -thick * 0.35);
      const way = new THREE.Vector3(...to).normalize();
      const shape = new THREE.LatheGeometry(
        [0, 0.2, 0.42, 0.62, 0.79, 0.91, 0.98, 1].map(
          (h) => new THREE.Vector2(thick * (1 - h ** 1.7) ** 0.6, long * h),
        ),
        byLevel([18, 10, 6]),
      )
        .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), way))
        .translate(at.x, at.y, at.z);
      return { shape, field: stick(at.toArray(), at.addScaledVector(way, long * 0.6).toArray(), thick, thick * 0.6) };
    };
    made.dragon = {
      covers: { body: cloth, arm: sleeve },
      hasLegs: true,
      body: () => {
        const hood = foldedHood('printed', 'dark');
        return [
          piece(sculptThing(cloth, 0.0125, IN_HEAD + 0.02), 'printed'),
          piece(sculptThing(cuffs, 0.0105), 'dark'),
          inkOn(
            union(cloth, cuffs),
            keep(BODY, (_, y) => y - 0.12),
            0.014,
          ),
          ...hood.pieces,
          inkOn(
            hood.field,
            keep(cloth, (_, y) => y - 0.468),
            0.004,
            0.0125,
          ),
          // Two horns on the hood, and spikes from there down to above the tail
          ...(
            [
              [hood.field, [cone(hood.field, [0, 0.436, -0.34], [0, 0.3, -1], 0.06, 0.028)]],
              [
                hood.field,
                [-1, 1].map((side) => cone(hood.field, [side * 0.14, 0.46, -0.24], [side, 0.45, -0.75], 0.07, 0.024)),
              ],
              [cloth, [cone(cloth, [0, 0.358, -0.34], [0, 0.1, -1], 0.036, 0.018)]],
            ] as const
          ).flatMap(([on, cones]) => [
            ...cones.map(({ shape }) => piece(shape, 'mark')),
            inkOn(union(...cones.map(({ field }) => field)), on, 0.003, 0.0085),
          ]),
          piece(sewn(cloth, belly, [0, 0.29], 0.01, 0.011), 'mark'),
          ...[0.363, 0.311, 0.259, 0.21].map((y) => {
            const half = 0.1 * Math.sqrt(1 - ((y - 0.29) / 0.13) ** 2) - 0.013;
            return piece(
              thinLine(
                wire(
                  [-1, -0.5, 0, 0.5, 1].map((t) => spotOn(cloth, t * half, y - (1 - t * t) * 0.006, 0.3, 0.01).at),
                  0.0042,
                ),
                1,
              ),
              'dark',
            );
          }),
          ...legSeams(cloth).map((seam) => patch(seam)),
        ];
      },
      sleeve: () => {
        const [cuff, rest] = cutAt(sculptArm(sleeve), -0.136);
        return [piece(rest, 'printed'), piece(cuff, 'dark'), wrist(sleeve, 0.007)];
      },
    };
  }

  // A sailor top
  {
    const shirt = between(top(0.014, 1, 0, 0.206, 0.004), 0.175, 0.494);
    const sleeve = between((x, y, z) => ARM(x, y, z) - 0.013 - 0.008 * smooth(-y, 0, 0.09), -0.1, 0.1);
    /** Square behind, and narrower and narrower in front until it meets in the knot. */
    const collar =
      (more: number): Field =>
      (x, y, z) => {
        const across = abs(x);
        if (z < 0) {
          const [a, b] = [across - 0.118 + more + 0.03, 0.352 + more - y + 0.03];
          return hypot(max(a, 0), max(b, 0)) + min(0, max(a, b)) - 0.03;
        }
        return max(0.366 + more * 1.2 + across * 0.72 - y, across - 0.118 + more);
      };
    const neckline: Field = (x, y, z) => (z > 0 ? max(0, y - 0.375) * 0.55 - abs(x) : -1);
    const cloth = keep(grow(SHOULDERS, 0.0245), collar(0), neckline, (_, y) => y - 0.499);
    const stripe = keep(
      grow(SHOULDERS, 0.0295),
      (x, y, z) => abs(collar(0)(x, y, z) + 0.022) - 0.0065,
      (x, y, z) => neckline(x, y, z) + 0.004,
      (_, y) => y - 0.478,
    );
    const knot = join(
      0.008,
      ball([0, 0.374, 0.187], [0.022, 0.02, 0.02]),
      mirrored(stick([0.012, 0.368, 0.188], [0.048, 0.316, 0.196], 0.012, 0.028, 0.42)),
    );
    made.sailor = {
      covers: { body: shirt, arm: sleeve },
      body: () => {
        const [waist, rest] = cutAt(sculptThing(shirt), 0.206);
        return [
          piece(rest, 'mark'),
          piece(waist, 'plain'),
          hem(shirt, 0.008),
          piece(sculptThing(cloth, 0.0085), 'plain'),
          inkOn(
            cloth,
            keep(shirt, (_, y) => 0.33 - y),
            0.003,
            0.0105,
          ),
          piece(thinLine(sculptThing(stripe, 0.006), 1), 'mark'),
          piece(sculptThing(knot, 0.0068), 'dark'),
        ];
      },
      sleeve: () => {
        const [cuff, rest] = cutAt(sculptArm(sleeve), -0.074);
        return [piece(rest, 'mark'), piece(cuff, 'plain'), wrist(sleeve, 0.009)];
      },
    };
  }

  // A winter coat
  {
    const tufts = (x: number, y: number, z: number) => (sin(x * 62) + sin(y * 62) + sin(z * 62)) * 0.0026;
    const wide = hanging(0.028, 0.06, 1.2);
    flares.coat = flareIn(wide, 0.14);
    const coat = between(wide, 0.125, IN_HEAD);
    const wool = between((x, y, z) => (wide(x, y, z) - 0.012 - tufts(x, y, z)) * 0.85, 0.112, 0.152, 0.022);
    const collar: Field = (x, y, z) =>
      (hypot(hypot(x, z * 1.03) - 0.16, (y - 0.476) * 0.9) - 0.036 - tufts(x, y, z)) * 0.85;
    const sleeve = between(grow(ARM, 0.024), -0.165, 0.1);
    const cuff = between((x, y, z) => (ARM(x, y, z) - 0.034 - tufts(x, y, z)) * 0.85, -0.185, -0.14, 0.02);
    // Above where it bends in the lap of someone who sits, or it would stand up there
    const pocket = sewnOn(0.112, 0.328, 0.027, 0.022, 0.01);
    const woolCollar = () => [
      // Not on its inside, where a chin is
      piece(
        noLineAt(sculptBig(collar, 0.0125), (x, y, z) => max(hypot(x, z * 1.03) - 0.185, 0.47 - y)),
        'mark',
      ),
      inkOn(
        collar,
        // Not where its neck goes up into the head
        keep(
          coat,
          (_, y) => 0.38 - y,
          (_, y) => y - 0.485,
        ),
        0.003,
      ),
    ];
    const cloth = (hasCollar: boolean) => {
      const [below, neck] = cutAt(sculptBig(coat), 0.47);
      // Not what's in the wool, which would come through that where a leg is lifted
      const outside = cutAt(below, 0.14)[1];
      return [
        piece(outside, 'printed'),
        piece(neck, hasCollar ? 'mark' : 'printed'),
        piece(sculptBig(wool, 0.0125), 'mark'),
        inkOn(
          wool,
          keep(BODY, (_, y) => y - 0.2),
          0.022,
          0.012,
        ),
        ...(hasCollar ? woolCollar() : []),
        piece(
          thinLine(
            band(
              coat,
              [0.45, 0.39, 0.33, 0.27, 0.21, 0.14].map((y) => spotOn(coat, 0, y, 0.3).at),
              { half: 0.024, thick: byLevel(hasCollar ? [0.0055, 0.014, 0.024] : [0.0055, 0.01, 0.014]) },
            ),
            0.6,
          ),
          'dark',
        ),
        ...[-1, 1].flatMap((side) =>
          pocketOn(coat, (x, y) => (x * side < 0 ? 1 : pocket(x, y, 0)), [side * 0.112, 0.328], 0.008, 0.008, 'dark'),
        ),
        // Wooden toggles in loops. Under the end of a scarf there's only room for a flat one,
        // and at the roughest level a single one would be left as a splinter.
        ...(hasCollar ? [0.395, 0.335, 0.283] : byLevel([[0.335, 0.283], [0.335, 0.283], []])).flatMap((y) => {
          const flat = !hasCollar && y > 0.3 ? byLevel([0.009, 0.013, 0]) : 0;
          const spots = [-0.052, -0.026, 0, 0.026, 0.052].map((x) => spotOn(coat, x, y, 0.3, 0.009 - flat * 0.6).at);
          const { at } = spotOn(coat, 0, y, 0.3, byLevel([0.017, 0.022, 0.043]) - flat);
          return [
            ...(level() < 2 ? [piece(thinLine(wire(spots, 0.0055), 1), 'mark')] : []),
            piece(
              thinLine(
                (level() < 2
                  ? new THREE.CapsuleGeometry(0.0105, 0.032, byLevel([4, 3, 1]), byLevel([10, 7, 5])).rotateZ(PI / 2)
                  : new THREE.BoxGeometry(0.054, 0.022, 0.024)
                ).translate(at.x, at.y, at.z),
                byLevel([0.6, 0.6, NO_LINE]),
              ),
              'own',
              '#a9713f',
            ),
          ];
        }),
      ];
    };
    made.coat = {
      covers: { body: coat, arm: sleeve },
      bends: hangs(0.25, 0.3),
      body: () => cloth(true),
      // The wool would come through what's tied around it: only its neck is there, which goes up into the head
      tied: () => cloth(false),
      sleeve: () => [
        piece(sculptArm(sleeve), 'printed'),
        piece(sculptArm(cuff), 'mark'),
        wrist(union(sleeve, cuff), 0.022),
      ],
    };
  }

  return made as Record<LaterClothes, Garment>;
}
