import * as THREE from 'three';

import { between, BOAT, CAP, HULL, MUSHROOM, PLANKS, ROUND, ROUND_POSTS, ROUND_SIDES } from '@campfire/shared';

import { backrest, BEAM, bench, box, colored, DEEP, plankColor, post, shaded, wooden } from './carpentry';
import { WOOD } from './decks';
import { tube } from './loft';
import type { ShelterParts } from './shelter';
import { BARK } from './trees';
import { trunk } from './wood';

const { PI, sin, cos, abs, sqrt } = Math;

const STRAW = '#dcb25c';
/** Where each layer of straw begins and ends, from the middle of the roof at 0 to its edge at 1, the upper ones on top. */
const LAYERS = [
  { from: 0.7, to: 1.05 },
  { from: 0.47, to: 0.8 },
  { from: 0.24, to: 0.56 },
  { from: 0.03, to: 0.33 },
];
const BUNDLE = { wide: 0.36, thick: 0.07 };
const CAPS = { red: '#cb4b3d', dots: '#fff4e2', gills: '#f1dfc0', stem: '#f4e8d2' };
const BOARDS = {
  paint: '#f0e8d6',
  stripe: '#c9533f',
  below: '#4b8d8f',
  inside: '#a8764b',
  thick: 0.06,
  edges: [0.22, 0.42],
} as const;
const ROPE = '#d9c08a';

/** Something that is the same all around: `outline` goes from one end to the other, as how far out and how high it is. */
const turned = (outline: readonly (readonly [out: number, up: number])[], corners: number, uneven?: number[]) =>
  tube(outline.length - 1, corners, (part, turn) => {
    const [out, up] = outline[Math.round(part * (outline.length - 1))]!;
    const wide = out * (1 + (uneven?.[Math.round(turn * corners) % corners] ?? 0) * Math.min(1, out));
    return new THREE.Vector3(sin(-turn * PI * 2) * wide, up, cos(-turn * PI * 2) * wide);
  });

/** Where something is, so far away from the middle at an angle from the front. */
const around = (angle: number, away: number) => [sin(angle) * away, cos(angle) * away] as const;

