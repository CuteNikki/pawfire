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
import { painted } from './painted';
import { ball, cut, join, markFolds, measure, mirrored, ring, sculpt, stick, type Field, type Vector } from './sculpt';
import { once } from './shape-store';

/**
 * Hats and clothes. A hat is seen from the middle of the head, which its ears stick out of, and clothes are the
 * body's own shape, a little bigger and cut off, so they bend along with it.
 */

/** How the fabric's paint treats a part. The numbers are the ones its shader knows. */
export const DYES = { own: 0, printed: 1, mark: 2, woven: 3, plain: 4, dark: 5 } as const;

const { abs, atan2, hypot, max, min, PI, sin } = Math;
const CREAM = '#fffaf0';
const INK = '#33242e';

const grow =
  (field: Field, by: number): Field =>
  (x, y, z) =>
    field(x, y, z) - by;
/** Only what's within all the others too, with soft edges: a line around a sharp one gets ragged. */
const keep = (field: Field, ...only: Field[]): Field =>
  only.reduce((kept, other) => cut(0.012, kept, (x, y, z) => -other(x, y, z)), field);
const union =
  (...fields: Field[]): Field =>
  (x, y, z) =>
    min(...fields.map((field) => field(x, y, z)));
/** What's left between two heights, with soft edges. */
const between = (field: Field, low: number, high: number, melt = 0.012) =>
  cut(
    melt,
    cut(melt, field, (_, y) => y - low),
    (_, y) => high - y,
  );

/** One piece in one color. `color` is for those that keep their own, whatever the player picks. */
function piece(geometry: THREE.BufferGeometry, dye: keyof typeof DYES, color = CREAM) {
  geometry.deleteAttribute('uv');
  if (!geometry.hasAttribute('fold')) measure(geometry, 'fold', () => 0);
  measure(geometry, 'dye', () => DYES[dye]);
  return painted(geometry, color);
}

/** Tiny ones don't need a line as thick as the rest. */
const thinLine = (geometry: THREE.BufferGeometry, share = 0.5) => measure(geometry, 'fold', () => share);

/** Something flat sewn on, in another color: a line would only be there in bits. */
const patch = (geometry: THREE.BufferGeometry) => piece(thinLine(geometry, 1), 'dark');

const dot = (at: THREE.Vector3, out: THREE.Vector3, [wide, thick]: readonly [number, number]) =>
  thinLine(
    new THREE.SphereGeometry(1, 18, 12)
      .scale(wide, wide, thick)
      .applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), out))
      .translate(at.x, at.y, at.z),
  );

/** A direction from the middle of the head, in degrees: around to the left from the front, and up. */
const towards = (around: number, up: number) =>
  new THREE.Vector3().setFromSphericalCoords(1, ((90 - up) * PI) / 180, (around * PI) / 180);

interface HatShape {
  /** What it takes up, for whoever lands on it. */
  field: Field;
  /** Where its edge runs: how high above the middle of the head, and by how much more towards the front. */
  edge?: [height: number, slope: number];
  /** What it does to ears that would stick through it. */
  ears?: Partial<Record<Species, EarRoom>>;
  pieces: () => THREE.BufferGeometry[];
}

/** How big ears still are under a hat, as a share, and how far it pushes them down, in metres. */
export interface EarRoom {
  size: number;
  down: number;
}
/** Right where the edge of a hat is: small enough to be under it, or a little further down. */
const UNDER_THE_EDGE: HatShape['ears'] = { otter: { size: 0.35, down: 0 }, dog: { size: 1, down: 0.05 } };

const sculptHat = (field: Field, cell = 0.0125) =>
  markFolds(sculpt(field, [-0.5, -0.14, -0.5], [0.5, 0.56, 0.5], cell), field);

/** Pulled over the top of the head: lower at the back than above the eyes. */
const cap = (by: number, front: number, slope: number) =>
  cut(0.014, grow(join(0.12, SKULL, ball([0, 0.2, -0.02], [0.2, 0.13, 0.19])), by), (_, y, z) => y - front - z * slope);

