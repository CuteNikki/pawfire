import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Clothes, Hat, Neckwear, Species } from '@campfire/shared';

import { backsOf, type BackKind } from './backs';
import { inkBelow } from './bands';
import {
  ARM,
  belowHat,
  bendWithBody,
  BODY,
  fitOf,
  headField,
  isOpen,
  JOINTS,
  LEG,
  onHead,
  OPEN_HATS,
  SHIN,
  SKULL,
  stretchable,
  TORSO,
  type OpenHat,
} from './cat-shapes';
import { bucketHat } from './drafts/bucket';
import { level } from './drafts/kit';
import { LATER_BESIDE_ARM, LATER_TAIL_OUT, LATER_THICKNESS, laterGarments, type Garment } from './garments';
import { OPEN } from './open-hats';
import { ball, cut, join, markLine, measure, mirrored, sculpt, stick, type Field, type Vector } from './sculpt';
import {
  between,
  bobble,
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
  sculptOnHead,
  thinLine,
  towards,
  union,
  wire,
} from './sewing';
import { once } from './shape-store';
import { OUTLINE_WIDTH } from './toon';

/**
 * Hats and clothes. A hat is seen from the middle of the head, which its ears stick out of, and clothes are the
 * body's own shape, a little bigger and cut off, so they bend along with it.
 */

const { abs, atan2, cos, hypot, max, min, PI, sin } = Math;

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

/** The line right below a wide brim that's round but for a little: `far` out, where it's at that height. */
const belowBrim = (far: number, height: (x: number, z: number) => number) =>
  inkBelow(
    Array.from({ length: 64 }, (_, i) => {
      const angle = (i / 64) * PI * 2;
      const [x, z] = [sin(angle) * far, (cos(angle) * far) / 1.04];
      return new THREE.Vector3(x, height(x, z) - 0.014, z);
    }),
    0.014,
  );

/** Whose ears begin right at the edge of a hat. */
const EARED: readonly Species[] = ['cat', 'fox', 'raccoon', 'redPanda'];
/** So much further out than a plain head their roots may be, in metres, for the line there to still be below the hat's edge. */
const ROOTS = 0.028;
/** The line on the fur below the edge of a hat, which is so high up in the middle and so much higher further ahead. */
const under = (around: Field, height: number, slope: number) =>
  rim(
    around,
    keep(
      union(SKULL, keep(grow(SKULL, ROOTS), union(...EARED.map((kind) => headField(kind, true))))),
      (_, y, z) => y - height - z * slope,
    ),
    0.006,
    [-0.38, -0.08, -0.36],
    [0.38, 0.32, 0.32],
    0.0085,
  );

const COVERING: Record<Exclude<Hat, 'none' | OpenHat>, HatShape> = {
  beanie: (() => {
    const wool = cap(0.022, 0.13, 0.34);
    const edge = 0.165;
    // Ribs all the way around
    const cuff: Field = keep(
      (x, y, z) => SKULL(x, y, z) - 0.05 - sin(atan2(x, z) * 36) * 0.0035,
      (_, y, z) => abs(y - edge - z * 0.34) - 0.034,
    );
    const pompom = bobble([0, 0.405, -0.03], 0.073);
    return {
      field: union(wool, cuff, pompom),
      edge: [edge, 0.34],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptOnHead(wool), 'printed'),
        piece(sculptOnHead(cuff, 0.0105), 'dark'),
        under(cuff, edge, 0.34),
        piece(sculptOnHead(pompom, 0.0085), 'mark'),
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
    const pompom = bobble([0.315, 0.36, -0.07], 0.069);
    return {
      field: union(felt, brim, pompom),
      edge: [edge, 0.34],
      ears: UNDER_THE_EDGE,
      pieces: () => [
        piece(sculptOnHead(felt), 'plain'),
        piece(sculptOnHead(brim, 0.0115), 'mark'),
        under(brim, edge, 0.34),
        piece(sculptOnHead(pompom, 0.0085), 'mark'),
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
        belowBrim(0.448, height),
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
        belowBrim(0.468, height),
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
        const pieces = [
          piece(sculptOnHead(skin), 'printed'),
          piece(sculptOnHead(edge, 0.0105), 'dark'),
          under(edge, 0.112, 0.36),
        ];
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
        // Right below its edge all around, a little inside: from the front nothing else is behind that but the forehead
        const edge = Array.from({ length: 64 }, (_, i) => {
          const angle = (i / 64) * PI * 2;
          const [x, z] = [sin(angle), cos(angle)];
          const height = (far: number) => 0.189 + z * far * 0.16 - far ** 2 * 0.1;
          let [near, far] = [0.2, 0.6];
          for (let k = 0; k < 14; k++) {
            const middle = (near + far) / 2;
            if (top(x * middle, height(middle), z * middle) < 0) near = middle;
            else far = middle;
          }
          return new THREE.Vector3(x * near, height(near), z * near);
        });
        return [piece(sculptOnHead(top, 0.0145), 'plain'), inkBelow(edge, 0.013), ...spots];
      },
    };
  })(),
  // Its brim comes further down than others do
  bucket: bucketHat({ ...UNDER_THE_EDGE, dog: { size: 0.9, down: 0.22 }, monkey: { size: 1, down: 0.08 } }),
};