/** Six posts and a pointed roof of straw, with benches around a stump. */
export function makeRound(random: () => number): ShelterParts {
  const { roof: top, posts, floor, bench: seat, rest, stump } = ROUND;
  const under = (away: number) => top.ridge - ((top.ridge - top.eaves) * away) / top.half;
  const seed = Math.floor(random() * 1000);
  const frame: THREE.BufferGeometry[] = [];

  const beam = posts.away * cos(PI / 6);
  const tilt = Math.atan2(top.ridge - top.eaves, top.half);
  const long = Math.hypot(top.half, top.ridge - top.eaves) - 0.1;
  for (const [i, angle] of ROUND_POSTS.entries()) {
    const [x, z] = around(angle, posts.away);
    frame.push(post(seed + i, x, z, under(posts.away) - 0.05, posts.radius));
    const rafter = new THREE.BoxGeometry(0.08, 0.09, long).rotateX(tilt);
    frame.push(
      wooden(rafter.translate(0, (top.ridge + top.eaves) / 2 - 0.05, top.half / 2).rotateY(angle), WOOD.dark),
      box([posts.away + 0.08, BEAM, BEAM], [0, under(posts.away) - 0.12, beam], WOOD.dark, angle + PI / 6),
    );
  }

  // Planks cut to a round floor, on what fills the gaps between them
  const count = 13;
  const wide = (floor * 2) / count;
  for (let i = 0; i < count; i++) {
    const at = -floor + (i + 0.5) * wide;
    const half = sqrt(Math.max(0, floor ** 2 - (abs(at) + wide * 0.3) ** 2));
    if (half < wide) continue;
    frame.push(box([half * 2, 0.07, wide - 0.025], [0, PLANKS.floor - 0.035, at], plankColor(random)));
  }
  const disc = (radius: number, up: number, color: THREE.ColorRepresentation) =>
    wooden(new THREE.CylinderGeometry(radius, radius, DEEP, 30).translate(0, up - DEEP / 2, 0), color);
  frame.push(disc(floor - 0.03, PLANKS.floor - 0.03, WOOD.dark), disc(ROUND.step, PLANKS.step, plankColor(random)));

  for (const turn of ROUND_SIDES) {
    frame.push(
      ...bench(random, { ...seat, from: PLANKS.floor, sides: ROUND_POSTS.length }, seat.away, turn),
      ...backrest(random, rest.half + 0.08, seat.height, rest.away, turn),
    );
  }
  frame.push(
    trunk({ length: stump.height, radius: stump.radius, seed: seed + 9, sides: 12 })
      .rotateZ(PI / 2)
      .translate(0, stump.height / 2, 0),
  );

  // What's below the bundles, so that nobody can look through between them
  const roof = [
    wooden(
      turned(
        [
          [0, top.ridge + 0.1],
          [top.half * 0.97, under(top.half * 0.97) + 0.04],
          [top.half * 0.95, under(top.half * 0.95)],
          [0, top.ridge],
        ],
        30,
      ),
      new THREE.Color(STRAW).multiplyScalar(0.72),
    ),
  ];
  for (const [layer, { from, to }] of LAYERS.entries()) {
    const [near, far] = [from * top.half, to * top.half];
    const bundles = Math.round((far * PI * 2) / BUNDLE.wide);
    for (let i = 0; i < bundles; i++) {
      const long = (far - near) / cos(tilt) + between(random, -0.03, 0.07);
      const bundle = new THREE.BoxGeometry(((far * PI * 2) / bundles) * 1.04, BUNDLE.thick, long);
      // Narrower further up, where there's less room
      const position = bundle.getAttribute('position');
      for (let k = 0; k < position.count; k++)
        if (position.getZ(k) < 0) position.setX(k, position.getX(k) * Math.max(0.12, near / far));
      bundle
        .rotateX(tilt - 0.05)
        .translate(0, under((near + far) / 2) + 0.1 + between(random, 0, 0.025), (near + far) / 2)
        .rotateY(((i + (layer % 2) / 2) / bundles) * PI * 2);
      roof.push(wooden(bundle, shaded(random, STRAW, 0.84, 1.1)));
    }
  }
  // Tied together at the top
  roof.push(
    wooden(new THREE.ConeGeometry(0.24, 0.42, 12).translate(0, top.ridge + 0.22, 0), STRAW),
    wooden(new THREE.TorusGeometry(0.17, 0.035, 8, 18).rotateX(PI / 2).translate(0, top.ridge + 0.17, 0), BARK),
  );
  return { frame, roof };
}

/** How far a cap goes on around its edge, in radians. */
const EDGE_CURLS = 0.12;

/** Half of a ball, as wide as `radius` and as high as `high`, with dots on it. */
function cap(
  radius: number,
  high: number,
  up: number,
  color: string,
  dots: readonly (readonly [number, number, number])[],
) {
  const steps = 12;
  const dome = Array.from({ length: steps + 1 }, (_, i) => {
    const angle = (i / steps) * (PI / 2 + EDGE_CURLS);
    // Its edge curls in a little
    return [sin(angle) * radius, up + cos(angle) * high] as const;
  });
  return [
    wooden(turned(dome, 32), color),
    ...dots.map(([angle, down, size]) => {
      const out = new THREE.Vector3(sin(down) * sin(angle) * radius, cos(down) * high, sin(down) * cos(angle) * radius);
      const facing = new THREE.Vector3(out.x / radius ** 2, out.y / high ** 2, out.z / radius ** 2).normalize();
      const dot = new THREE.SphereGeometry(size, 14, 8).scale(1, 0.22, 1);
      dot.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), facing));
      return wooden(dot.translate(out.x, up + out.y, out.z), CAPS.dots);
    }),
  ];
}

