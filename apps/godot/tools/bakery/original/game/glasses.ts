import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { GLASSES, SPECIES, type Glasses, type Species } from '@campfire/shared';

import { made } from './bands';
import { groundOf, headField, onHead, SKULL } from './cat-shapes';
import type { Field } from './sculpt';
import { CREAM, INK, onto, piece, thinLine, towards, wire } from './sewing';
import { once } from './shape-store';

/** Glasses, seen from the middle of the head. They sit in front of the eyes, which are in the same place on every animal. */

const { abs, cos, PI, sign, sin } = Math;
const TURN = PI * 2;
const AHEAD = new THREE.Vector3(0, 0, 1);
/** Where the middle of an eye is, and where a lens faces, which is more ahead, in degrees around and up. */
const EYE = [30, -8] as const;
const FACES = [25, -5] as const;
/** How far in front of the fur the middle of a lens is, and how thick the wire is, in metres. */
const AWAY = 0.024;
const WIRE = 0.0095;
/** The arms get thinner from the lenses to their tips. */
const ARM = [0.0082, 0.0066] as const;
/** Where they lie on the fur they're flat, or they'd stick out from behind: how thick they are there, and how far off it their middle is. */
const FLAT = 0.003;
const OFF_FUR = 0.0012;

/** The edge of a lens, by the angle around its middle: across, away from the nose, and up. */
type Edge = (angle: number) => [across: number, up: number];
const round: Edge = (angle) => [cos(angle) * 0.088, sin(angle) * 0.088];
/** Between round and square. */
const boxy =
  (wide: number, high: number): Edge =>
  (angle) => {
    const corner = (value: number) => sign(value) * abs(value) ** 0.55;
    return [corner(cos(angle)) * wide, corner(sin(angle)) * high];
  };
const EDGES: Record<Exclude<Glasses, 'none'>, Edge> = {
  round,
  square: boxy(0.092, 0.078),
  hearts: (angle) => {
    const [side, up] = [sin(angle), cos(angle)];
    return [side ** 3 * 0.106, (up * 13 - cos(2 * angle) * 5 - cos(3 * angle) * 2 - cos(4 * angle)) * 0.0066 + 0.006];
  },
  stars: (angle) => {
    const far = 0.093 + 0.031 * cos((angle - PI / 2) * 5);
    return [cos(angle) * far, sin(angle) * far];
  },
  shades: boxy(0.106, 0.082),
};

const spot = (side: number, around: number, up: number, away: number) => {
  const out = towards(around * side, up);
  return onHead(out).addScaledVector(out, away);
};

/** Whose arms lie on something else than a plain head, or end before an ear or gills. All others have the same. */
const OWN_ARMS: readonly Species[] = ['fox', 'redPanda', 'raccoon', 'monkey', 'dog', 'sheep', 'axolotl'];
/** Whose glasses fit a head. */
export const glassesFit = (species: Species): Species | 'usual' => (OWN_ARMS.includes(species) ? species : 'usual');

/** How far around an arm ends, in degrees: shortly before what grows on the side there, or else shortly past where a head is widest. */
function endOf(fit: Species) {
  const [ground, whole] = [groundOf(fit), headField(fit, true)];
  let [widest, most] = [0, 0];
  for (let around = 70; around <= 110; around++) {
    const { x } = onHead(towards(around, 0), ground);
    if (x > most) [widest, most] = [around, x];
    // Ears and gills move, so an arm that went into one would be seen to end in nothing
    for (let up = LOWEST; up <= HIGHEST; up += 2) {
      const out = towards(around, up);
      if (onHead(out, whole).distanceTo(onHead(out, ground)) > ROOTED) return around - BEFORE_EAR;
    }
  }
  return widest + PAST;
}
/** Between which heights an arm is there, in degrees up. */
const [LOWEST, HIGHEST] = [-8, 4];
/** From how thick on something is an ear and not a cheek, in metres. */
const ROOTED = 0.01;
/** How far before an ear an arm ends, and how far past the middle of a head if there's none, in degrees. */
const BEFORE_EAR = 5;
const PAST = 3;

