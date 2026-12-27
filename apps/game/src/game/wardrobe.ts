import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Clothes, Hat, Species } from '@campfire/shared';

import {
  ARM,
  bendWithBody,
  BODY,
  hasWool,
  isOpen,
  onHead,
  OPEN_HATS,
  SKULL,
  stretchable,
  WOOLLY_SKULL,
  type OpenHat,
} from './cat-shapes';
import { OPEN } from './open-hats';
import { ball, cut, join, markFolds, measure, mirrored, ring, sculpt, stick, type Field, type Vector } from './sculpt';
import {
  between,
  CREAM,
  dot,
  fluff,
  GOLD,
  grow,
  INK,
  keep,
  patch,
  piece,
  sculptOnHead,
  thinLine,
  towards,
  union,
} from './sewing';
import { once } from './shape-store';

/**
 * Hats and clothes. A hat is seen from the middle of the head, which its ears stick out of, and clothes are the
 * body's own shape, a little bigger and cut off, so they bend along with it.
 */

const { abs, atan2, hypot, max, min, sin } = Math;

export interface HatShape {
  /** What it takes up, for whoever lands on it. */
  field: Field;
  /** Where its edge runs: how high above the middle of the head, and by how much more towards the front. */
  edge?: [height: number, slope: number];
  /** What it does to ears that would stick through it. */
  ears?: Partial<Record<Species, EarRoom>>;
  pieces: () => THREE.BufferGeometry[];
  /** What looks the same from a few metres away, for one of many small things. Only converted games have it. */
  simpler?: () => THREE.BufferGeometry[];
}

/** How big ears still are under a hat, as a share, and how far it pushes them down, in metres. */
export interface EarRoom {
  size: number;
  down: number;
}
/** Right where the edge of a hat is: small enough to be under it, or a little further down. */
const UNDER_THE_EDGE: HatShape['ears'] = {
  otter: { size: 0.35, down: 0 },
  dog: { size: 0.95, down: 0.11 },
  monkey: { size: 1, down: 0.06 },
};

/** Pulled over the top of the head: lower at the back than above the eyes. */
const cap = (by: number, front: number, slope: number) =>
  cut(0.014, grow(join(0.12, SKULL, ball([0, 0.2, -0.02], [0.2, 0.13, 0.19])), by), (_, y, z) => y - front - z * slope);

/**
 * The same, but going straight down from a height on. A ribbon that follows the curve from the crown of a hat to its brim ends
 * in a thin edge there, which gets ragged.
 */
const straightBelow =
  (field: Field, height: (x: number, z: number) => number): Field =>
  (x, y, z) =>
    field(x, max(y, height(x, z)), z);