/** A huge mushroom. */
export function makeMushroom(random: () => number): ShelterParts {
  const { roof: below, top, stem } = MUSHROOM;
  const spin = between(random, 0, PI * 2);
  const dots = [
    [0, 0.12, 0.36],
    ...[0, 1, 2, 3, 4].map((i) => [spin + i * 1.257, 0.72 + (i % 2) * 0.12, 0.27 + (i % 3) * 0.05]),
    ...[0, 1, 2, 3, 4, 5, 6, 7].map((i) => [spin + 0.5 + i * 0.785, 1.2 + (i % 2) * 0.13, 0.16 + (i % 3) * 0.04]),
  ] as [number, number, number][];
  const gills = 44;
  const pale = new THREE.Color(CAPS.gills);
  const dark = pale.clone().multiplyScalar(0.82);
  const frame = [
    wooden(
      turned(
        [
          [0, below.ridge + 0.05],
          [stem * 1.3, below.ridge + 0.05],
          [stem, 1.9],
          [stem * 0.92, 1.3],
          [stem * 1.05, 0.5],
          [stem * 1.4, 0.05],
          [stem * 1.55, -DEEP],
          [0, -DEEP],
        ],
        20,
      ),
      CAPS.stem,
    ),
    // The frill around its stem
    wooden(
      turned(
        [
          [stem * 0.9, 1.72],
          [stem * 1.25, 1.6],
          [stem * 1.75, 1.4],
          [stem * 1.7, 1.37],
          [stem * 0.9, 1.6],
        ],
        20,
        Array.from({ length: 20 }, (_, i) => (i % 2 ? 0.07 : -0.07)),
      ),
      CAPS.dots,
    ),
    colored(
      turned(
        [
          [below.half * 0.99, below.eaves - 0.01],
          [below.half * 0.6, below.eaves + (below.ridge - below.eaves) * 0.45],
          [stem, below.ridge],
        ],
        gills,
      ),
      (_spot, index) => ((index % (gills + 1)) % 2 ? dark : pale),
    ),
  ];
  // Its flesh, for those who look into it from above
  const lining = Array.from({ length: 9 }, (_, i) => {
    const angle = (1 - i / 8) * 1.45;
    return [sin(angle) * (below.half - 0.07), below.eaves + 0.05 + cos(angle) * (top - below.eaves - 0.12)] as const;
  });
  const flesh = [
    [0, below.ridge + 0.04],
    [below.half * 0.95, below.eaves + 0.05],
  ] as const;
  frame.push(wooden(turned(lining, 24), CAPS.stem), wooden(turned(flesh, 24), CAPS.stem));
  return { frame, roof: cap(below.half, CAP.high, CAP.from, CAPS.red, dots) };
}