/** Where arms begin, on everyone: in front of whatever heads differ in, and off the head. */
const HINGE = { around: 58, up: -1, away: 0.017 };
/** How far around the longest arms go from there, in degrees. */
const LONGEST = 33;
/** How thick an arm is there. */
const AT_HINGE = 0.0078;

/** A tube along a curve, with rings at some shares of it, each so wide and so high as `size` says, and a round end if it has a `tip`. */
function tube(
  curve: THREE.Curve<THREE.Vector3>,
  shares: number[],
  size: (share: number) => readonly [wide: number, high: number],
  ground: Field,
  tip?: THREE.Vector3,
) {
  const sides = 8;
  // Around its tip, and to the middle of that
  const straight = tip ? 1 - ARM[1] / curve.getLength() : 1;
  const rings = [
    ...shares.map((share) => [share * straight, 1] as const),
    ...(tip ? [0.45, 0.8, 0.96].map((by) => [straight + (1 - straight) * by, Math.sqrt(1 - by * by)] as const) : []),
  ];
  const corners = rings.flatMap(([share, less]) => {
    const [wide, high] = size(share);
    const spot = curve.getPointAt(share);
    const along = curve.getTangentAt(share);
    // Never into the fur, whatever is between two spots
    const near = onto(ground, spot, OFF_FUR);
    const [at, { out }] = [ground(spot.x, spot.y, spot.z) < OFF_FUR ? near.at : spot, near];
    const up = out.addScaledVector(along, -out.dot(along)).normalize();
    const aside = along.clone().cross(up);
    return Array.from({ length: sides }, (_, k) => {
      const angle = (k / sides) * TURN;
      return at
        .clone()
        .addScaledVector(up, cos(angle) * high * less)
        .addScaledVector(aside, sin(angle) * wide * less);
    });
  });
  const index = rings.slice(1).flatMap((_, i) =>
    Array.from({ length: sides }, (__, k) => {
      const [a, b] = [i * sides + k, i * sides + ((k + 1) % sides)];
      return [a, b, b + sides, a, b + sides, a + sides];
    }).flat(),
  );
  if (tip) {
    const last = corners.push(tip) - 1;
    for (let k = 0; k < sides; k++) index.push(last - sides + k, last - sides + ((k + 1) % sides), last);
  }
  return thinLine(made(corners, index), 0.6);
}

/** An arm along the side of a head, close to it, to a tip that's bent down a little. It ends before it could be seen from behind. */
function arm(side: number, fit: Species) {
  const ground = groundOf(fit);
  const end = endOf(fit);
  // The bend is the same on everyone, and what's before it is shorter where there's less room
  const share = (end - HINGE.around) / LONGEST;
  const beside = (before: number, up: number, off = OFF_FUR) => {
    const out = towards((end - before) * side, up);
    return onHead(out, ground).addScaledVector(out, off);
  };
  const spots = [
    hingeOf(side),
    beside(18 * share, 1.5, 0.005),
    beside(3.5 + 5.5 * share, 1.8),
    beside(3.5, 0.2),
    beside(0, -4.5),
  ];
  const steps = 12;
  return tube(
    new THREE.CatmullRomCurve3(spots, false, 'centripetal'),
    // Closer to each other where it bends
    Array.from({ length: steps }, (_, i) => 1 - (1 - i / (steps - 1)) ** 1.4),
    (share) => [
      THREE.MathUtils.lerp(AT_HINGE, ARM[1], share),
      THREE.MathUtils.lerp(AT_HINGE, FLAT, THREE.MathUtils.smoothstep(share, 0, 0.5)),
    ],
    ground,
    onto(ground, spots.at(-1)!, OFF_FUR).at,
  );
}
const hingeOf = (side: number) => {
  const out = towards(HINGE.around * side, HINGE.up);
  return onHead(out).addScaledVector(out, HINGE.away);
};
/** Which way arms go there, on everyone. */
const HINGE_WAY = (side: number) => {
  const next = towards(73 * side, 1.5);
  return onHead(next).addScaledVector(next, 0.005).sub(hingeOf(side)).normalize();
};