const hats = new Map<string, HatShape>();
/** A hat as it sits on an animal, and its name. */
const hatName = (hat: Hat, species: Species) => `${hat} ${fitOf(hat, species)}`;
function hatOf(hat: Exclude<Hat, 'none'>, species: Species) {
  if (!isOpen(hat)) return COVERING[hat];
  const name = hatName(hat, species);
  let shape = hats.get(name);
  if (!shape) hats.set(name, (shape = OPEN[hat](belowHat(hat, species), fitOf(hat, species))));
  return shape;
}

const LOW: Vector = [-0.32, 0.03, -0.3];
const HIGH: Vector = [0.32, 0.56, 0.32];
const sculptThing = (field: Field, cell = 0.0125, high = HIGH[1]) =>
  markLine(sculpt(field, LOW, [HIGH[0], high, HIGH[2]], cell), field, OUTLINE_WIDTH);
const ARM_LOW: Vector = [-0.14, -0.31, -0.14];
const ARM_HIGH: Vector = [0.14, 0.12, 0.14];
const sculptArm = (field: Field) => markLine(sculpt(field, ARM_LOW, ARM_HIGH, 0.0115), field, OUTLINE_WIDTH);
/** How far up behind a hem the line below it may reach, in metres. */
const HEM_COVERS = 0.004;
/**
 * The line below the hem of what stands so far off the body, or off an arm. What's sewn on there gets none along its upper edge, as
 * that's higher than the line is. Thin cloth hardly covers it, so for that `low` says how high up the hem is: from a little above it on,
 * there's none.
 */
const hem = (around: Field, by: number, low = Infinity) =>
  rim(
    (x, y, z) => around(x, y, z) - max(0, y - low - HEM_COVERS),
    keep(BODY, (_, y) => y - 0.25),
    by,
    LOW,
    HIGH,
  );
const wrist = (around: Field, by: number) =>
  rim(
    around,
    keep(ARM, (_, y) => y + 0.05),
    by,
    ARM_LOW,
    ARM_HIGH,
    0.0095,
  );

/** The spot on the front of the body, `by` metres above the fur. */
function onFront(x: number, y: number, by: number) {
  let z = 0.35;
  for (let i = 0; i < 20; i++) z -= (BODY(x, y, z) - by) * 0.8;
  return new THREE.Vector3(x, y, z);
}

/** Where clothes end at the neck, just inside the neckwear. */
const COLLAR = 0.5;

/** From 0 to 1 around a height, for a band that's a bit thicker than the cloth. */
const step = (y: number, height: number) => THREE.MathUtils.smoothstep(y, height - 0.006, height + 0.006);
/** How much lower a round neckline is, all in front. */
const dip = (z: number) => 0.022 * THREE.MathUtils.smoothstep(z, 0.02, 0.13);
/** Cut in two along a line as far below the neckline everywhere. */
function cutAtNeck(geometry: THREE.BufferGeometry, height: number) {
  const move = (shape: THREE.BufferGeometry, by: number) => {
    const at = shape.getAttribute('position');
    for (let i = 0; i < at.count; i++) at.setY(i, at.getY(i) + dip(at.getZ(i)) * by);
    return shape;
  };
  return cutAt(move(geometry, 1), height).map((half) => move(half, -1)) as ReturnType<typeof cutAt>;
}
/**
 * A top that lies so far off the body, a bit less towards the hem, with a neckband from one height on and maybe a band along the hem up
 * to another, both so much thicker.
 */