const COVERING: Record<Exclude<Hat, 'none' | OpenHat>, HatShape> = {
  beanie: (() => {
    const wool = cap(0.022, 0.13, 0.34);
    const edge = 0.165;
    // Ribs all the way around
    const cuff: Field = keep(
      (x, y, z) => SKULL(x, y, z) - 0.05 - sin(atan2(x, z) * 36) * 0.0035,
      (_, y, z) => abs(y - edge - z * 0.34) - 0.034,
    );
    const pompom: Field = (x, y, z) => hypot(x, y - 0.4, z + 0.03) - 0.072 - fluff(x, y, z);
    return {
      field: union(wool, cuff, pompom),
      edge: [edge, 0.34],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptOnHead(wool), 'printed'),
        piece(sculptOnHead(cuff, 0.0105), 'dark'),
        piece(sculptOnHead(pompom, 0.0115), 'mark'),
      ],
    };
  })(),
  santa: (() => {
    // Bent over to one side, down to the pompom
    const bend: [Vector, number][] = [
      [[0.02, 0.36, -0.04], 0.15],
      [[0.09, 0.45, -0.06], 0.105],
      [[0.18, 0.475, -0.07], 0.075],
      [[0.27, 0.42, -0.07], 0.052],
    ];
    const felt = join(0.07, cap(0.024, 0.13, 0.34), ...bend.map(([at, size]) => ball(at, [size, size, size])));
    const edge = 0.16;
    const wool = (x: number, y: number, z: number) => (sin(x * 70) + sin(y * 70) + sin(z * 70)) * 0.004;
    const brim: Field = keep(
      (x, y, z) => SKULL(x, y, z) - 0.058 - wool(x, y, z),
      (_, y, z) => abs(y - edge - z * 0.34) - 0.045,
    );
    const pompom: Field = (x, y, z) => hypot(x - 0.315, y - 0.36, z + 0.07) - 0.068 - wool(x * 2, y * 2, z * 2) * 0.8;
    return {
      field: union(felt, brim, pompom),
      edge: [edge, 0.34],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptOnHead(felt), 'plain'),
        piece(sculptOnHead(brim, 0.0115), 'mark'),
        piece(sculptOnHead(pompom, 0.0115), 'mark'),
      ],
    };
  })(),
  straw: (() => {
    // Tilted back, for the face to stay in the sun
    const height = (x: number, z: number) => 0.2 + z * 0.2 + sin(atan2(x, z) * 3) * 0.01 - hypot(x, z) ** 2 * 0.12;
    const brim: Field = (x, y, z) => {
      const across = hypot(x, z * 1.04) - 0.44;
      const up = abs(y - height(x, z)) - 0.004;
      return (hypot(max(across, 0), max(up, 0)) + min(0, max(across, up)) - 0.015) * 0.9;
    };
    // As wide as the head at its foot, which would stick out of the brim around it otherwise
    const crown = cut(
      0.02,
      join(
        0.05,
        ball([0, 0.27, -0.03], [0.215, 0.19, 0.205]),
        stick([0, 0.2, -0.02], [0, 0.32, -0.035], 0.2, 0.17),
        grow(SKULL, 0.012),
      ),
      (x, y, z) => y - height(x, z),
    );
    const whole = join(0.07, brim, crown);
    const ribbon: Field = cut(
      0.01,
      straightBelow(grow(whole, 0.014), (x, z) => height(x, z) + 0.075),
      (x, y, z) => 0.032 - abs(y - height(x, z) - 0.072),
    );
    return {
      field: union(brim, crown),
      edge: [0.2, 0.2],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptOnHead(whole, 0.0115), 'woven', '#efcd85'),
        piece(thinLine(sculptOnHead(ribbon, 0.0105), 1), 'plain'),
      ],
    };
  })(),
  witch: (() => {
    // Wide and a bit wavy, with a point that hangs over to one side
    const height = (x: number, z: number) =>
      0.195 + z * 0.22 + sin(atan2(x, z) * 3 + 0.6) * 0.014 - hypot(x, z) ** 2 * 0.2;
    const brim: Field = (x, y, z) => {
      const across = hypot(x, z * 1.04) - 0.46;
      const up = abs(y - height(x, z)) - 0.004;
      return (hypot(max(across, 0), max(up, 0)) + min(0, max(across, up)) - 0.015) * 0.9;
    };
    const crown = cut(
      0.02,
      join(
        0.05,
        ball([0, 0.26, -0.03], [0.215, 0.17, 0.205]),
        stick([0, 0.3, -0.04], [0.01, 0.46, -0.085], 0.165, 0.092),
        stick([0.01, 0.46, -0.085], [0.05, 0.59, -0.12], 0.092, 0.05),
        stick([0.05, 0.59, -0.12], [0.15, 0.64, -0.12], 0.05, 0.02),
        grow(SKULL, 0.012),
      ),
      (x, y, z) => y - height(x, z),
    );
    const whole = join(0.07, brim, crown);
    const band = (x: number, y: number, z: number) => y - height(x, z) - 0.072;
    const ribbon: Field = cut(
      0.01,
      straightBelow(grow(whole, 0.014), (x, z) => height(x, z) + 0.075),
      (x, y, z) => 0.034 - abs(band(x, y, z)),
    );
    const buckle: Field = keep(
      grow(crown, 0.027),
      (_, __, z) => 0.05 - z,
      (x, y, z) => max(abs(x) - 0.05, abs(band(x, y, z)) - 0.046),
      (x, y, z) => -max(abs(x) - 0.026, abs(band(x, y, z)) - 0.022),
    );
    return {
      field: union(brim, crown),
      edge: [0.195, 0.22],
      ears: { ...UNDER_THE_EDGE, dog: { size: 0.9, down: 0.13 } },
      pieces: () => [
        piece(sculptOnHead(whole, 0.0145, 0.7), 'plain'),
        piece(thinLine(sculptOnHead(ribbon, 0.0125), 1), 'mark'),
        piece(sculptOnHead(buckle, 0.0095), 'own', GOLD),
      ],
    };
  })(),
  frog: (() => {
    const eyes = mirrored(ball([0.11, 0.315, 0.09], [0.084, 0.084, 0.074]));
    const skin = join(0.03, cap(0.026, 0.1, 0.36), eyes);
    const edge = keep(
      (x, y, z) => SKULL(x, y, z) - 0.036,
      (_, y, z) => abs(y - 0.112 - z * 0.36) - 0.014,
    );
    return {
      field: skin,
      edge: [0.112, 0.36],
      ears: UNDER_THE_EDGE,
      pieces: () => {
        const pieces = [piece(sculptOnHead(skin), 'printed'), piece(sculptOnHead(edge, 0.0105), 'dark')];
        for (const side of [-1, 1]) {
          const out = new THREE.Vector3(side * 0.22, 0.12, 1).normalize();
          const eye = new THREE.Vector3(side * 0.11, 0.315, 0.09);
          pieces.push(
            piece(dot(eye.clone().addScaledVector(out, 0.064), out, [0.058, 0.018]), 'own', CREAM),
            piece(dot(eye.clone().addScaledVector(out, 0.079), out, [0.034, 0.01]), 'own', INK),
            piece(dot(onHead(towards(side * 27, 44), skin), towards(side * 27, 44), [0.022, 0.006]), 'own', '#ef8f8f'),
          );
        }
        // A wide smile, from cheek to cheek
        const smile = new THREE.CatmullRomCurve3(
          [-16, -9, 0, 9, 16].map((around) =>
            onHead(towards(around, 42 + (around / 16) ** 2 * 5), skin).multiplyScalar(1.004),
          ),
        );
        pieces.push(
          piece(
            measure(new THREE.TubeGeometry(smile, 20, 0.007, 8), 'fold', () => 1),
            'own',
            INK,
          ),
        );
        return pieces;
      },
    };
  })(),
  mushroom: (() => {
    const [middle, size]: [Vector, Vector] = [
      [0, 0.17, -0.01],
      [0.48, 0.35, 0.455],
    ];
    const top = cut(0.05, ball(middle, size), (x, y, z) => y - 0.185 - z * 0.16 + hypot(x, z) ** 2 * 0.1);
    return {
      field: top,
      edge: [0.185, 0.16],
      // Folded in, but for a bunny's
      ears: {
        ...UNDER_THE_EDGE,
        fox: { size: 0.65, down: 0 },
        mouse: { size: 0.6, down: 0 },
        deer: { size: 0.65, down: 0.02 },
        axolotl: { size: 0.8, down: 0.05 },
      },
      pieces: () => {
        const spots = [
          [0, 78, 0.075],
          [38, 47, 0.062],
          [-30, 40, 0.07],
          [96, 45, 0.07],
          [-92, 42, 0.062],
          [150, 48, 0.066],
          [-150, 42, 0.074],
          [4, 22, 0.036],
          [66, 20, 0.042],
          [-64, 18, 0.04],
          [178, 20, 0.045],
        ].map(([around = 0, up = 0, wide = 0]) => {
          const way = towards(around, up);
          const at = new THREE.Vector3(way.x * size[0], way.y * size[1], way.z * size[2]).add(
            new THREE.Vector3(...middle),
          );
          const out = new THREE.Vector3(way.x / size[0], way.y / size[1], way.z / size[2]).normalize();
          return piece(
            measure(dot(at, out, [wide, 0.012]), 'fold', () => 0.7),
            'mark',
          );
        });
        return [piece(sculptOnHead(top, 0.0145), 'plain'), ...spots];
      },
    };
  })(),
};