/** From a lens to where its arm begins. */
function stub(from: THREE.Vector3, side: number) {
  const to = hingeOf(side);
  const far = from.distanceTo(to) / 3;
  const curve = new THREE.CubicBezierCurve3(
    from,
    from.clone().lerp(to, 1 / 3),
    to.clone().addScaledVector(HINGE_WAY(side), -far),
    // A bit into the arm, for them to be one
    to.clone().addScaledVector(HINGE_WAY(side), 0.002),
  );
  return tube(
    curve,
    [0, 0.2, 0.4, 0.6, 0.8, 1],
    (share) => {
      const wide = THREE.MathUtils.lerp(ARM[0], AT_HINGE, share);
      return [wide, wide];
    },
    SKULL,
  );
}

function make(kind: Exclude<Glasses, 'none'>, fit: Species | 'usual') {
  const edge = EDGES[kind];
  const pieces: THREE.BufferGeometry[] = [];
  const inner: THREE.Vector3[] = [];
  const own = fit === 'usual' ? 'cat' : fit;
  for (const side of [-1, 1]) {
    const facing = new THREE.Quaternion().setFromUnitVectors(AHEAD, towards(FACES[0] * side, FACES[1]));
    const middle = spot(side, ...EYE, AWAY);
    const place = ([across, up]: [number, number], ahead = 0) =>
      new THREE.Vector3(across * side, up, ahead).applyQuaternion(facing).add(middle);
    const steps = 40;
    const around = Array.from({ length: steps }, (_, i) => place(edge((i / steps) * TURN)));
    pieces.push(piece(wire(around, WIRE, true, 60), 'plain'));
    if (kind === 'shades') {
      // Dark, with a shine across
      const lens = new THREE.SphereGeometry(1, 32, 8).rotateX(PI / 2);
      const { array } = lens.getAttribute('position');
      for (let i = 0; i < array.length; i += 3) {
        const [x = 0, y = 0, z = 0] = [array[i], array[i + 1], array[i + 2]];
        const [across, up] = edge(Math.atan2(y, x * side));
        const share = Math.hypot(x, y);
        const at = place([across * share, up * share], z * 0.011);
        lens.getAttribute('position').setXYZ(i / 3, at.x, at.y, at.z);
      }
      lens.computeVertexNormals();
      pieces.push(piece(thinLine(lens, 1), 'own', INK));
      for (const [across, thick] of [
        [0.03, 0.0085],
        [0.056, 0.0045],
      ] as const) {
        const [low, high] = [
          [across - 0.022, -0.02],
          [across, 0.036],
        ] as const;
        // On the same side of both, as light falls
        const from = place([low[0] * side, low[1]], 0.0095);
        const to = place([high[0] * side, high[1]], 0.0095);
        pieces.push(piece(thinLine(wire([from, from.clone().lerp(to, 0.5), to], thick * 0.6), 1), 'own', CREAM));
      }
    }
    const outermost = around.reduce((best, at) => (at.x * side > best.x * side ? at : best));
    inner.push(place(edge(kind === 'hearts' ? TURN * 0.8 : PI * 0.96)));
    pieces.push(piece(stub(outermost, side), 'plain'), piece(arm(side, own), 'plain'));
  }
  const [right, left] = inner as [THREE.Vector3, THREE.Vector3];
  const over = right.clone().lerp(left, 0.5);
  over.set(0, over.y + 0.012, onHead(towards(0, -3)).z + 0.02);
  pieces.push(piece(wire([right, over, left], WIRE, false, 12), 'plain'));
  return mergeGeometries(pieces);
}

export const glassesShape = (kind: Exclude<Glasses, 'none'>, species: Species) => {
  const fit = glassesFit(species);
  return once(`${kind} glasses ${fit}`, () => make(kind, fit));
};
/** Each with an animal of everyone it fits. */
export const glassesTasks = () =>
  GLASSES.flatMap((kind) =>
    kind === 'none'
      ? []
      : SPECIES.filter((species) => species === 'cat' || glassesFit(species) === species).map(
          (species) => () => glassesShape(kind, species),
        ),
  );