const top =
  (by: number, neck: number, neckMore: number, waist = 0, waistMore = 0): Field =>
  (x, y, z) =>
    BODY(x, y, z) -
    by +
    0.004 * THREE.MathUtils.smoothstep(-y, -0.27, -0.19) -
    neckMore * step(y + dip(z), neck) -
    waistMore * (1 - step(y, waist));
/** Where bands end, between two rows of the dots there may be. */
const [SHIRT_NECK, SHIRT_CUFF] = [0.469, -0.062];
const SHIRT_HEM = 0.185;
const SHIRT = between(top(0.01, SHIRT_NECK, 0.005), SHIRT_HEM, COLLAR, 0.012, dip);
/** Short, and a bit wider where it ends. */
const SHIRT_SLEEVE = between(
  (x, y, z) =>
    ARM(x, y, z) - 0.009 - 0.005 * THREE.MathUtils.smoothstep(-y, 0, 0.09) - 0.003 * (1 - step(y, SHIRT_CUFF)),
  -0.097,
  0.1,
);
const [SWEATER_NECK, SWEATER_WAIST, SWEATER_CUFF] = [0.464, 0.2035, -0.136];
const SWEATER = between(top(0.015, SWEATER_NECK, 0.009, SWEATER_WAIST, 0.004), 0.168, COLLAR, 0.012, dip);
const SWEATER_SLEEVE = between((x, y, z) => ARM(x, y, z) - 0.012 - 0.005 * (1 - step(y, SWEATER_CUFF)), -0.182, 0.1);
/** How far a raincoat stands off: a bit wider towards the bottom, but hardly in front, where feet come up when someone sits down. */
const wide = (y: number, z = 1) =>
  0.022 + max(0, 0.32 - y) * (0.14 - 0.115 * THREE.MathUtils.smoothstep(z, -0.02, 0.11));
/** Its neck goes on up into the head: whoever looks up would show fur above the collar otherwise. */
const [COAT_NECK, IN_HEAD] = [0.488, 0.605];
const RAINCOAT = between((x, y, z) => (BODY(x, y, z) - wide(y, z)) * 0.95, 0.125, IN_HEAD);
/** How far something is from the head above it, as that sits. */
const BELOW_HEAD: Field = (x, y, z) => SKULL(x - JOINTS.head[0], y - JOINTS.head[1], z - JOINTS.head[2]);
/** Up to where its hem surely covers it. */
const IN_HEM = 0.136;
const RAINCOAT_SLEEVE = between(grow(ARM, 0.021), -0.17, 0.1);
/** How far behind the neck the edge of its hood is, and how high up it begins at the collar and is behind the neck. */
const HOOD_BACK = 0.2;
const [HOOD_FRONT, HOOD_HIGH] = [0.503, 0.507];
/** At the wrist. */
const TURNED_UP = between(grow(ARM, 0.03), -0.18, -0.138, 0.018);
/** A trouser leg, which lies on the foot in front instead of ending in it. */
const trouserLeg = (by: number) =>
  mirrored(union(grow(SHIN, by), (x, y, z) => max(LEG(x, y, z) - by + 0.004, SHIN(x, y, z) - by - 0.024)));
