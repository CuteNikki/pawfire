import * as THREE from 'three';

import { band, FOOT, inkAlong, inkBeside, lineOn } from './bands';
import { onHead, SKULL, type Fit, type OpenHat } from './cat-shapes';
import { LIGHT_HATS } from './drafts/hats';
import { ball, join, markLine, sculpt, stick, type Field } from './sculpt';
import {
  bobble,
  dot,
  grow,
  keep,
  onto,
  patch,
  piece,
  rim,
  Seat,
  spikes,
  thinLine,
  towards,
  union,
  wire,
} from './sewing';
import { OUTLINE_WIDTH } from './toon';
import type { HatShape } from './wardrobe';

const { abs, atan2, cos, hypot, max, min, PI, sin } = Math;
const TURN = PI * 2;
const LEAVES = ['#6f9c4e', '#86b35c'] as const;

/**
 * On top of a head, between its ears: further ahead a head goes down steeply, and a hat there looks like falling off.
 * Wool is uneven, so it lies on the highest of what's below it.
 */
const seat = (below: Field, fit: Fit) => {
  // Between ears, and not on them
  const head = fit === 'wool' ? below : SKULL;
  const at = onHead(towards(0, 86), head);
  for (let around = 0; around < 360; around += 45) at.y = max(at.y, onHead(towards(around, 74), head).y);
  return new Seat(at, 0.06);
};

/**
 * Where what stands on top of a head meets it: `spot` is one of its sides at a height there, and `top` how high that side goes. There's
 * nothing where an ear is around all of it.
 */
function footOf(place: Seat, head: Field, spot: (y: number) => THREE.Vector3, top: number) {
  const isIn = (y: number) => {
    const at = place.place(spot(y));
    return head(at.x, at.y, at.z) < 0;
  };
  if (isIn(top)) return undefined;
  let [low, high] = [-0.25, top];
  for (let k = 0; k < 14; k++) {
    const middle = (low + high) / 2;
    if (isIn(middle)) low = middle;
    else high = middle;
  }
  return spot(high);
}
/** The line around the foot of what's on top of a head: `far` is how far out its side is there, by the angle and the height. */
function lineAround(
  place: Seat,
  head: Field,
  far: (angle: number, y: number) => number,
  top: (angle: number) => number,
) {
  const steps = 64;
  const feet = Array.from({ length: steps }, (_, i) => {
    const angle = (i / steps) * TURN;
    const side = (y: number) => new THREE.Vector3(sin(angle), 0, cos(angle)).multiplyScalar(far(angle, y)).setY(y);
    const foot = footOf(place, head, side, top(angle));
    return foot && place.place(foot);
  });
  return inkAlong(head, feet, (_, i) => new THREE.Vector3(sin((i / steps) * TURN), 0, cos((i / steps) * TURN)));
}

/** Where a bow is on a head, in degrees around and up, and how much it's tilted. */
const BESIDE_AN_EAR = [44, 48, -0.25] as const;
const BOW_AT: Partial<Record<Fit, readonly [around: number, up: number, tilt: number]>> = {
  // Wet ears hang lower: theirs would come through it
  cat: [40, 47, -0.25],
  fox: [42, 46, -0.25],
  bunny: [46, 60, -0.25],
  aside: [56, 52, -0.25],
  wool: [52, 52, -0.25],
};

/** How high above the fur the middle of a bow is, in metres. */
const LIFTED = 0.028;