const hats = new Map<string, HatShape>();
/** A hat as it sits on an animal, and its name: only the open ones are another shape on wool. */
const hatName = (hat: Hat, species: Species) => (isOpen(hat) && hasWool(species) ? `${hat} on wool` : hat);
function hatOf(hat: Exclude<Hat, 'none'>, species: Species) {
  if (!isOpen(hat)) return COVERING[hat];
  const name = hatName(hat, species);
  let shape = hats.get(name);
  if (!shape) hats.set(name, (shape = OPEN[hat](hasWool(species) ? WOOLLY_SKULL : SKULL)));
  return shape;
}

interface Garment {
  /** What there's no fur to see of, on the body and on an arm, as solid shapes. */
  covers: { body: Field; arm?: Field };
  body: () => THREE.BufferGeometry[];
  /** On an arm that hangs down from its shoulder. */
  sleeve?: () => THREE.BufferGeometry[];
}

const sculptGarment = (field: Field, cell = 0.0125) =>
  markFolds(sculpt(field, [-0.32, 0.03, -0.3], [0.32, 0.56, 0.32], cell), field);
const sculptSleeve = (field: Field) =>
  markFolds(sculpt(field, [-0.14, -0.31, -0.14], [0.14, 0.12, 0.14], 0.0115), field);

