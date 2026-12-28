import * as THREE from 'three';

import type { FaceWear, Species } from '@campfire/shared';

import { inkBothSides } from '../bands';
import { ball, cut, join, mirrored, sculpt, stick, wedge, type Field } from '../sculpt';
import { CREAM, INK, onto, piece, rim, thinLine } from '../sewing';
import { OUTLINE_WIDTH } from '../toon';
import {
  abs,
  around,
  band,
  DEGREE,
  groundOf,
  hypot,
  level,
  lineOn,
  markLine,
  max,
  min,
  onSides,
  onSpot,
  pipe,
  sheet,
  traced,
  TURN,
  type Flat,
} from './kit';

/** Things for the face, made for each animal on its real head. */
const at = <T>(of: readonly [T, T, T]) => of[level()]!;
/** Where a strap goes on the side of a head: below ears, but over a monkey's and between an axolotl's gills. */
const SIDE: Partial<Record<Species, number>> = { monkey: 0.17, axolotl: 0.079, sheep: -0.036, deer: 0.03 };
const sideOf = (species: Species) => SIDE[species] ?? 0.012;
/** From one side of the face around the back of the head to the other, by degrees and heights. */
function strapSpots(species: Species, [from, high]: Flat, [to, high2]: Flat, back = 0.03): Flat[] {
  const side = sideOf(species);
  const beside = (sign: number, end: Flat): Flat[] =>
    species === 'monkey'
      ? [
          [sign * 72, (end[1] + side) / 2 + 0.03],
          [sign * 84, side],
          [sign * 101, side],
          [sign * 126, 0.105],
        ]
      : [
          [sign * 80, side],
          [sign * 100, side],
        ];
  const right = beside(-1, [to, high2])
    .map(([a, y]): Flat => [a + 360, y])
    .reverse();
  return [[from, high], ...beside(1, [from, high]), [180, back], ...right, [to + 360, high2]];
}
const onHeadAt = (ground: Field, spots: readonly Flat[]) => spots.map(([a, y]) => around(ground, a, y));
/** What tests ask about: every strap with what it lies on, and where its ends have to be. */
export const straps: {
  kind: string;
  species: Species;
  shape: THREE.BufferGeometry;
  thick: number;
  /** What it's laid on if that isn't the plain head, and how far it goes into it. */
  ground?: Field;
  sink?: number;
  /** Where it has to be held. */
  ends: THREE.Vector3[];
}[] = [];
function strap(kind: string, species: Species, spots: Flat[], half: number, thick = 0.009, isClosed = false) {
  const ground = groundOf(species);
  const on = onHeadAt(ground, spots);
  const shape = band(ground, on, { half, thick, isClosed });
  straps.push({ kind, species, shape: shape.clone(), thick, ends: isClosed ? [] : [on[0]!, on.at(-1)!] });
  return shape;
}
/** Seen flat from outside, its own line would only be there in bits, which go on in this one. From far away there's no room for both. */
const strapInk = (species: Species, spots: Flat[], half: number, isClosed = false) =>
  level() < 2
    ? inkBothSides(
        groundOf(species),
        lineOn(groundOf(species), onHeadAt(groundOf(species), spots), isClosed),
        half,
        isClosed,
      )
    : [];