/** Hats that leave the top of a head free. They lie on whatever is there: a bare skull, or wool. */
export const OPEN: Record<OpenHat, (head: Field, fit: Fit) => HatShape> = {
  ...LIGHT_HATS,
  flowers: (head, fit) => {
    /** The wreath lies in front of the ears, and behind them. Those on top of a head are inside of it: it goes around below them. */
    const isBelow = fit !== 'usual' && fit !== 'wool';
    const wreath = (around: number) => {
      const aside = abs(((around + 180) % 360) - 180);
      const lower = isBelow ? 21 * Math.exp(-(((aside - 90) / 27) ** 4)) : 0;
      const out = towards(around, 46 - (12 * (isBelow ? aside : abs(around))) / 180 - lower);
      return { out, at: onHead(out, head) };
    };
    const spots = [-62, -37, -13, 12, 36, 61, 118, 149, 180, 211, 242].map(wreath);
    /** What the flowers are on, in so many steps, with so many sides. */
    const vine = (steps: number, sides: number) => {
      const line = new THREE.CatmullRomCurve3(
        Array.from({ length: 24 }, (_, i) => {
          const { at, out } = wreath((i / 24) * 360 - 180);
          return at.addScaledVector(out, 0.008);
        }),
        true,
      );
      return piece(thinLine(new THREE.TubeGeometry(line, steps, 0.014, sides, true)), 'own', LEAVES[0]);
    };
    /** Puts a part of a flower where that is, facing away from the head. */
    const placed = (at: THREE.Vector3, out: THREE.Vector3, i: number) => {
      const size = [1.12, 0.84, 1, 0.9][i % 4] ?? 1;
      const facing = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), out);
      const { x, y, z } = at.clone().addScaledVector(out, 0.022);
      return (shape: THREE.BufferGeometry) =>
        thinLine(shape.scale(size, size, size).applyQuaternion(facing).translate(x, y, z), 0.35);
    };
    const leaves = (around: number, up: number, i: number, place: ReturnType<typeof placed>) =>
      [-1, 1].map((side) => {
        const leaf = new THREE.SphereGeometry(1, around, up).scale(0.014, 0.034, 0.007).translate(0, 0.06, -0.012);
        return piece(place(leaf.rotateZ(side * 1.35 + i * 0.4)), 'own', LEAVES[i % 2 ? 1 : 0]);
      });
    return {
      field: (x, y, z) => min(...spots.map(({ at }) => hypot(x - at.x, y - at.y, z - at.z) - 0.05)),
      pieces: () => [
        vine(66, 6),
        ...spots.flatMap(({ at, out }, i) => {
          const place = placed(at, out, i);
          const petals = [0, 1, 2, 3, 4].map((petal) => {
            const shape = new THREE.SphereGeometry(1, 8, 5).scale(0.024, 0.03, 0.011).translate(0, 0.031, 0);
            return piece(place(shape.rotateZ((petal / 5) * TURN + i)), i % 2 ? 'mark' : 'plain');
          });
          const middle = new THREE.SphereGeometry(0.017, 8, 5).translate(0, 0, 0.007);
          return [...petals, piece(place(middle), 'own', '#f5bd3d'), ...leaves(6, 4, i, place)];
        }),
      ],
      simpler: () => [
        vine(33, 4),
        ...spots.flatMap(({ at, out }, i) => {
          const place = placed(at, out, i);
          // All petals at once: flat, with five notches
          const petals = new THREE.SphereGeometry(1, 15, 2).rotateX(PI / 2);
          const position = petals.getAttribute('position');
          for (let k = 0; k < position.count; k++) {
            const [x, y] = [position.getX(k), position.getY(k)];
            const far = 0.033 + 0.028 * min(1, 1.35 * (1 - spikes(atan2(x, y) + TURN / 10, 5)));
            position.setXYZ(k, x * far, y * far, position.getZ(k) * 0.011);
            // Lit like what faces ahead, as petals are
            if (hypot(x, y) > 0.5) petals.getAttribute('normal').setXYZ(k, x * 0.6, y * 0.6, 0.8);
          }
          const middle = new THREE.SphereGeometry(0.017, 5, 3).translate(0, 0, 0.007);
          return [
            piece(place(petals.rotateZ(i)), i % 2 ? 'mark' : 'plain'),
            piece(place(middle), 'own', '#f5bd3d'),
            ...leaves(4, 2, i, place),
          ];
        }),
      ],
    };
  },
  party: (head, fit) => {
    const place = seat(head, fit);
    const [foot, tip, low, high] = [0.096, 0.014, -0.03, 0.235];
    /** How wide it is that high up. */
    const wide = (y: number) => foot + ((tip - foot) * (y - low)) / (high - low);
    const cone = keep(stick([0, low, 0], [0, high, 0], foot, tip), (_, y) => -0.004 - y);
    // Folded paper around its foot
    const ruffle: Field = (x, y, z) => {
      const wave = sin(atan2(x, z) * 11);
      return (hypot(hypot(x, z) - 0.092 - wave * 0.005, (y - 0.004) * 0.9) - 0.02) * 0.8;
    };
    const pompom = bobble([0, high + 0.012, 0], 0.044);
    const rows = [
      [0.062, 0, 0.0165],
      [0.122, 0.5, 0.0145],
      [0.176, 0, 0.0115],
    ] as const;
    return {
      field: place.placed(join(0.01, cone, pompom)),
      pieces: () => [
        piece(place.sculpt(cone, [-0.13, -0.05, -0.13], [0.13, 0.27, 0.13], 0.011), 'plain'),
        piece(thinLine(place.sculpt(ruffle, [-0.14, -0.05, -0.14], [0.14, 0.05, 0.14], 0.0095), 0.35), 'mark'),
        lineAround(
          place,
          head,
          (angle) => 0.107 + sin(angle * 11) * 0.005,
          () => 0.02,
        ),
        piece(place.sculpt(pompom, [-0.08, 0.17, -0.08], [0.08, 0.33, 0.08], 0.0075), 'mark'),
        ...rows.flatMap(([y, by, size]) =>
          [0, 1, 2, 3].map((i) => {
            const angle = ((i + by) / 4) * TURN;
            const out = new THREE.Vector3(sin(angle), (foot - tip) / (high - low), cos(angle)).normalize();
            const at = new THREE.Vector3(sin(angle) * wide(y), y, cos(angle) * wide(y));
            return piece(thinLine(place.place(dot(at, out, [size, 0.005])), 1), 'mark');
          }),
        ),
      ],
    };
  },
  crown: (head, fit) => {
    const place = seat(head, fit);
    const wide = (y: number) => 0.112 + y * 0.16;
    /** A band with five points. */
    const gold: Field = keep(
      (x, y, z) => (abs(hypot(x, z) - wide(y)) - 0.009) * 0.95,
      (x, y, z) => (y - 0.05 - spikes(atan2(x, z), 5) * 0.062) * 0.7,
      // Its foot is deep in the fur all around, or there would be bits of a line where it isn't
      (_, y) => -0.07 - y,
    );
    const around = (i: number, y: number, by = 0) => {
      const angle = ((i + by) / 5) * TURN;
      return [new THREE.Vector3(sin(angle), 0, cos(angle)), wide(y), y] as const;
    };
    return {
      field: place.placed((x, y, z) => max(hypot(x, z) - 0.12, y - 0.1, -y - 0.04)),
      pieces: () => [
        piece(thinLine(place.sculpt(gold, [-0.16, -0.09, -0.16], [0.16, 0.13, 0.16], 0.0085), 0.6), 'plain'),
        lineAround(
          place,
          head,
          (_, y) => wide(y) + 0.014,
          (angle) => 0.05 + spikes(angle, 5) * 0.062,
        ),
        // Down into the fur, or there would be a second edge above that line
        patch(
          place.sculpt(
            keep(grow(gold, 0.006), (_, y) => abs(y + 0.0315) - 0.0385),
            [-0.16, -0.09, -0.16],
            [0.16, 0.03, 0.16],
            0.009,
          ),
        ),
        ...[0, 1, 2, 3, 4].flatMap((i) => {
          const [out, far, y] = around(i, 0.115);
          const [side, near, low] = around(i, 0.034);
          return [
            piece(
              thinLine(
                place.place(new THREE.SphereGeometry(0.0165, 12, 8).translate(out.x * far, y, out.z * far)),
                0.4,
              ),
              'plain',
            ),
            piece(
              place.place(
                dot(
                  side
                    .clone()
                    .multiplyScalar(near + 0.008)
                    .setY(low),
                  side,
                  [0.0155, 0.009],
                ),
              ),
              'mark',
            ),
          ];
        }),
      ],
    };
  },
  antennae: (fur, fit) => {
    /** Wool is uneven, and a band goes straight over that: as far out as the highest of it nearby. */
    const reaches = Array.from({ length: 73 }, (_, i) => {
      const angle = ((i * 5 - 180) * PI) / 180;
      return fit === 'wool' ? onHead(new THREE.Vector3(sin(angle), cos(angle), 0.32).normalize(), fur).length() : 0;
    });
    const nearby = (i: number) => [-2, -1, 0, 1, 2].map((by) => reaches[(i + by + 72) % 72]!);
    const highest = reaches.map((_, i) => max(...nearby(i)));
    const even = highest.map(
      (_, i) => [-2, -1, 0, 1, 2].reduce((sum, by) => sum + highest[(i + by + 72) % 72]!, 0) / 5,
    );
    const head: Field =
      fit === 'wool'
        ? (x, y, z) => {
            const at = ((atan2(x, y) * 180) / PI + 180) / 5;
            const [before, share] = [Math.floor(at), at % 1];
            return (hypot(x, y, z) - even[before]! * (1 - share) - even[(before + 1) % 72]! * share) * 0.9;
          }
        : fur;
    /** From one side to the other in front of the ears. */
    const over = (aside: number) => {
      const angle = (aside * PI) / 180;
      return onHead(new THREE.Vector3(sin(angle), cos(angle), 0.32).normalize(), head);
    };
    const [half, thick] = [0.0165, 0.017];
    const spots = [-92, -76, -57, -38, -19, 0, 19, 38, 57, 76, 92].map(over);
    const stalks = [-1, 1].map((side) => {
      const at = over(side * 24);
      const bend = (x: number, y: number, z: number) => at.clone().add(new THREE.Vector3(x * side, y, z));
      return [bend(0, -0.01, 0), bend(0.012, 0.055, 0.008), bend(0.035, 0.1, 0.02), bend(0.07, 0.13, 0.034)];
    });
    const ends = stalks.map((stalk) => stalk.at(-1) as THREE.Vector3);
    return {
      field: (x, y, z) => min(...ends.map((at) => hypot(x - at.x, y - at.y, z - at.z) - 0.04)),
      pieces: () => {
        const line = lineOn(head, spots, false);
        return [
          piece(band(head, spots, { half, thick, line: FOOT }), 'plain'),
          ...[1, -1].map((ahead) => inkBeside(head, line, half, new THREE.Vector3(0, 0, ahead), 0.0115)),
          // Its ends hold on to the head with something round
          ...[spots[0]!, spots.at(-1)!].map((end) => {
            const { at, out } = onto(head, end, 0);
            return piece(dot(at, out, [0.031, 0.021]), 'plain');
          }),
          ...stalks.map((stalk) => piece(wire(stalk, 0.0105), 'plain')),
          ...ends.map(({ x, y, z }) => piece(new THREE.SphereGeometry(0.04, 18, 12).translate(x, y, z), 'mark')),
        ];
      },
    };
  },
  sprout: (head, fit) => {
    const place = seat(head, fit);
    const stem = [
      [0, -0.02, 0],
      [0.004, 0.04, 0.002],
      [0, 0.122, 0.006],
    ].map(([x, y, z]) => new THREE.Vector3(x, y, z));
    /** Two leaves that bend down a little, one bigger than the other. */
    const leaves = (
      [
        [1, 1.1],
        [-1, 0.9],
      ] as const
    ).map(([side, size]): Field => {
      const long = 0.066 * size;
      return (x, y, z) => {
        const along = x * side - long;
        const share = min(1, max(-1, along / long));
        // Wide in the middle, with a point at its end
        const across = 0.041 * size * (1 - share * share) ** 0.7 + 0.004;
        const high = y - 0.09 - 0.05 * size * (1 - share * share * 0.55 - share * 0.1);
        return (
          (hypot(max(0, abs(along) - long), max(0, abs(z - 0.006) - across), high - abs(z - 0.006) * 0.3) - 0.0105) *
          0.75
        );
      };
    });
    return {
      field: place.placed((x, y, z) => hypot(x * 0.5, y - 0.12, z) - 0.05),
      pieces: () => [
        piece(place.place(wire(stem, 0.0125)), 'dark'),
        ...leaves.map((leaf) =>
          piece(thinLine(place.sculpt(leaf, [-0.18, 0.03, -0.08], [0.18, 0.19, 0.09], 0.0095), 0.25), 'plain'),
        ),
      ],
    };
  },
  ribbon: (head, fit) => {
    // At the foot of an ear, partly in front of its inner edge, and tilted as the head is there
    const [around, up, tilt] = BOW_AT[fit] ?? BESIDE_AN_EAR;
    const out = towards(around, up);
    const at = onHead(out, head);
    const facing = new THREE.Quaternion()
      .setFromUnitVectors(new THREE.Vector3(0, 0, 1), out)
      .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), tilt));
    const made = (shape: THREE.BufferGeometry) => shape.applyQuaternion(facing).translate(at.x, at.y, at.z);
    const back = facing.clone().invert();
    const spot = new THREE.Vector3();
    /** What's measured from the knot, measured from the head instead. How far out it is counts from the fur: it lies on that everywhere. */
    const onIt =
      (field: Field): Field =>
      (x, y, z) => {
        spot.set(x, y, z).sub(at).applyQuaternion(back);
        return field(spot.x, spot.y, head(x, y, z) - LIFTED) * 0.85;
      };
    /** The same, but where it's made. */
    const lying =
      (field: Field): Field =>
      (x, y, z) => {
        spot.set(x, y, z).applyQuaternion(facing).add(at);
        return field(x, y, head(spot.x, spot.y, spot.z) - LIFTED) * 0.85;
      };
    const sewn = (upright: Field, cell = 0.0095) => {
      const field = lying(upright);
      return made(markLine(sculpt(field, [-0.17, -0.15, -0.1], [0.17, 0.11, 0.16], cell), field, OUTLINE_WIDTH));
    };
    /** Narrow at the knot, and round at its end, which is a bit higher. */
    const loop = (side: number): Field =>
      join(
        0.03,
        stick([side * 0.012, 0, 0.006], [side * 0.092, 0.014, 0.004], 0.017, 0.05, 0.6),
        stick([side * 0.012, 0, 0.006], [side * 0.098, -0.014, 0.004], 0.017, 0.04, 0.6),
      );
    /** A flat end of the ribbon that lies on the head, with a notch in it. */
    const tail = (side: number): Field => {
      const [ahead, aside] = [cos(0.52), side * sin(0.52)];
      return (x, y, z) => {
        const along = x * aside - y * ahead;
        const across = abs(x * ahead + y * aside);
        const [wide, far] = [0.006 + along * 0.17, 0.088 + across * 0.8];
        const flat = abs(z + 0.015) - 0.003;
        // Only this way from the knot: a thin rest of it would come out on the other side
        const [beside, beyond] = [max(across - wide, -along), (along - far) * 0.78];
        const edge = max(beside, beyond) < 0 ? max(beside, beyond, -along) : hypot(max(beside, 0), max(beyond, 0));
        return (max(edge, flat) < 0 ? max(edge, flat) : hypot(max(edge, 0), max(flat, 0))) - 0.01;
      };
    };
    return {
      field: (x, y, z) => hypot(x - at.x, y - at.y, z - at.z) - 0.075,
      pieces: () => [
        ...[-1, 1].flatMap((side) => [piece(sewn(tail(side), 0.0075), 'dark'), piece(sewn(loop(side)), 'plain')]),
        piece(sewn(ball([0, 0, 0.012], [0.026, 0.031, 0.034])), 'mark'),
        rim(
          onIt(union(loop(-1), loop(1), tail(-1), tail(1))),
          head,
          0.006,
          [at.x - 0.17, at.y - 0.17, at.z - 0.17],
          [at.x + 0.17, at.y + 0.13, at.z + 0.17],
          0.0095,
        ),
      ],
    };
  },
  tiara: (head, fit) => {
    const place = seat(head, fit);
    /** From one ear to the other over the front of the head, in radians to each side, in one arch with a soft tip. */
    const reach = 1.2;
    const wide = 0.158;
    const height = (angle: number) => {
      const share = min(1, abs(angle) / reach);
      return 0.016 + 0.046 * (1 - share) ** 1.5 + 0.034 * max(0, 1 - share * 3.4) ** 1.3 - 0.06 * share ** 5;
    };
    const metal: Field = (x, y, z) => {
      const angle = atan2(x, z);
      const shell = abs(hypot(x, z) - wide - y * 0.15) - 0.008;
      const edge = max((y - height(angle)) * 0.75, -y - 0.07, (abs(angle) - reach) * wide);
      return max(shell, edge) * 0.9;
    };
    /** Where it stands on the forehead, from one end to the other. Its ends go down into the fur, and ears are around them. */
    const STEPS = 40;
    const foot = Array.from({ length: STEPS }, (_, i) => {
      const angle = ((i / (STEPS - 1)) * 2 - 1) * reach;
      const side = (y: number) =>
        new THREE.Vector3(sin(angle), 0, cos(angle)).multiplyScalar(wide + y * 0.15 + 0.008).setY(y);
      const at = footOf(place, head, side, height(angle));
      return { at: at && place.place(at), aside: new THREE.Vector3(sin(angle), 0, cos(angle)) };
    });
    /** Where they are, and how big. */
    const pearls = [
      [0, 0.0155],
      ...[-1, 1].flatMap((side) => [
        [side * 0.19, 0.0125],
        [side * 0.37, 0.0115],
        [side * 0.55, 0.0105],
        [side * 0.73, 0.0095],
      ]),
    ];
    return {
      field: place.placed(metal),
      pieces: () => [
        piece(thinLine(place.sculpt(metal, [-0.19, -0.09, -0.03], [0.19, 0.13, 0.19], 0.0085), 0.6), 'plain'),
        inkAlong(
          head,
          foot.map(({ at }) => at),
          (_, i) => foot[i]!.aside,
          false,
        ),
        // One stone in the middle, longer than wide
        piece(
          thinLine(
            place.place(
              new THREE.SphereGeometry(1, 16, 10).scale(0.0175, 0.025, 0.012).translate(0, 0.036, wide + 0.0125),
            ),
          ),
          'mark',
        ),
        ...[-0.42, 0.42].map((angle) => {
          const out = new THREE.Vector3(sin(angle), 0, cos(angle));
          return piece(
            place.place(
              dot(
                out
                  .clone()
                  .multiplyScalar(wide + 0.009)
                  .setY(0.012),
                out,
                [0.0115, 0.007],
              ),
            ),
            'mark',
          );
        }),
        ...pearls.map(([angle = 0, size = 0]) => {
          const y = height(angle) + size * 0.4;
          const far = wide + y * 0.15;
          const [x, z] = [sin(angle) * far, cos(angle) * far];
          return piece(thinLine(place.place(new THREE.SphereGeometry(size, 10, 7).translate(x, y, z)), 0.5), 'plain');
        }),
      ],
    };
  },
};