/** The spot on the front of the body, `by` metres above the fur. */
function onFront(x: number, y: number, by: number) {
  let z = 0.35;
  for (let i = 0; i < 20; i++) z -= (BODY(x, y, z) - by) * 0.8;
  return new THREE.Vector3(x, y, z);
}
const button = (x: number, y: number, by: number, wide = 0.015) =>
  dot(onFront(x, y, by), new THREE.Vector3(x * 2, 0.1, 1).normalize(), [wide, 0.008]);

/** Where clothes end at the neck, just inside the neckwear. */
const COLLAR = 0.5;

const SHIRT = between(grow(BODY, 0.018), 0.185, COLLAR);
const SHIRT_SLEEVE = between(grow(ARM, 0.018), -0.085, 0.1);
const SWEATER = between(grow(BODY, 0.026), 0.18, COLLAR);
const SWEATER_SLEEVE = between(grow(ARM, 0.022), -0.165, 0.1);
/** How far a raincoat stands off: wider and wider towards the bottom. */
const wide = (y: number) => 0.022 + max(0, 0.38 - y) * 0.17;
const RAINCOAT = between((x, y, z) => (BODY(x, y, z) - wide(y)) * 0.95, 0.125, COLLAR);
const RAINCOAT_SLEEVE = between((x, y, z) => ARM(x, y, z) - 0.02 + min(0, y) * 0.06, -0.175, 0.1);
const TROUSERS = between(grow(BODY, 0.018), 0.098, 0.335);

const GARMENTS: Record<Exclude<Clothes, 'none'>, Garment> = {
  shirt: {
    covers: { body: SHIRT, arm: SHIRT_SLEEVE },
    body: () => [
      piece(sculptGarment(SHIRT), 'printed'),
      piece(sculptGarment(ring([0, 0.472, 0.004], [0.134, 0.132], 0.014)), 'mark'),
    ],
    sleeve: () => [
      piece(sculptSleeve(SHIRT_SLEEVE), 'printed'),
      piece(sculptSleeve(between(grow(ARM, 0.025), -0.1, -0.066)), 'mark'),
    ],
  },
  sweater: {
    covers: { body: SWEATER, arm: SWEATER_SLEEVE },
    body: () => [
      piece(sculptGarment(SWEATER), 'printed'),
      piece(sculptGarment(between(grow(BODY, 0.033), 0.165, 0.205)), 'dark'),
      piece(sculptGarment(ring([0, 0.468, 0.004], [0.142, 0.138], 0.024)), 'dark'),
    ],
    sleeve: () => [
      piece(sculptSleeve(SWEATER_SLEEVE), 'printed'),
      piece(sculptSleeve(between(grow(ARM, 0.031), -0.185, -0.14)), 'dark'),
    ],
  },
  raincoat: {
    covers: { body: RAINCOAT, arm: RAINCOAT_SLEEVE },
    body: () => {
      const more = (by: number, ...only: Field[]) => keep(grow(RAINCOAT, by), ...only);
      const front: Field = (_, __, z) => 0.02 - z;
      return [
        piece(sculptGarment(RAINCOAT), 'printed'),
        // The hood hangs down its back
        piece(
          sculptGarment(
            join(0.03, ball([0, 0.455, -0.145], [0.118, 0.07, 0.055]), ring([0, 0.478, 0], [0.142, 0.14], 0.02)),
          ),
          'dark',
        ),
        // Where it's closed, and two pockets
        patch(
          sculptGarment(
            more(
              0.01,
              front,
              (x) => abs(x) - 0.022,
              (_, y) => 0.14 - y,
              (_, y) => y - 0.46,
            ),
            0.0105,
          ),
        ),
        patch(
          sculptGarment(
            more(
              0.013,
              front,
              (x) => abs(abs(x) - 0.105) - 0.042,
              (_, y) => abs(y - 0.275) - 0.02,
            ),
            0.0105,
          ),
        ),
        ...[0.41, 0.33, 0.25].map((y) => piece(button(0, y, wide(y) + 0.0105), 'mark')),
      ];
    },
    sleeve: () => [
      piece(sculptSleeve(RAINCOAT_SLEEVE), 'printed'),
      piece(sculptSleeve(between((x, y, z) => ARM(x, y, z) - 0.028 + min(0, y) * 0.06, -0.19, -0.155)), 'dark'),
    ],
  },
  overalls: {
    covers: { body: TROUSERS },
    body: () => {
      const front: Field = (_, __, z) => 0.02 - z;
      const bib = keep(
        grow(BODY, 0.018),
        front,
        (x) => abs(x) - 0.092,
        (_, y) => 0.3 - y,
        (_, y) => y - 0.425,
      );
      const straps = keep(
        grow(BODY, 0.023),
        (x) => abs(abs(x) - 0.07) - 0.022,
        (_, y) => 0.32 - y,
        (_, y) => y - COLLAR,
      );
      const pocket = keep(
        grow(BODY, 0.024),
        front,
        (x) => abs(x) - 0.047,
        (_, y) => abs(y - 0.355) - 0.03,
      );
      return [
        piece(sculptGarment(join(0.004, TROUSERS, bib)), 'printed'),
        piece(sculptGarment(straps, 0.0105), 'dark'),
        patch(sculptGarment(pocket, 0.0105)),
        piece(sculptGarment(between(grow(BODY, 0.028), 0.082, 0.118)), 'mark'),
        ...[-0.07, 0.07].map((x) => piece(button(x, 0.405, 0.024, 0.017), 'own', GOLD)),
      ];
    },
  },
};