/** An old rowing boat upside down on four posts, with a log below it. */
export function makeBoat(random: () => number): ShelterParts {
  const { roof: below, posts, bench: seat } = BOAT;
  const seed = Math.floor(random() * 1000);
  const { wide, side, keel, round } = HULL;
  /** From one tip to the other one, in smaller steps where it gets narrow. */
  const alongAt = (part: number) => sin((part - 0.5) * PI);
  const spot = (along: number, angle: number, inside: number) =>
    new THREE.Vector3(
      along * (below.half - inside),
      side(along) + Math.max(0, keel(along) - side(along) - inside) * Math.max(0, cos(angle)) ** round,
      sin(angle) * Math.max(0, wide(along) - inside),
    );
  // Around the outside, with an edge between two colors wherever it's painted differently, back on the inside, and to where it
  // began. Both tips are as narrow as a line, or there would be holes in them.
  const [low, high] = [BOARDS.edges[0] * PI, BOARDS.edges[1] * PI];
  const outside = [
    -0.5, -0.46, -0.42, -0.36, -0.3, -0.26, -0.22, -0.15, -0.08, 0, 0.08, 0.15, 0.22, 0.26, 0.3, 0.36, 0.42, 0.46, 0.5,
  ]
    .map((part) => part * PI)
    .flatMap((angle) =>
      abs(abs(angle) - low) < 1e-6 || abs(abs(angle) - high) < 1e-6 ? [angle - 1e-4, angle + 1e-4] : [angle],
    );
  const angles = [...outside, ...outside.toReversed(), outside[0]!];
  /** The paint around the keel gets narrower towards both tips, which are too steep for snow to hide it there. */
  const painted = (angle: number, along: number) => {
    const narrow = low * (1 - abs(along) ** 8);
    const away = abs(angle);
    // Where two colors meet both of their corners are at the same spot, with nothing in between to be seen
    if (abs(away - high) < 1e-3) return Math.sign(angle) * high;
    if (abs(away - low) < 1e-3) return Math.sign(angle) * narrow;
    if (away < low) return (angle / low) * narrow;
    return away < high ? Math.sign(angle) * (narrow + ((away - low) / (high - low)) * (high - narrow)) : angle;
  };
  const corners = angles.length - 1;
  const isInside = (corner: number) => corner >= outside.length && corner < corners;
  const paint = Object.fromEntries(
    Object.entries({ paint: BOARDS.paint, stripe: BOARDS.stripe, below: BOARDS.below, inside: BOARDS.inside }).map(
      ([name, color]) => [name, new THREE.Color(color)],
    ),
  ) as Record<'paint' | 'stripe' | 'below' | 'inside', THREE.Color>;
  const hull = colored(
    tube(26, corners, (part, turn) => {
      const corner = Math.round(turn * corners);
      const along = alongAt(part);
      return spot(along, painted(angles[corner]!, along), isInside(corner) ? BOARDS.thick : 0);
    }),
    (_at, index) => {
      const corner = index % (corners + 1);
      if (isInside(corner)) return paint.inside;
      const angle = abs(angles[corner]!);
      return angle > high ? paint.stripe : angle > low ? paint.paint : paint.below;
    },
  );
  const ridge = tube(26, 8, (part, turn) => {
    const at = spot(alongAt(part), 0, 0);
    // Closed at both ends
    const size = part % 1 ? 1 : 0;
    return at.add(new THREE.Vector3(0, cos(turn * PI * 2) * 0.05 * size + 0.01, sin(turn * PI * 2) * 0.045 * size));
  });

  const top = below.eaves + 0.12;
  const frame: THREE.BufferGeometry[] = [];
  for (const [i, x] of [-posts.x, posts.x].entries()) {
    for (const z of [-posts.z, posts.z]) {
      frame.push(post(seed + i * 2 + Math.sign(z), x, z, top, posts.radius));
      frame.push(
        wooden(
          new THREE.TorusGeometry(posts.radius + 0.012, 0.03, 6, 14)
            .rotateX(PI / 2)
            .translate(x, below.eaves - 0.06, z),
          ROPE,
        ),
      );
    }
    const pole = trunk({ length: posts.z * 2 + 0.42, radius: 0.065, seed: seed + 20 + i, taper: 0.1, sides: 8 });
    frame.push(pole.rotateY(PI / 2).translate(x, below.eaves + 0.02, 0));
  }
  // What its rowers sat on
  for (const along of [-0.3, 0.05, 0.4]) {
    const half = wide(along) - BOARDS.thick;
    frame.push(box([0.24, 0.045, half * 1.86], [along * below.half, below.eaves + 0.24, 0], plankColor(random)));
  }
  frame.push(
    trunk({ length: seat.half * 2, radius: seat.height / 2, seed: seed + 30, taper: 0.06, sides: 12 }).translate(
      0,
      seat.height / 2,
      seat.z,
    ),
  );
  // A lifebuoy, in case it rains a lot
  const [white, red] = [new THREE.Color(BOARDS.paint), new THREE.Color(BOARDS.stripe)];
  frame.push(
    colored(new THREE.TorusGeometry(0.2, 0.065, 10, 32), ({ x, y }) =>
      (Math.atan2(y, x) / (PI / 2) + 4.25) % 1 < 0.5 ? red : white,
    ).translate(posts.x, 1.28, posts.z + posts.radius + 0.05),
  );
  return { frame, roof: [hull, wooden(ridge, WOOD.dark)] };
}