/** How high its hem is: over the toes it's higher. */
const HEM = (z: number) => 0.097 + (z + hypot(z, 0.05)) * 0.15;
const LEGS = join(0.03, grow(TORSO, 0.02), trouserLeg(0.018));
const TROUSERS = keep(
  LEGS,
  (_, y, z) => HEM(z) - y,
  (_, y) => y - 0.335,
);
/** What lies over a shoulder: arms turn around the middle of theirs, so it stays the same whatever they do. */
const SHOULDERS = join(0.03, TORSO, mirrored(ball(JOINTS.leftArm, [0.062, 0.062, 0.062])));
/** How far something is from a line along some spots, which is drawn in one smooth curve right on a shape. */
function along(shape: Field, spots: Vector[]): Field {
  const line = new THREE.CatmullRomCurve3(
    spots.map((spot) => onto(shape, new THREE.Vector3(...spot), 0).at),
    false,
    'centripetal',
  )
    .getSpacedPoints(40)
    .map((at) => onto(shape, at, 0).at.toArray());
  const parts = line.slice(1).map((to, i) => stick(line[i]!, to, 0, 0));
  return (x, y, z) => {
    let nearest = Infinity;
    for (const part of parts) nearest = min(nearest, part(x, y, z));
    return nearest;
  };
}
/** The middle of a strap over the left shoulder, from the bib to the waist behind: just as wide all along, however it's bent. */
const OVER_SHOULDER = mirrored(
  along(SHOULDERS, [
    [0.08, 0.4, 0.15],
    [0.084, 0.43, 0.13],
    [0.104, 0.466, 0.09],
    [0.128, 0.485, 0],
    [0.104, 0.466, -0.09],
    [0.084, 0.43, -0.13],
    [0.078, 0.37, -0.16],
    [0.077, 0.31, -0.17],
  ]),
);
const STRAP = 0.025;
/** Within so far to both sides, below a height and above the waist, wider in a round line towards that. */
const panel = (across: number, high: number): Field =>
  cut(
    0.03,
    (x, y) => max(abs(x) - across - 0.075 * max(0, (0.372 - y) / 0.05) ** 2, 0.315 - y),
    (_, y) => high - y,
  );
/** What there is of overalls above the waist, below their straps: a bib in front and a back, each going over into the straps. */
const BIB = keep(
  grow(SHOULDERS, 0.012),
  (x, y, z) =>
    join(0.03, OVER_SHOULDER, grow(panel(0.077, z > 0 ? 0.425 : 0.415), -STRAP + 0.0015))(x, y, z) - STRAP + 0.0015,
);
const STRAPS = keep(grow(SHOULDERS, 0.0175), grow(OVER_SHOULDER, STRAP), (_, y) => 0.318 - y);
const OVERALLS = join(0.004, TROUSERS, BIB);
/** Within so far of a spot to both sides, and up and down, with round corners. */
const sewnOn =
  (x0: number, y0: number, across: number, up: number, round: number): Field =>
  (x, y) => {
    const [a, b] = [abs(abs(x) - x0) - across + round, abs(y - y0) - up + round];
    return hypot(max(a, 0), max(b, 0)) + min(0, max(a, b)) - round;
  };