/** Where an eye is, around the head in metres, and high. */
const [EYE_X, EYE_Y] = [30 * DEGREE, -0.042];
const oval = (x: number, y: number, a: number, b: number) => (hypot(x / a, y / b) - 1) * min(a, b);
const box = (x: number, y: number, a: number, b: number, round: number) => {
  const [p, q] = [abs(x) - a + round, abs(y) - b + round];
  return hypot(max(p, 0), max(q, 0)) + min(0, max(p, q)) - round;
};
type Flatten = (x: number, y: number) => number;
const melt = (by: number, ...fields: Flatten[]): Flatten => {
  const one = join(by, ...fields);
  return (x, y) => one(x, y, 0);
};
const without = (by: number, field: Flatten, away: Flatten): Flatten => {
  const one = cut(by, field, away);
  return (x, y) => one(x, y, 0);
};
/** A thin line drawn on something that lies `by` above the ground, thinner towards its ends as a brush makes it. */
function drawn(place: (x: number, y: number, by: number) => THREE.Vector3, spots: Flat[], by: number, thick: number) {
  const curve = new THREE.CatmullRomCurve3(spots.map(([x, y]) => place(x, y, by)));
  const [steps, sides] = [at([8, 4, 2]), at([5, 4, 3])];
  const tube = new THREE.TubeGeometry(curve, steps, thick, sides);
  const position = tube.getAttribute('position');
  for (let i = 0; i <= steps; i++) {
    const middle = curve.getPointAt(i / steps);
    const share = 0.12 + 0.88 * Math.sqrt(max(0, 1 - ((2 * i) / steps - 1) ** 4));
    for (let k = 0; k <= sides; k++) {
      const n = i * (sides + 1) + k;
      const spot = new THREE.Vector3().fromBufferAttribute(position, n).sub(middle).multiplyScalar(share).add(middle);
      position.setXYZ(n, spot.x, spot.y, spot.z);
    }
  }
  return thinLine(tube, 1);
}
/** A shape made upright at a spot, which z goes out of, turned by so many radians. */
function seat(ground: Field, [a, y]: Flat, away: number, turn: number, faces?: THREE.Vector3) {
  const spot = around(ground, a, y);
  const { out: way } = onto(ground, spot, 0);
  const out = faces ? faces.clone().normalize() : way;
  const foot = spot.clone().addScaledVector(way, away);
  const across = new THREE.Vector3(0, 1, 0).cross(out).normalize().applyAxisAngle(out, turn);
  const matrix = new THREE.Matrix4().makeBasis(across, out.clone().cross(across), out).setPosition(foot);
  return {
    put: (shape: THREE.BufferGeometry) => shape.applyMatrix4(matrix),
    spot: (x: number, y2: number, z: number) => new THREE.Vector3(x, y2, z).applyMatrix4(matrix),
  };
}