export const hatShape = (hat: Exclude<Hat, 'none'>, species: Species) =>
  once(hatName(hat, species), () => mergeGeometries(hatOf(hat, species).pieces()));
/** The same from a few metres away, for the converter. */
export const simplerHat = (hat: Exclude<Hat, 'none'>, species: Species) => {
  const { simpler } = hatOf(hat, species);
  return simpler ? mergeGeometries(simpler()) : null;
};
export const garmentShape = (kind: Exclude<Clothes, 'none'>) =>
  once(kind, () => bendWithBody(mergeGeometries(GARMENTS[kind].body())));
/** What clothes hide of whoever wears them, for the converter to leave out. */
export const coveredBy = (kind: Exclude<Clothes, 'none'>) => GARMENTS[kind].covers;
export function sleeveShape(kind: Exclude<Clothes, 'none'>) {
  const { sleeve } = GARMENTS[kind];
  return sleeve ? once(`${kind} sleeve`, () => stretchable(mergeGeometries(sleeve()))) : null;
}

const heads = new Map<string, Field>();
/** A head with this hat on, for what lands on it. */
export function headWith(hat: Hat, species: Species): Field {
  const name = hatName(hat, species);
  let field = heads.get(name);
  if (!field) heads.set(name, (field = hat === 'none' ? SKULL : union(SKULL, hatOf(hat, species).field)));
  return field;
}

/** How high the edge of a hat runs on the head, which hides what's inside the ears below it. */
export const hatEdge = (hat: Hat): [height: number, slope: number] =>
  (hat !== 'none' && !isOpen(hat) && COVERING[hat].edge) || [-1, 0];

const FREE: EarRoom = { size: 1, down: 0 };
/** How much room a hat leaves for an animal's ears. */
export const earRoom = (hat: Hat, species: Species): EarRoom =>
  (hat !== 'none' && !isOpen(hat) && COVERING[hat].ears?.[species]) || FREE;

/** How far clothes stand off the chest, for what hangs in front of it. */
export const THICKNESS: Record<Clothes, number> = {
  none: 0,
  shirt: 0.012,
  sweater: 0.022,
  raincoat: 0.024,
  overalls: 0.018,
};

/** The same for the fur at the root of a tail, which comes out of them. */
export const TAIL_OUT: Record<Clothes, number> = {
  none: 0,
  shirt: 0.018,
  sweater: 0.026,
  raincoat: 0.045,
  overalls: 0.018,
};

/** What there is to do to have all hats and clothes ready. */
export const wardrobeTasks = () => [
  ...(Object.keys(COVERING) as (keyof typeof COVERING)[]).map((hat) => () => hatShape(hat, 'cat')),
  ...OPEN_HATS.flatMap((hat) => (['cat', 'sheep'] as const).map((species) => () => hatShape(hat, species))),
  ...(Object.keys(GARMENTS) as Exclude<Clothes, 'none'>[]).flatMap((kind) => [
    () => garmentShape(kind),
    () => sleeveShape(kind),
  ]),
];