const GARMENTS: Record<Exclude<Clothes, 'none'>, Garment> = {
  shirt: {
    covers: { body: SHIRT, arm: SHIRT_SLEEVE },
    body: () => {
      const [cloth, neck] = cutAtNeck(sculptThing(SHIRT), SHIRT_NECK);
      return [piece(cloth, 'printed'), piece(neck, 'mark'), hem(SHIRT, 0.005, SHIRT_HEM)];
    },
    sleeve: () => {
      const [cuff, cloth] = cutAt(sculptArm(SHIRT_SLEEVE), SHIRT_CUFF);
      return [piece(cloth, 'printed'), piece(cuff, 'mark'), wrist(SHIRT_SLEEVE, 0.005)];
    },
  },
  sweater: {
    covers: { body: SWEATER, arm: SWEATER_SLEEVE },
    body: () => {
      const [waist, rest] = cutAt(sculptThing(SWEATER), SWEATER_WAIST);
      const [cloth, neck] = cutAtNeck(rest, SWEATER_NECK);
      return [piece(cloth, 'printed'), piece(waist, 'ribbed'), piece(neck, 'ribbed'), hem(SWEATER, 0.009)];
    },
    sleeve: () => {
      const [cuff, cloth] = cutAt(sculptArm(SWEATER_SLEEVE), SWEATER_CUFF);
      return [piece(cloth, 'printed'), piece(cuff, 'ribbed'), wrist(SWEATER_SLEEVE, 0.006)];
    },
  },
  raincoat: {
    covers: { body: RAINCOAT, arm: RAINCOAT_SLEEVE },
    body: () => {
      const front: Field = (_, __, z) => 0.02 - z;
      const on = (by: number, ...only: Field[]) => sculptThing(keep(grow(RAINCOAT, by), ...only), 0.0105);
      // Folded down around the neck, up to the hood behind it, and open in front. It ends right below the head all around.
      const collar = keep(
        grow(TORSO, 0.037),
        (_, y, z) => 0.466 - z * 0.1 - y,
        (x, y, z) => 0.006 - BELOW_HEAD(x, y, z),
        (_, y) => y - 0.57,
        (_, __, z) => -0.05 - z,
        (x, y, z) => (z > 0 ? 0.004 + max(0, 0.505 - y) * 0.6 - abs(x) : -1),
      );
      // The hood, folded back: its edge is a soft roll from one shoulder to the other, right behind the collar, and a bag hangs from it
      const edge = Array.from({ length: 15 }, (_, i) => (i - 7) * 11).map((degrees): [spot: Vector, thick: number] => {
        const [aside, back] = [sin((degrees * PI) / 180), cos((degrees * PI) / 180)];
        return [
          [aside * 0.158, HOOD_FRONT + (HOOD_HIGH - HOOD_FRONT) * back, -0.012 - back * HOOD_BACK],
          0.02 + back * 0.014,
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
        // Open at the top
        ball([0, HOOD_HIGH + 0.028, -0.15], [0.13, 0.05, 0.062]),
      );
      const hood = union(roll, bag);
      // It's dark in there
      const inside = new THREE.CircleGeometry(1, 16, 0, PI)
        .rotateX(-PI / 2)
        .scale(0.158, 1, HOOD_BACK)
        .translate(0, HOOD_HIGH + 0.002, -0.012);
      const seam = [-0.042, -0.072, -0.102, -0.122].map(
        (y) => onto(bag, new THREE.Vector3(0, HOOD_HIGH + y, -0.3), 0).at,
      );
      const [below, neck] = cutAt(sculptThing(RAINCOAT, 0.0125, IN_HEAD + 0.02), COAT_NECK);
      // Not what's in its hem, which would come through that where a leg is lifted
      const cloth = cutAt(below, IN_HEM)[1];
      const seamed = between((x, y, z) => (BODY(x, y, z) - wide(y, z)) * 0.95 - 0.009, 0.115, 0.146);
      return [
        piece(cloth, 'printed'),
        piece(neck, 'dark'),
        piece(sculptThing(seamed), 'dark'),
        rim(
          union(RAINCOAT, seamed),
          keep(
            (x, y, z) => BODY(x, y, z) - wide(y, z),
            (_, y) => y - 0.2,
          ),
          -0.003,
          LOW,
          HIGH,
        ),
        piece(sculptThing(bag, 0.0145), 'printed'),
        piece(sculptThing(roll, 0.0135), 'dark'),
        piece(thinLine(inside, 1), 'own', INK),
        piece(thinLine(wire(seam, 0.0055, false, 6), 1), 'dark'),
        rim(
          hood,
          keep(RAINCOAT, (_, y) => y - HOOD_HIGH),
          0.004,
          [-0.24, 0.27, -0.28],
          [0.24, 0.54, 0.02],
          0.0125,
        ),
        piece(thinLine(sculptThing(collar, 0.006, 0.6), 1), 'dark'),
        rim(
          collar,
          keep(TORSO, (_, y) => y - 0.515),
          0.034,
          // Not behind it, where the hood is
          [LOW[0], LOW[1], -0.05],
          HIGH,
          0.0105,
        ),
        // Where it's closed, from the collar to the hem
        patch(
          on(
            0.009,
            front,
            (x) => abs(x) - 0.023,
            (_, y) => 0.122 - y,
            (_, y) => y - 0.49,
          ),
        ),
        // Two pockets, each with a flap over it
        patch(on(0.006, front, sewnOn(0.142, 0.215, 0.034, 0.034, 0.016))),
        piece(thinLine(on(0.0095, front, sewnOn(0.142, 0.245, 0.039, 0.0145, 0.01)), 1), 'printed'),
        ...[0.415, 0.335, 0.255, 0.175].flatMap((y) =>
          button(onFront(0, y, wide(y) + 0.0095), new THREE.Vector3(0, 0.1, 1).normalize(), [0.015, 0.009], 'mark'),
        ),
      ];
    },
    sleeve: () => [
      piece(sculptArm(RAINCOAT_SLEEVE), 'printed'),
      // Turned up at the wrist
      piece(sculptArm(TURNED_UP), 'dark'),
      wrist(union(RAINCOAT_SLEEVE, TURNED_UP), 0.019),
    ],
  },
  overalls: {
    covers: { body: OVERALLS },
    hasLegs: true,
    body: () => {
      const front: Field = (_, __, z) => 0.02 - z;
      const back: Field = (_, __, z) => z + 0.02;
      // In front of the belly too, so that they don't end in it, with a gap between them
      const cuffs = [
        (_: number, y: number, z: number) => abs(y - HEM(z) - 0.008) - 0.021,
        (x: number) => 0.008 - abs(x),
      ].reduce(
        (kept, only) => cut(0.02, kept, (x, y, z) => -only(x, y, z)),
        grow(join(0.06, TORSO, mirrored(SHIN)), 0.032),
      );
      /** Where the legs meet, in front and behind. */
      const seams = [1, -1].map((side) =>
        wire(
          [0.115, 0.145, 0.175, 0.205].map((y) => onto(TROUSERS, new THREE.Vector3(0, y, side * 0.2), 0).at),
          0.0055,
        ),
      );
      const waist = between(grow(TORSO, 0.027), 0.312, 0.342);
      return [
        piece(sculptThing(OVERALLS), 'printed'),
        patch(sculptThing(waist)),
        rim(
          union(OVERALLS, STRAPS, waist),
          keep(SHOULDERS, (_, y) => 0.325 - y),
          0.006,
          LOW,
          HIGH,
          0.0095,
        ),
        rim(
          union(TROUSERS, cuffs),
          keep(trouserLeg(0), (_, y) => y - 0.17),
          0.016,
          LOW,
          HIGH,
          0.0105,
        ),
        patch(sculptThing(STRAPS, 0.0095)),
        ...seams.map((seam) => patch(seam)),
        patch(sculptThing(keep(grow(TORSO, 0.018), front, sewnOn(0, 0.375, 0.038, 0.026, 0.014)), 0.0095)),
        patch(sculptThing(keep(grow(TROUSERS, 0.007), back, sewnOn(0.108, 0.245, 0.034, 0.032, 0.014)), 0.0095)),
        piece(sculptThing(cuffs, 0.0105), 'mark'),
        ...[-0.08, 0.08].flatMap((x) => {
          const { at, out } = onto(STRAPS, new THREE.Vector3(x, 0.402, 0.16), 0.002);
          return button(at, out, [0.017, 0.009], 'own', GOLD);
        }),
      ];
    },
  },
  ...laterGarments({
    SHOULDERS,
    BIB,
    STRAPS,
    trouserLeg,
    HEM,
    sewnOn,
    hem,
    wrist,
    sculptThing,
    sculptArm,
    top,
    step,
    HOOD_FRONT,
    HOOD_HIGH,
    HOOD_BACK,
  }),
};

export const hatShape = (hat: Exclude<Hat, 'none'>, species: Species) =>
  once(hatName(hat, species), () => mergeGeometries(hatOf(hat, species).pieces()));
/** The same at the level that's made, for the converter: see `level` in kit.ts. */
export const freshHat = (hat: Exclude<Hat, 'none'>, species: Species) => mergeGeometries(hatOf(hat, species).pieces());
/** The same from a few metres away, for the converter. */
export const simplerHat = (hat: Exclude<Hat, 'none'>, species: Species) => {
  const { simpler } = hatOf(hat, species);
  return simpler ? mergeGeometries(simpler()) : null;
};
export const garmentShape = (kind: Exclude<Clothes, 'none'>, isTied = false) =>
  once(`${kind} ${level()} ${isTied}`, () => {
    const { body, tied = body, bends = bendWithBody, hasLegs } = GARMENTS[kind];
    return bends(mergeGeometries((isTied ? tied : body)()), hasLegs);
  });
/** Which clothes have another shape below some neckwear, and what that's called, for the converter. */
export const BELOW_NECKWEAR: Partial<Record<Clothes, Partial<Record<Neckwear, string>>>> = {
  coat: { collar: 'coatTied', bandana: 'coatTied', scarf: 'coatTied', bow: 'coatTied' },
};
const BACKS = backsOf(SHOULDERS);
/** What's worn on the back, for the converter. */
export const backShape = (kind: BackKind) => BACKS[kind].bends(mergeGeometries(BACKS[kind].pieces()));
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
  shirt: 0.01,
  sweater: 0.016,
  raincoat: 0.024,
  overalls: 0.02,
  ...LATER_THICKNESS,
};

/** The same for the fur at the root of a tail, which comes out of them. */
export const TAIL_OUT: Record<Clothes, number> = {
  none: 0,
  shirt: 0.01,
  sweater: 0.015,
  raincoat: 0.037,
  overalls: 0.02,
  ...LATER_TAIL_OUT,
};

/**
 * How far out straps over them are, on the chest, what's on the back, where a hood or a thick collar may be, and a cape, which goes on
 * below a hood.
 */
export const BACK_OUT: Record<Clothes, [chest: number, back: number, cape: number]> = {
  none: [0, 0, 0],
  shirt: [0.011, 0.011, 0.011],
  sweater: [0.017, 0.017, 0.017],
  raincoat: [0.03, 0.075, 0.012],
  overalls: [0.024, 0.024, 0.024],
  pinafore: [0.024, 0.024, 0.024],
  hoodie: [0.025, 0.075, 0.012],
  pyjamas: [0.028, 0.03, 0.03],
  vest: [0.036, 0.036, 0.036],
  robe: [0.028, 0.035, 0.06],
  dragon: [0.025, 0.1, 0.012],
  sailor: [0.032, 0.032, 0.032],
  coat: [0.034, 0.045, 0.045],
};

/** What's closed around the neck hides the band of a bow that's so much tighter, in metres. */
const BOW_BELOW = -0.036;
/**
 * How much further out a band around the neck goes for clothes to be below it all around, up to the hood of those that have one: in
 * bits it would look torn. That of a bow goes inwards instead, below whatever is closed around the neck.
 */
type NeckOut = Record<Exclude<Neckwear, 'none'>, number>;
export const NECK_OUT: Record<Clothes | 'cape', NeckOut> = {
  none: { collar: 0, bandana: 0, scarf: 0, bow: 0 },
  shirt: { collar: 0.018, bandana: 0, scarf: 0.003, bow: BOW_BELOW },
  sweater: { collar: 0.027, bandana: 0.003, scarf: 0.006, bow: BOW_BELOW },
  raincoat: { collar: 0.042, bandana: 0.016, scarf: 0.003, bow: BOW_BELOW },
  overalls: { collar: 0.022, bandana: 0, scarf: 0, bow: 0.036 },
  pinafore: { collar: 0.024, bandana: 0, scarf: 0, bow: 0.036 },
  hoodie: { collar: 0.028, bandana: 0.01, scarf: 0.003, bow: BOW_BELOW },
  pyjamas: { collar: 0.04, bandana: 0.016, scarf: 0.024, bow: BOW_BELOW },
  vest: { collar: 0.037, bandana: 0.012, scarf: 0.016, bow: BOW_BELOW },
  robe: { collar: 0.034, bandana: 0.012, scarf: 0.012, bow: BOW_BELOW },
  dragon: { collar: 0.028, bandana: 0.01, scarf: 0.003, bow: BOW_BELOW },
  sailor: { collar: 0.026, bandana: 0.005, scarf: 0.012, bow: BOW_BELOW },
  coat: { collar: 0.034, bandana: 0.015, scarf: 0.02, bow: BOW_BELOW },
  cape: { collar: 0.031, bandana: 0, scarf: 0.006, bow: BOW_BELOW },
};

/**
 * How far clothes stand off to the side where an arm hangs down, and a sleeve off the arm on its inside: that much further out
 * a hanging arm needs to be for not sinking into them.
 */
export const BESIDE_ARM: Record<Clothes, { body: number; sleeve: number }> = {
  none: { body: 0, sleeve: 0 },
  shirt: { body: 0.011, sleeve: 0.0175 },
  sweater: { body: 0.0165, sleeve: 0.018 },
  raincoat: { body: 0.047, sleeve: 0.03 },
  overalls: { body: 0.0215, sleeve: 0 },
  ...LATER_BESIDE_ARM,
};

/** What there is to do to have all hats and clothes ready. */
export const wardrobeTasks = () => [
  ...(Object.keys(COVERING) as (keyof typeof COVERING)[]).map((hat) => () => hatShape(hat, 'cat')),
  ...OPEN_HATS.flatMap((hat) =>
    (['cat', 'sheep', 'bunny', 'dog'] as const).map((species) => () => hatShape(hat, species)),
  ),
  ...(Object.keys(GARMENTS) as Exclude<Clothes, 'none'>[]).flatMap((kind) => [
    () => garmentShape(kind),
    () => sleeveShape(kind),
  ]),
];