export const FACES: Record<Exclude<FaceWear, 'none'>, (species: Species) => THREE.BufferGeometry[]> = {
  // Pushed up on the forehead
  sleepmask: (species) => {
    const place = onSides(groundOf(species));
    const middle = species === 'sheep' ? 0.128 : 0.137;
    const shape = traced(
      without(
        0.03,
        (x, y) => box(x, y, 0.232, 0.056 - max(0, abs(x) - 0.12) * 0.1, 0.05),
        (x, y) => hypot(x, y + 0.098) - 0.055,
      ),
      [0, 0.01],
    );
    const lifted = (x: number, y: number, by: number) => place(x, y + middle, by);
    const lids = [-1, 1].flatMap((side) => {
      const lid = (t: number): Flat => [side * 0.115 + t * 0.045, 0.012 - (1 - t * t) * 0.024];
      return [
        drawn(lifted, [-1, -0.5, 0, 0.5, 1].map(lid), 0.0215, 0.0055),
        ...[-0.8, 0, 0.8].map((t) =>
          drawn(lifted, [lid(t), [lid(t)[0] + t * 0.011, lid(t)[1] - 0.017]], 0.0215, 0.0045),
        ),
      ];
    });
    return [
      piece(sheet({ place: lifted, outline: shape, thick: 0.021, round: 0.012 }), 'plain'),
      piece(
        strap('sleepmask', species, strapSpots(species, [38, middle - 0.004], [-38, middle - 0.004]), 0.0145),
        'dark',
      ),
      ...strapInk(species, strapSpots(species, [38, middle - 0.004], [-38, middle - 0.004]), 0.0145),
      ...(level() === 2 ? [] : lids.map((one) => piece(one, 'own', CREAM))),
    ];
  },
  // A festival mask, worn on the side of the head
  foxmask: (species) => {
    const ground = groundOf(species);
    const isWoolly = species === 'sheep';
    const held = seat(ground, [36, isWoolly ? 0.178 : 0.172], 0.024, -0.28, new THREE.Vector3(0.42, 0.3, 0.86));
    const face = join(0.03, ball([0, 0.005, 0], [0.105, 0.088, 0.045]), ball([0, -0.05, 0.012], [0.052, 0.05, 0.045]));
    const nose = join(0.02, stick([0, -0.035, 0.03], [0, -0.052, 0.066], 0.03, 0.016));
    const ears = mirrored(
      wedge(
        [
          [0.028, 0.068, 0],
          [0.092, 0.05, 0],
          [0.076, 0.142, 0.004],
        ],
        0.012,
        0.012,
        0.004,
      ),
    );
    const whole = join(0.018, face, nose, ears);
    const red = '#d8433c';
    const inEars = mirrored(
      wedge(
        [
          [0.045, 0.076, 0.012],
          [0.078, 0.067, 0.012],
          [0.07, 0.115, 0.013],
        ],
        0.005,
        0.01,
        0.004,
      ),
    );
    const make = (field: Field, cell = 0.0095) =>
      held.put(markLine(sculpt(field, [-0.14, -0.13, -0.07], [0.14, 0.17, 0.11], cell), field, OUTLINE_WIDTH));
    const on = (x: number, y: number, by = 0.001) => {
      const { at: spot } = onto(whole, new THREE.Vector3(x, y, 0.09), by);
      return held.spot(spot.x, spot.y, spot.z);
    };
    const line = (spots: Flat[], thick: number) => drawn(on, spots, 0.0025, thick);
    const knot = held.spot(0.098, 0.004, 0.004);
    const tails = [
      [0.03, 0.02],
      [0.055, 0.05],
    ].map(([x, z]) => [
      knot,
      knot.clone().add(new THREE.Vector3(x!, -0.045, z! * 0.4)),
      knot.clone().add(new THREE.Vector3(x! * 0.9, -0.105, z! * 0.5)),
    ]);
    const loop: Flat[] = [
      [36, 0.175],
      [0, 0.18],
      [-38, 0.135],
      ...strapSpots(species, [36, 0.175], [-38, 0.135])
        .slice(1, -1)
        .reverse()
        .map(([a, y]): Flat => [a - 360, y]),
    ];
    return [
      piece(make(whole), 'own', '#fff8ec'),
      // Its chin and one cheek lie on the head
      held.put(
        rim(
          whole,
          (x, y, z) => {
            const spot = held.spot(x, y, z);
            return ground(spot.x, spot.y, spot.z);
          },
          0.004,
          [-0.14, -0.13, -0.08],
          [0.14, 0.17, 0.11],
          0.0105,
        ),
      ),
      piece(thinLine(make(inEars, 0.0065), 1), 'own', red),
      ...[-1, 1].flatMap((side) => [
        piece(
          line(
            [
              [side * 0.022, 0],
              [side * 0.043, 0.008],
              [side * 0.066, 0.026],
            ],
            0.0075,
          ),
          'own',
          INK,
        ),
        piece(
          line(
            [
              [side * 0.05, -0.03],
              [side * 0.07, -0.022],
              [side * 0.088, -0.006],
            ],
            0.0055,
          ),
          'own',
          red,
        ),
        piece(
          line(
            [
              [side * 0.044, -0.047],
              [side * 0.062, -0.043],
              [side * 0.078, -0.032],
            ],
            0.005,
          ),
          'own',
          red,
        ),
      ]),
      piece(
        line(
          [
            [0, 0.075],
            [0, 0.055],
            [0, 0.035],
          ],
          0.0085,
        ),
        'own',
        red,
      ),
      piece(thinLine(held.put(new THREE.SphereGeometry(0.0125, 10, 8).translate(0, -0.05, 0.082)), 1), 'own', INK),
      piece(strap('foxmask', species, loop, 0.0085, 0.008, true), 'plain'),
      ...strapInk(species, loop, 0.0085, true),
      ...tails.map((one) => piece(pipe(one, 0.0068, at([5, 3, 2]), at([6, 5, 4])), 'plain')),
      piece(new THREE.SphereGeometry(0.0125, 8, 6).translate(knot.x, knot.y, knot.z), 'plain'),
    ];
  },
  eyepatch: (species) => {
    const ground = groundOf(species);
    const place = onSides(ground);
    const shape = traced(
      (x, y) => max(oval(x - EYE_X, y - EYE_Y + 0.004, 0.078, y > EYE_Y ? 0.074 : 0.088), y - 0.03),
      [EYE_X, EYE_Y],
    );
    const side = sideOf(species);
    const isMonkey = species === 'monkey';
    const loop: Flat[] = [
      [30, 0.0],
      [0, 0.047],
      [-32, 0.062],
      ...(isMonkey
        ? strapSpots(species, [30, 0], [-32, 0.062])
            .slice(1, -1)
            .reverse()
            .map(([a, y]): Flat => [a - 360, y])
        : ([
            [-80, max(side, 0.02)],
            [-100, side],
            [-180, 0.03],
            [-260, side],
            [-280, side],
          ] as Flat[])),
    ];
    return [
      piece(
        sheet({
          place,
          outline: shape,
          thick: 0.02,
          round: 0.012,
          more: (x, y) => 0.008 * max(0, 1 - hypot((x - EYE_X) / 0.07, (y - EYE_Y) / 0.07)),
        }),
        'plain',
      ),
      piece(strap('eyepatch', species, loop, 0.0115, 0.009, true), 'dark'),
      ...strapInk(species, loop, 0.0115, true),
    ];
  },
  snorkel: (species) => {
    const ground = groundOf(species);
    const place = onSides(ground);
    // Over the bridge of the nose, and around both eyes
    const shape = without(
      0.05,
      (x, y) => box(x, y + 0.036, 0.275, 0.108, 0.09),
      (x, y) => hypot(x, y + 0.165) - 0.118,
    );
    const edge = 0.026;
    const wide = strapSpots(species, [51, -0.03], [-51, -0.03], 0.0);
    // Along the cheek, and up in front of the ear
    const beside = (a: number, y: number, by = 0.026) => {
      const foot = onto(ground, around(ground, a, y), 0);
      return foot.at.addScaledVector(foot.out, by);
    };
    const clip = beside(66, -0.012, 0.03);
    const up = (y: number) => new THREE.Vector3(clip.x + 0.012 + y * 0.03, clip.y + y, clip.z - y * 0.12);
    const tube = [
      beside(16, -0.176, 0.03),
      beside(32, -0.183, 0.032),
      beside(50, -0.15, 0.03),
      beside(62, -0.085, 0.03),
      clip,
      up(0.1),
      up(0.22),
      up(0.36),
    ];
    const curve = new THREE.CatmullRomCurve3(tube, false, 'centripetal');
    const round = (path: THREE.Vector3[], steps: readonly [number, number, number], thick: number) =>
      pipe(path, thick, at(steps), at([9, 6, 4]));
    const end = up(0.36);
    const tip = [up(0.275), up(0.32), end];
    const mouth = [beside(8, -0.166, 0.026), beside(14, -0.174, 0.029), beside(21, -0.179, 0.031)];
    return [
      piece(
        sheet({
          place,
          outline: traced(shape, [0, 0.02]),
          holes: [traced((x, y) => shape(x, y) + edge, [0, 0.02])],
          thick: 0.03,
          round: 0.0085,
        }),
        'plain',
      ),
      piece(strap('snorkel', species, wide, 0.0185, 0.0105), 'dark'),
      ...strapInk(species, wide, 0.0185),
      piece(round(tube, [34, 15, 8], 0.0195), 'plain'),
      piece(round(tip, [4, 3, 2], 0.0245), 'own', '#f2784b'),
      ...(level() === 2 ? [] : [piece(round(mouth, [4, 3, 2], 0.0235), 'dark')]),
      // What holds the tube on the strap
      piece(round([curve.getPoint(0.56), curve.getPoint(0.6), curve.getPoint(0.635)], [3, 2, 1], 0.0255), 'dark'),
    ];
  },
  plaster: (species) => {
    const ground = groundOf(species);
    const place = onSpot(ground, around(ground, 34, 0.108), 0.45);
    const shape = traced((x, y) => box(x, y, 0.074, 0.028, 0.0275), [0, 0], at([0.011, 0.018, 0.03]));
    const pad = traced((x, y) => box(x, y, 0.026, 0.02, 0.008), [0, 0], at([0.01, 0.016, 0.02]));
    const holes = [-0.056, -0.042, 0.042, 0.056].flatMap((x) =>
      [-0.009, 0.009].map((y) => {
        const spot = place(x, y, 0.012);
        return piece(thinLine(new THREE.SphereGeometry(0.0036, 6, 4).translate(spot.x, spot.y, spot.z), 1), 'dark');
      }),
    );
    return [
      piece(sheet({ place, outline: shape, thick: 0.012 }), 'plain'),
      piece(thinLine(sheet({ place, outline: pad, thick: 0.0155, round: 0.005 }), 1), 'own', CREAM),
      ...holes,
    ];
  },
  blossom: (species) => {
    const ground = groundOf(species);
    const isAside = !['cat', 'fox', 'bunny', 'bear', 'redPanda', 'raccoon', 'mouse'].includes(species);
    const held = seat(ground, isAside ? [48, 0.15] : [47, 0.12], 0.016, 0);
    const petals = Array.from({ length: 5 }, (_, i) => (i / 5) * TURN + 0.2);
    // Their tips bend back to the fur
    const petal = (a: number) => {
      const shape = new THREE.SphereGeometry(1, at([14, 10, 7]), at([10, 6, 4]))
        .scale(0.049, 0.056, 0.0155)
        .rotateX(0.24)
        .translate(0, 0.056, 0.004);
      return piece(held.put(shape.rotateZ(a)), 'plain');
    };
    return [
      ...petals.map(petal),
      ...petals.map((a) =>
        piece(
          thinLine(
            held.put(
              new THREE.SphereGeometry(1, 6, 4)
                .scale(0.0065, 0.024, 0.006)
                .rotateX(0.24)
                .translate(0, 0.036, 0.017)
                .rotateZ(a),
            ),
            1,
          ),
          'dark',
        ),
      ),
      ...[2.0, 2.75].map((a) =>
        piece(
          held.put(
            new THREE.SphereGeometry(1, at([10, 8, 6]), at([8, 5, 3]))
              .scale(0.027, 0.052, 0.01)
              .rotateX(0.22)
              .translate(0, 0.116, -0.007)
              .rotateZ(a),
          ),
          'own',
          '#6f9c4e',
        ),
      ),
      piece(thinLine(held.put(new THREE.SphereGeometry(0.0205, 10, 7).translate(0, 0, 0.018)), 0.7), 'own', '#f5bd3d'),
    ];
  },
  bandit: (species) => {
    const ground = groundOf(species);
    const place = onSides(ground);
    const half: Flatten = (x, y) => oval(abs(x) - 0.158, y - EYE_Y + 0.0 - max(0, abs(x) - 0.17) * 0.42, 0.15, 0.106);
    const shape = without(
      0.04,
      melt(0.07, half, (x, y) => box(x, y - 0.0, 0.1, 0.045, 0.03)),
      (x, y) => hypot(x, y + 0.142) - 0.104,
    );
    const hole = (side: number) =>
      traced((x, y) => oval(x - side * EYE_X, y - EYE_Y, 0.054, 0.064), [side * EYE_X, EYE_Y]);
    const knot = around(ground, 180, 0.03, 0.012);
    const ends = [1, -1].map((side) =>
      [
        [0.006, 0, 0],
        [0.045, -0.02, -0.018],
        [0.062, -0.075, -0.012],
      ].map(([x, y, z]) => new THREE.Vector3(knot.x + side * x!, knot.y + y!, knot.z + z!)),
    );
    return [
      piece(
        sheet({
          place,
          outline: traced(shape, [0, 0.005]),
          holes: [hole(1), hole(-1)],
          // Rough heads would come through it
          thick: at([0.0145, 0.017, 0.026]),
          round: 0.006,
          under: 0.007,
        }),
        'plain',
      ),
      piece(strap('bandit', species, strapSpots(species, [47, -0.012], [-47, -0.012]), 0.015), 'plain'),
      ...strapInk(species, strapSpots(species, [47, -0.012], [-47, -0.012]), 0.015),
      ...ends.map((one) => piece(pipe(one, 0.0115, at([6, 4, 2]), at([7, 5, 4])), 'plain')),
      piece(new THREE.SphereGeometry(0.02, 10, 8).translate(knot.x, knot.y, knot.z), 'plain'),
    ];
  },
};