const COVERING: Record<Exclude<Hat, 'none' | 'flowers'>, HatShape> = {
  beanie: (() => {
    const wool = cap(0.022, 0.13, 0.34);
    const edge = 0.165;
    // Ribs all the way around
    const cuff: Field = keep(
      (x, y, z) => SKULL(x, y, z) - 0.05 - sin(atan2(x, z) * 36) * 0.0035,
      (_, y, z) => abs(y - edge - z * 0.34) - 0.034,
    );
    const pompom: Field = (x, y, z) =>
      hypot(x, y - 0.4, z + 0.03) - 0.072 - (sin(x * 95) + sin(y * 95) + sin(z * 95)) * 0.0035;
    return {
      field: union(wool, cuff, pompom),
      edge: [edge, 0.34],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptHat(wool), 'printed'),
        piece(sculptHat(cuff, 0.0105), 'dark'),
        piece(sculptHat(pompom, 0.0115), 'mark'),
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
    const fluff = (x: number, y: number, z: number) => (sin(x * 70) + sin(y * 70) + sin(z * 70)) * 0.004;
    const brim: Field = keep(
      (x, y, z) => SKULL(x, y, z) - 0.058 - fluff(x, y, z),
      (_, y, z) => abs(y - edge - z * 0.34) - 0.045,
    );
    const pompom: Field = (x, y, z) => hypot(x - 0.315, y - 0.36, z + 0.07) - 0.068 - fluff(x * 2, y * 2, z * 2) * 0.8;
    return {
      field: union(felt, brim, pompom),
      edge: [edge, 0.34],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptHat(felt), 'plain'),
        piece(sculptHat(brim, 0.0115), 'mark'),
        piece(sculptHat(pompom, 0.0115), 'mark'),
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
    const ribbon: Field = keep(grow(crown, 0.012), (x, y, z) => abs(y - height(x, z) - 0.045) - 0.03);
    return {
      field: union(brim, crown),
      edge: [0.2, 0.2],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptHat(join(0.03, brim, crown), 0.0115), 'woven', '#efcd85'),
        piece(sculptHat(ribbon), 'plain'),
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
        const pieces = [piece(sculptHat(skin), 'printed'), piece(sculptHat(edge, 0.0105), 'dark')];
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
        return [piece(sculptHat(top, 0.0145), 'plain'), ...spots];
      },
    };
  })(),
};

/** Those that leave the top of a head free. They lie on whatever is there: a bare skull, or wool. */
const OPEN: Record<OpenHat, (head: Field) => HatShape> = {
  flowers: (head) => {
    /** The wreath lies in front of the ears, and behind them. */
    const wreath = (around: number) => {
      const out = towards(around, 46 - 12 * abs(around / 180));
      return { out, at: onHead(out, head) };
    };
    const spots = [-62, -37, -13, 12, 36, 61, 118, 149, 180, 211, 242].map(wreath);
    return {
      field: (x, y, z) => min(...spots.map(({ at }) => hypot(x - at.x, y - at.y, z - at.z) - 0.05)),
      pieces: () => {
        const vine = new THREE.CatmullRomCurve3(
          Array.from({ length: 24 }, (_, i) => {
            const { at, out } = wreath((i / 24) * 360 - 180);
            return at.addScaledVector(out, 0.008);
          }),
          true,
        );
        const pieces = [piece(thinLine(new THREE.TubeGeometry(vine, 80, 0.014, 7, true)), 'own', '#6f9c4e')];
        spots.forEach(({ at, out }, i) => {
          const size = [1.12, 0.84, 1, 0.9][i % 4] ?? 1;
          const facing = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), out);
          const place = (geometry: THREE.BufferGeometry) => {
            const { x, y, z } = at.clone().addScaledVector(out, 0.022);
            return thinLine(geometry.scale(size, size, size).applyQuaternion(facing).translate(x, y, z), 0.35);
          };
          for (let petal = 0; petal < 5; petal++) {
            const shape = new THREE.SphereGeometry(1, 12, 8).scale(0.024, 0.03, 0.011).translate(0, 0.031, 0);
            pieces.push(piece(place(shape.rotateZ((petal / 5) * PI * 2 + i)), i % 2 ? 'mark' : 'plain'));
          }
          pieces.push(piece(place(new THREE.SphereGeometry(0.017, 12, 8).translate(0, 0, 0.007)), 'own', '#f5bd3d'));
          for (const side of [-1, 1]) {
            const leaf = new THREE.SphereGeometry(1, 10, 6).scale(0.014, 0.034, 0.007).translate(0, 0.06, -0.012);
            pieces.push(piece(place(leaf.rotateZ(side * 1.35 + i * 0.4)), 'own', i % 2 ? '#86b35c' : '#6f9c4e'));
          }
        });
        return pieces;
      },
    };
  },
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
        ...[-0.07, 0.07].map((x) => piece(button(x, 0.405, 0.024, 0.017), 'own', '#f7bd35')),
      ];
    },
  },
};

export const hatShape = (hat: Exclude<Hat, 'none'>, species: Species) =>
  once(hatName(hat, species), () => mergeGeometries(hatOf(hat, species).pieces()));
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
