import * as THREE from 'three';

import { SPECIES, type Hat, type Neckwear, type Species } from '@campfire/shared';

import {
  ball,
  cut,
  flap,
  flat,
  join,
  markFolds,
  markLine,
  measure,
  mirrored,
  ring,
  sculpt,
  stick,
  turned,
  wedge,
  type Field,
  type Vector,
} from './sculpt';
import { OUTLINE_WIDTH } from './toon';

/**
 * The cat's shape, in metres, standing on y = 0 and looking along +z. The body is one skin over these
 * joints. The head and the arms never bend, and are shapes of their own.
 *
 * The other animals only have ears, a muzzle and a tail of their own, so whatever fits a cat fits them too.
 */

/** Where each joint sits while the cat is sculpted. */
export const JOINTS = {
  hips: [0, 0.2, 0],
  /** Where the waist bends. The head and the arms go along with it. */
  chest: [0, 0.33, 0],
  head: [0, 0.795, 0.01],
  leftArm: [0.112, 0.425, 0],
  rightArm: [-0.112, 0.425, 0],
  leftLeg: [0.1, 0.18, 0],
  rightLeg: [-0.1, 0.18, 0],
} as const satisfies Record<string, Vector>;

/** The tail's joints, from its root to its tip. */
export const TAIL: readonly Vector[] = [
  [0, 0.2, -0.1],
  [0, 0.175, -0.24],
  [0, 0.225, -0.36],
  [0, 0.345, -0.42],
  [0, 0.475, -0.425],
];

/** Without legs. */
export const TORSO = join(
  0.04,
  join(0.12, ball([0, 0.26, 0], [0.198, 0.165, 0.17]), ball([0, 0.42, 0], [0.142, 0.15, 0.128])),
  // The neck, up into the head
  stick([0, 0.42, 0.003], [0, 0.6, 0.003], 0.118, 0.118),
);
/**
 * How much longer legs are in the new game, in metres, so that nobody sits on their own feet. Its tools say so before they load this,
 * and convert the shapes. Here they stay as they are.
 */
const LONGER = Number(Reflect.get(globalThis, 'longerLegs') ?? 0);
/** The left one, down to its foot. */
export const SHIN = stick(JOINTS.leftLeg, [0.103, 0.105 - LONGER, 0.005], 0.088, 0.084);
export const LEG = join(0.05, SHIN, ball([0.105, 0.077 - LONGER, 0.03], [0.09, 0.058, 0.112]));
/** A tail's middle line in short pieces, as a curve through its joints. `along` counts joints from its root. */
function tailLine(joints: readonly Vector[], widths: readonly number[]) {
  const curve = new THREE.CatmullRomCurve3(joints.map((joint) => new THREE.Vector3(...joint)));
  const pieces = (joints.length - 1) * 3;
  return Array.from({ length: pieces + 1 }, (_, i) => {
    const along = (i / pieces) * (joints.length - 1);
    const from = Math.min(Math.floor(along), joints.length - 2);
    const width = THREE.MathUtils.lerp(widths[from] ?? 0, widths[from + 1] ?? 0, along - from);
    return { spot: curve.getPoint(i / pieces), along, width };
  });
}
type TailLine = ReturnType<typeof tailLine>;
/** Whether monkeys have the tail of the new game, whose tools say so as well. */
const CURLED = Boolean(Reflect.get(globalThis, 'curledTails'));

interface TailShape {
  /** Missing for short ones, which move in one piece. */
  line?: TailLine;
  field: Field;
  /** Where it ends, for a fire: which of its bones that is on, and where from there. */
  end: { bone: number; spot: Vector };
  /** The end that is as light as the belly, if it is. */
  light?: { middle: Vector; size: number };
  /** Whether it has rings of another color, or is another color all over, whatever the pattern. */
  kind?: 'ringed' | 'bare';
  /** For one that's thin and curled up: how finely its surface is looked for, and how close to itself it counts as folded, in metres. */
  fine?: { cell: number; reach: number };
}

/** Its pieces melt together where they're closer than `melt`. */
function longTail(
  line: TailLine,
  end: Vector,
  light?: TailShape['light'],
  melt = 0.05,
): TailShape & { line: TailLine } {
  const pieces = line.slice(1).map((to, i) => {
    const from = line[i] ?? to;
    return stick(from.spot.toArray(), to.spot.toArray(), from.width, to.width);
  });
  return { line, field: join(melt, ...pieces), end: { bone: TAIL.length - 2, spot: end }, ...(light && { light }) };
}

interface Curl {
  /** The middle of the tail where it begins to curl, and which way, in radians from straight back to the left. */
  from: Vector;
  way: number;
  /** How far from its middle it begins and ends, in metres. */
  radius: readonly [number, number];
  turns: number;
  /** How thick the tail is at its root, where that begins, and at its tip. */
  widths: readonly [number, number, number];
}

/** A tail that ends in a curl, which hangs on its last joint. */
function curledTail({ from, way, radius, turns, widths }: Curl): TailShape {
  const straight = TAIL.slice(0, -1);
  const steps = Math.ceil(turns * 9);
  const [back, left] = [-Math.cos(way), Math.sin(way)];
  const curl = Array.from({ length: steps }, (_, i): Vector => {
    const share = (i + 1) / steps;
    const angle = share * turns * Math.PI * 2;
    const far = THREE.MathUtils.lerp(...radius, share);
    const out = radius[0] - far * Math.cos(angle);
    return [from[0] + left * out, from[1] + far * Math.sin(angle), from[2] + back * out];
  });
  const joints = [...straight, from, ...curl];
  const thick = joints.map((_, i) =>
    i < straight.length
      ? THREE.MathUtils.lerp(widths[0], widths[1], i / straight.length)
      : THREE.MathUtils.lerp(widths[1], widths[2], (i - straight.length) / steps),
  );
  const [x, y, z] = TAIL.at(-2) ?? from;
  const tip = joints.at(-1) ?? from;
  // A fire is on top of the curl
  const top: Vector = [
    from[0] + left * radius[0] - x,
    from[1] + radius[0] + widths[1] - y,
    from[2] + back * radius[0] - z,
  ];
  return {
    ...longTail(tailLine(joints, thick), top, { middle: tip, size: 0.042 }, 0.004),
    fine: { cell: 0.011, reach: 0.018 },
  };
}

const TAILS: Record<Species, TailShape> = {
  cat: longTail(tailLine(TAIL, [0.045, 0.055, 0.068, 0.08, 0.062]), [0, 0.075, 0]),
  // A big brush that ends in a point
  fox: longTail(tailLine([...TAIL, [0, 0.6, -0.4]], [0.045, 0.072, 0.102, 0.116, 0.085, 0.02]), [0, 0.2, 0.01], {
    middle: [0, 0.6, -0.41],
    size: 0.17,
  }),
  bunny: {
    field: ball([0, 0.238, -0.2], [0.088, 0.086, 0.084]),
    end: { bone: 0, spot: [0, 0.06, -0.13] },
    light: { middle: [0, 0.238, -0.2], size: 0.1 },
  },
  bear: { field: ball([0, 0.232, -0.178], [0.062, 0.06, 0.058]), end: { bone: 0, spot: [0, 0.05, -0.1] } },
  // Long, and just as thick all the way to its round end
  redPanda: {
    ...longTail(tailLine([...TAIL, [0, 0.58, -0.41]], [0.06, 0.088, 0.1, 0.104, 0.1, 0.078]), [0, 0.2, 0]),
    kind: 'ringed',
  },
  raccoon: {
    ...longTail(tailLine([...TAIL, [0, 0.54, -0.415]], [0.045, 0.07, 0.09, 0.096, 0.076, 0.03]), [0, 0.15, 0]),
    kind: 'ringed',
  },
  // Thin, with a curl at its end
  monkey: longTail(
    tailLine(
      [...TAIL, [0, 0.58, -0.455], [0, 0.615, -0.545], [0, 0.555, -0.62]],
      [0.036, 0.036, 0.036, 0.036, 0.036, 0.037, 0.039, 0.042],
    ),
    [0, 0.24, -0.06],
    { middle: [0, 0.54, -0.63], size: 0.075 },
  ),
  // Up in the air, from thick to a light tip
  dog: longTail(tailLine(TAIL, [0.056, 0.064, 0.062, 0.052, 0.03]), [0, 0.09, 0], {
    middle: [0, 0.5, -0.425],
    size: 0.1,
  }),
  mouse: { ...longTail(tailLine(TAIL, [0.034, 0.032, 0.03, 0.027, 0.022]), [0, 0.08, 0]), kind: 'bare' },
  // To steer with
  otter: longTail(tailLine(TAIL, [0.092, 0.1, 0.09, 0.066, 0.034]), [0, 0.09, 0]),
  deer: {
    field: stick([0, 0.235, -0.15], [0, 0.275, -0.21], 0.05, 0.036),
    end: { bone: 0, spot: [0, 0.09, -0.12] },
    light: { middle: [0, 0.245, -0.235], size: 0.05 },
  },
  sheep: { field: ball([0, 0.238, -0.19], [0.076, 0.074, 0.07]), end: { bone: 0, spot: [0, 0.06, -0.12] } },
  // A fin, thin from side to side
  axolotl: longTail(tailLine(TAIL, [0.06, 0.11, 0.125, 0.105, 0.035]), [0, 0.09, 0]),
};
TAILS.axolotl.field = flat(TAILS.axolotl.field, 0.042);
// Its curl sticks out to a side a little, so that it's seen from behind as well
if (CURLED)
  TAILS.monkey = curledTail({
    from: [0, 0.48, -0.42],
    way: 0.7,
    radius: [0.095, 0.052],
    turns: 0.78,
    widths: [0.046, 0.036, 0.03],
  });
export const tailOf = (species: Species) => TAILS[species];

/** How high up the round paws are cut off, for flat soles to stand on. */
export const SOLES = 0.022 - LONGER;

/** The chest's place among the joints, and between which heights the belly turns into it. */
const CHEST = { joint: 6, from: 0.23, to: 0.43 };

/** The first of the tail's joints. */
const TAIL_JOINT = 7;

/** Where along the tail a spot is, counted in parts from its root. */
function alongTail(tail: TailLine, spot: Vector) {
  const point = new THREE.Vector3(...spot);
  let [sum, total] = [0, 0];
  for (const [i, end] of tail.slice(1).entries()) {
    const start = tail[i] ?? end;
    const line = new THREE.Line3(start.spot, end.spot);
    const part = line.closestPointToPointParameter(point, true);
    // Close to a corner both pieces have a say, or there would be a crease
    const pull = Math.exp(-line.at(part, new THREE.Vector3()).distanceTo(point) / 0.012);
    sum += THREE.MathUtils.lerp(start.along, end.along, part) * pull;
    total += pull;
  }
  return total > 0 ? sum / total : 0;
}

/** The body without its tail, for clothes. */
export const BODY = join(0.05, TORSO, mirrored(LEG));

/** The parts of the skin, by the joint that moves them. */
const SKIN: [joint: number, field: Field][] = [
  [0, TORSO],
  [4, LEG],
  [5, (x, y, z) => LEG(-x, y, z)],
];

/** Towards its end a tail that's curled up is close to itself, and has a line all the same. */
function openFolds(geometry: THREE.BufferGeometry, field: Field, tail: TailLine, reach: number) {
  const [position, folds] = [geometry.getAttribute('position'), geometry.getAttribute('fold').clone()];
  markFolds(geometry, field, reach);
  const near = geometry.getAttribute('fold');
  for (let i = 0; i < position.count; i++) {
    const along = position.getZ(i) < -0.2 ? alongTail(tail, [position.getX(i), position.getY(i), position.getZ(i)]) : 0;
    near.setX(i, THREE.MathUtils.lerp(folds.getX(i), near.getX(i), THREE.MathUtils.smoothstep(along, 2, 3)));
  }
}

function makeBody(species: Species) {
  const tail = TAILS[species];
  const whole = join(0.05, TORSO, mirrored(LEG), tail.field);
  const field = cut(0.012, whole, (_x, y) => y - SOLES);
  const geometry = bend(
    sculpt(field, [-0.46, -0.03, -0.7], [0.46, 0.75, 0.22], tail.fine?.cell ?? 0.0165),
    [...SKIN, [TAIL_JOINT, tail.field]],
    tail.line,
  );

  // For the rings around it
  const { line } = tail;
  if (tail.kind && line)
    measure(geometry, 'side', (x, y, z) =>
      z < -0.1 ? alongTail(line, [x, y, z]) * (1 - THREE.MathUtils.smoothstep(tail.field(x, y, z), 0.02, 0.05)) : 0,
    );
  markFolds(geometry, field);
  if (line && tail.fine) openFolds(geometry, field, line, tail.fine.reach);
  // No line inside the neckwear, where it would only peek out. A tail can be as high up as that, but further back.
  const position = geometry.getAttribute('position');
  const folds = geometry.getAttribute('fold');
  for (let i = 0; i < position.count; i++) {
    if (position.getZ(i) < -0.2) continue;
    folds.setX(i, Math.max(folds.getX(i), THREE.MathUtils.smoothstep(position.getY(i), 0.46, 0.5)));
  }
  return geometry;
}

/** Trouser legs each go along with one leg only, however close they are to each other. */
const apart =
  (field: Field, side: number): Field =>
  (x, y, z) =>
    field(x, y, z) + Math.max(0, -x * side) * 6 * (1 - THREE.MathUtils.smoothstep(y, 0.11, 0.16));
const TROUSER_SKIN = SKIN.map(([joint, field]): (typeof SKIN)[number] => [
  joint,
  joint === 0 ? field : apart(field, joint === 4 ? 1 : -1),
]);
/** Clothes follow the same joints as what's below them, but not the tail that comes out of them. */
export const bendWithBody = (geometry: THREE.BufferGeometry, hasLegs = false) =>
  bend(geometry, hasLegs ? TROUSER_SKIN : SKIN);

/** The same field, as seen from a joint instead of from between the soles. */
const from =
  (field: Field, [jointX, jointY, jointZ]: Vector): Field =>
  (x, y, z) =>
    field(x + jointX, y + jointY, z + jointZ);

/**
 * What there is of a body around each of its joints, as seen from there. The belly and the chest both have all of the
 * TORSO, so there's no gap where it bends.
 */
export function bodyAround(species: Species) {
  const { line, field } = TAILS[species];
  const pieces = line?.slice(1).map((to, i) => {
    const start = line[i] ?? to;
    return { along: start.along, field: stick(start.spot.toArray(), to.spot.toArray(), start.width, to.width) };
  });
  const last = TAIL.length - 2;
  return {
    hips: from(TORSO, JOINTS.hips),
    chest: from(TORSO, JOINTS.chest),
    leftLeg: from(LEG, JOINTS.leftLeg),
    rightLeg: from((x, y, z) => LEG(-x, y, z), JOINTS.rightLeg),
    /** From its root to its tip. */
    tail: pieces
      ? TAIL.slice(0, -1).map((joint, i) => {
          const part = pieces.filter(({ along }) => Math.min(last, Math.floor(along + 1e-6)) === i);
          return from(join(0.05, ...part.map((piece) => piece.field)), joint);
        })
      : [from(field, TAIL[0] ?? JOINTS.hips)],
  };
}

function bend(geometry: THREE.BufferGeometry, skin: typeof SKIN, tail?: TailLine) {
  // Every spot follows the joints it's closest to, so the skin bends softly between them
  const position = geometry.getAttribute('position');
  const joints = new Uint16Array(position.count * 4);
  const weights = new Float32Array(position.count * 4);
  for (let i = 0; i < position.count; i++) {
    const spot: Vector = [position.getX(i), position.getY(i), position.getZ(i)];
    const near = skin.map(([joint, part]) => ({ joint, distance: Math.max(0, part(...spot)) }));
    // Only how much closer one is than another counts, however thick the clothes are
    const nearest = Math.min(...near.map(({ distance }) => distance));
    const pulls = near
      .map(({ joint, distance }) => ({ joint, pull: Math.exp((nearest - distance) / 0.014) }))
      .flatMap(({ joint, pull }) => {
        if (joint === TAIL_JOINT && tail) {
          // Every part passes on to the next one all along its length, so the tail bends in one curve
          const along = THREE.MathUtils.clamp(alongTail(tail, spot) - 0.5, 0, TAIL.length - 2);
          const before = Math.min(Math.floor(along), TAIL.length - 3);
          return [
            { joint: joint + before, pull: pull * (1 - (along - before)) },
            { joint: joint + before + 1, pull: pull * (along - before) },
          ];
        }
        if (joint !== 0) return [{ joint, pull }];
        const chest = THREE.MathUtils.smoothstep(spot[1], CHEST.from, CHEST.to);
        return [
          { joint, pull: pull * (1 - chest) },
          { joint: CHEST.joint, pull: pull * chest },
        ];
      })
      .sort((a, b) => b.pull - a.pull)
      .slice(0, 4);
    const total = pulls.reduce((sum, { pull }) => sum + pull, 0);
    pulls.forEach(({ joint, pull }, slot) => {
      joints[i * 4 + slot] = joint;
      weights[i * 4 + slot] = pull / total;
    });
  }
  geometry.setAttribute('skinIndex', new THREE.BufferAttribute(joints, 4));
  return geometry.setAttribute('skinWeight', new THREE.BufferAttribute(weights, 4));
}

/** From the shoulder to the middle of the paw. */
export const ARM_LENGTH = 0.2;
/** Where the paw begins. */
const WRIST = -0.12;
/** Which of the joints of an arm a spot goes along with, if it stretches by them instead: see `stretchJoints`. */
export const stretchJoint = (y: number) => (y >= 0 ? 0 : y > WRIST ? 1 : 2);
/** Has the two joints below an arm's own stretch it, just as `stretchable` does. The last one only moves the paw. */
export function stretchJoints(arm: THREE.Object3D, paw: THREE.Object3D, longer: number) {
  arm.scale.y = 1 - (ARM_LENGTH * longer) / WRIST;
  paw.position.y = -ARM_LENGTH * longer;
}

/** An arm hanging straight down from its shoulder, which sits inside the body. */
export const ARM = stick([0, 0, 0], [0, -ARM_LENGTH, 0.006], 0.06, 0.076);

/** Lets an arm, or what's on it, get twice as long, for reaching. What's above the paw stretches, and the paw stays round. */
export function stretchable(geometry: THREE.BufferGeometry) {
  const position = geometry.getAttribute('position');
  const longer = new Float32Array(position.count * 3);
  for (let i = 0; i < position.count; i++) {
    longer[i * 3 + 1] = -ARM_LENGTH * THREE.MathUtils.clamp(position.getY(i) / WRIST, 0, 1);
  }
  return stretchBy(geometry, longer);
}

/** Stretching it moves every corner by so much. */
export function stretchBy(geometry: THREE.BufferGeometry, longer: THREE.TypedArray) {
  geometry.morphAttributes.position = [new THREE.BufferAttribute(longer, 3)];
  geometry.morphTargetsRelative = true;
  return geometry;
}

function makeArm(side: number) {
  const geometry = sculpt(ARM, [-0.11, -0.31, -0.11], [0.11, 0.09, 0.11], 0.0125);
  measure(geometry, 'side', () => side);
  stretchable(geometry);
  // The line starts where the arm leaves the body
  return measure(geometry, 'fold', (_x, y) => 1 - THREE.MathUtils.smoothstep(-y, 0.0, 0.1));
}

export const SKULL = join(
  0.16,
  ball([0, 0.02, 0], [0.335, 0.262, 0.285]),
  mirrored(ball([0.15, -0.075, 0.02], [0.235, 0.185, 0.252])),
);

/** Where the head ends in a direction from its middle, as if it had no ears, or whatever `field` it is with a hat on. */
export function onHead(direction: THREE.Vector3, field = SKULL) {
  const { x, y, z } = direction;
  let distance = field === SKULL ? 0.5 : 0.75;
  // Coming closer by as much as is certainly free
  for (let i = 0; i < 16; i++) distance -= field(x * distance, y * distance, z * distance);
  return direction.clone().multiplyScalar(distance);
}

type Corners = readonly [Vector, Vector, Vector];

/** The left ear's corners: the base on the crown, the base on the side, and the tip. */
const CAT_EAR: Corners = [
  [0.08, 0.2, 0.02],
  [0.3, 0.09, 0.02],
  [0.286, 0.402, 0.012],
];
const FOX_EAR: Corners = [
  [0.075, 0.2, 0.02],
  [0.305, 0.1, 0.02],
  [0.272, 0.476, 0.005],
];

const RED_PANDA_EAR: Corners = [
  [0.095, 0.2, 0],
  [0.3, 0.095, 0],
  [0.3, 0.372, 0],
];
const RACCOON_EAR: Corners = [
  [0.115, 0.2, 0],
  [0.285, 0.11, 0],
  [0.27, 0.32, 0],
];

/** Where an ear is light: all of its front, and just around its edge. The back is like the rest of the head. */
const lightEdge: Field = (x, y, z) => Math.max(0.335 - (Math.abs(x) + y) * Math.SQRT1_2, -0.012 - z);

/** The same corners, closer to their middle, and so much further out. */
function smaller(corners: Corners, share: number, out: number) {
  const middle = [0, 1, 2].map((axis) => corners.reduce((sum, corner) => sum + (corner[axis] ?? 0), 0) / 3);
  return corners.map((corner) =>
    corner.map((value, axis) => THREE.MathUtils.lerp(middle[axis] ?? 0, value, share) + (axis < 2 ? out : 0)),
  ) as unknown as Corners;
}

const DOG_EAR = join(
  0.05,
  stick([0.23, 0.185, -0.015], [0.385, 0.14, -0.015], 0.055, 0.05),
  // Hanging next to its face, so that it's wide from the front and from the side
  turned(flap([0.43, 0.09, -0.015], [0.445, -0.045, -0.015], 0.072, 0.1, 0.03), [0.435, 0, -0.015], -0.75),
);
const DEER_EAR = join(
  0.02,
  stick([0.26, 0.16, -0.01], [0.4, 0.21, -0.015], 0.048, 0.07, 0.6),
  stick([0.4, 0.21, -0.015], [0.51, 0.252, -0.015], 0.07, 0.02, 0.6),
);
const SHEEP_EAR = stick([0.31, 0.055, -0.01], [0.46, -0.015, 0], 0.046, 0.05, 0.6);
/** Each a stalk with a fringe on both sides. */
const GILLS = join(
  0.016,
  ...(
    [
      [0.3, 0.13, 0.47, 0.25],
      [0.33, 0.03, 0.54, 0.06],
      [0.32, -0.06, 0.5, -0.125],
    ] as const
  ).flatMap(([x, y, toX, toY]) => {
    const [dx, dy] = [toX - x, toY - y];
    const length = Math.hypot(dx, dy);
    const [acrossX, acrossY] = [-dy / length, dx / length];
    const tufts = [0.5, 0.86].flatMap((along, i) =>
      [-1, 1].map((side) => {
        const out = side * (0.04 - i * 0.01);
        return stick(
          [x + dx * (along - 0.1), y + dy * (along - 0.1), -0.02],
          [x + dx * along + acrossX * out, y + dy * along + acrossY * out, -0.02],
          0.026,
          0.024 - i * 0.003,
        );
      }),
    );
    return [stick([x, y, -0.01], [toX, toY, -0.02], 0.036, 0.024), ...tufts];
  }),
);

/** From an ear's inner corner to its outer one, down the side of the skull. */
const EAR_BASE: Vector = [0.92, -0.39, 0];

interface EarShape {
  /** The left one, and how softly it grows out of the head. */
  ear: Field;
  melt: number;
  /** What's soft inside, as far as it's in front of a certain depth. */
  inside: Field;
  front: number;
  /** Below 0 where it has the color of the ears instead of the coat. */
  colored: Field;
  /** Whether it stands off the side of the head, instead of growing out of its top. */
  aside?: boolean;
  joints: readonly EarJoint[];
}

/** Where the left ear bends, from the head to its tip. */
interface EarJoint {
  at: Vector;
  /** What it folds and leans around: the line where it grows out of the head. */
  hinge: Vector;
  /** How far off the skull that is, in metres. */
  off: number;
  /**
   * How far it bends there, in radians. When it hangs all the way down: a bit to the side, turned so that its inside
   * faces there, and folded over that inside, which is the way that doesn't stretch it.
   */
  out: number;
  twist: number;
  fold: number;
  /** When it flops over its inside, for every bit of a swing to the side, and for every bit of leaning back. */
  flop: number;
  swing: number;
  lean: number;
}

/** How far up the inside of a pointed ear starts, from its base to its tip. */
const INSIDE_FROM = 0.3;

/** An ear with three corners, and the same triangle, smaller, on its front. */
function pointedEar(corners: Corners, colored: Field, joints: readonly EarJoint[]): EarShape {
  const middle = [0, 1].map((axis) => corners.reduce((sum, corner) => sum + (corner[axis] ?? 0), 0) / 3);
  const small = corners.map(([x, y]): Vector => {
    return [x + ((middle[0] ?? 0) - x) * 0.37, y + ((middle[1] ?? 0) + 0.015 - y) * 0.37, 0];
  });
  const tip = small[2] ?? [0, 0, 0];
  // The corners at its base are inside the head, and this only starts where the ear comes out of it
  const inner = small.map(([x, y, z]): Vector => {
    return [THREE.MathUtils.lerp(x, tip[0], INSIDE_FROM), THREE.MathUtils.lerp(y, tip[1], INSIDE_FROM), z];
  });
  return {
    ear: wedge(corners, 0.024, 0.15, 0),
    melt: 0.09,
    inside: wedge(inner as unknown as Corners, 0.022, 1, 1),
    front: 0.03,
    colored,
    joints,
  };
}

/** The middle line of a bunny's left ear, from where it leaves the skull, and how each part of it bends. */
const BUNNY_EAR = new THREE.Line3(new THREE.Vector3(0.115, 0.235, -0.012), new THREE.Vector3(0.172, 0.6, -0.034));
const BUNNY_BENDS = [
  [0.45, 0.42, 0.5, 0],
  [0.45, 0.5, 0.12, 0],
  [0, 0.48, 0.12, 0.1],
  [0, 0.42, 0.14, 0.3],
  [0, 0.34, 0.16, 0.42],
  [0, 0.26, 0.18, 0.34],
  [0, 0.18, 0.2, 0.2],
] as const;

/** An ear along that line, as thick as given at even steps. */
function bunnyEar(widths: readonly number[]) {
  const spots = widths.map((_, i) => BUNNY_EAR.at(i / (widths.length - 1), new THREE.Vector3()).toArray());
  const pieces = widths.slice(1).map((width, i) => {
    return stick(spots[i] ?? [0, 0, 0], spots[i + 1] ?? [0, 0, 0], widths[i] ?? width, width, 0.5);
  });
  return join(0.01, ...pieces);
}

/**
 * The soft part inside, a leaf that starts and ends at these parts of the line. Its slope is even all over, which
 * a distance isn't in the middle of something this narrow, and that would give it a wavy edge.
 */
function insideBunnyEar(from: number, to: number, width: number): Field {
  const point = new THREE.Vector3();
  const flat = new THREE.Line3(BUNNY_EAR.start.clone().setZ(0), BUNNY_EAR.end.clone().setZ(0));
  return (x, y) => {
    const along = flat.closestPointToPointParameter(point.set(x, y, 0), false);
    const across = flat.at(along, new THREE.Vector3()).distanceTo(point);
    const part = (along - from) / (to - from);
    return (across ** 2 - width ** 2 * 4 * part * (1 - part)) / (2 * width);
  };
}

interface HeadShape extends EarShape {
  muzzle: Field;
  muzzleMelt: number;
  /** What there's no room for under a hat, and whether that has a color of its own. */
  crown?: { field: Field; melt: number; horns: boolean };
}

/** Lying around the top of the head, on both sides. */
const WOOL = join(
  0.02,
  ...(
    [
      [0, 0.255, 0.105, 0.085],
      [0.115, 0.232, 0.1, 0.08],
      [0.212, 0.175, 0.07, 0.074],
      [0.272, 0.125, -0.02, 0.07],
      [0.065, 0.275, -0.01, 0.09],
      [0.175, 0.235, -0.04, 0.085],
      [0, 0.255, -0.12, 0.085],
      [0.12, 0.215, -0.14, 0.085],
      [0.225, 0.13, -0.13, 0.078],
    ] as const
  ).map(([x, y, z, size]) => ball([x, y, z], [size, size, size])),
);

const WOOL_MELT = 0.012;
export const WOOLLY_SKULL = join(WOOL_MELT, SKULL, mirrored(WOOL));

export const HEADS: Record<Species, HeadShape> = {
  cat: {
    // From a straight line across their base up
    ...pointedEar(CAT_EAR, (x, y) => 0.325 - Math.abs(x) * 0.5 - y, [
      { at: [0.2, 0.17, 0], hinge: EAR_BASE, off: 0, out: 0.2, twist: 0, fold: 0.3, flop: 0, swing: 0.3, lean: 0.5 },
      {
        at: [0.25, 0.28, 0],
        hinge: EAR_BASE,
        off: 0.105,
        out: 0.1,
        twist: 0,
        fold: 1.05,
        flop: 0,
        swing: 0.2,
        lean: 0.2,
      },
    ]),
    muzzle: mirrored(ball([0.035, -0.1, 0.232], [0.075, 0.056, 0.06])),
    muzzleMelt: 0.05,
  },
  fox: {
    // Only the tips
    ...pointedEar(FOX_EAR, (_, y) => 0.375 - y, [
      { at: [0.2, 0.18, 0], hinge: EAR_BASE, off: 0, out: 0.2, twist: 0, fold: 0.3, flop: 0, swing: 0.3, lean: 0.5 },
      {
        at: [0.25, 0.32, 0],
        hinge: EAR_BASE,
        off: 0.135,
        out: 0.1,
        twist: 0,
        fold: 1.05,
        flop: 0,
        swing: 0.2,
        lean: 0.2,
      },
    ]),
    // A snout, and cheeks that end in a point
    muzzle: join(
      0.05,
      stick([0, -0.095, 0.2], [0, -0.112, 0.298], 0.1, 0.062),
      mirrored(stick([0.24, -0.06, 0.02], [0.44, -0.165, 0.01], 0.13, 0.014)),
    ),
    muzzleMelt: 0.1,
  },
  bunny: {
    ear: bunnyEar([0.05, 0.057, 0.064, 0.069, 0.07, 0.066, 0.054]),
    melt: 0.06,
    inside: insideBunnyEar(0.12, 1.06, 0.037),
    front: -0.02,
    colored: (_, y) => 0.3 - y,
    // Over in one soft curve, to hang beside its face
    joints: BUNNY_BENDS.map(([twist, fold, swing, flop], i) => {
      const part = i / BUNNY_BENDS.length;
      const { x, y, z } = BUNNY_EAR.at(part, new THREE.Vector3());
      return {
        at: [x, y, z],
        hinge: [1, 0, 0],
        off: part * BUNNY_EAR.distance(),
        out: 0.1,
        twist,
        fold,
        flop,
        swing,
        lean: swing,
      };
    }),
    muzzle: mirrored(ball([0.043, -0.1, 0.235], [0.074, 0.058, 0.064])),
    muzzleMelt: 0.05,
  },
  bear: {
    ear: ball([0.242, 0.235, 0], [0.108, 0.108, 0.062]),
    melt: 0.05,
    inside: ball([0.248, 0.245, 0], [0.062, 0.062, 0.062]),
    front: 0.01,
    colored: (x, y) => 0.315 - (Math.abs(x) + y) * Math.SQRT1_2,
    joints: [
      { at: [0.22, 0.2, 0], hinge: EAR_BASE, off: 0, out: 0.2, twist: 0, fold: 0.3, flop: 0, swing: 0.3, lean: 0.5 },
    ],
    muzzle: ball([0, -0.105, 0.24], [0.118, 0.085, 0.09]),
    muzzleMelt: 0.04,
  },
  redPanda: {
    // Big, and pointing out to the sides
    ear: wedge(RED_PANDA_EAR, 0.034, 0.1, 0),
    melt: 0.07,
    inside: wedge(smaller(RED_PANDA_EAR, 0.46, 0.022), 0.024, 1, 1),
    front: 0.02,
    colored: lightEdge,
    joints: [
      { at: [0.21, 0.18, 0], hinge: EAR_BASE, off: 0, out: 0.2, twist: 0, fold: 0.4, flop: 0, swing: 0.3, lean: 0.5 },
    ],
    // A short snout between round, fluffy cheeks
    muzzle: join(
      0.05,
      ball([0, -0.1, 0.235], [0.1, 0.072, 0.085]),
      mirrored(stick([0.25, -0.06, 0.02], [0.375, -0.12, 0.01], 0.14, 0.05)),
    ),
    muzzleMelt: 0.07,
  },
  raccoon: {
    ear: wedge(RACCOON_EAR, 0.036, 0.09, 0),
    melt: 0.07,
    inside: wedge(smaller(RACCOON_EAR, 0.5, 0.014), 0.024, 1, 1),
    front: 0.02,
    colored: lightEdge,
    joints: [
      { at: [0.21, 0.18, 0], hinge: EAR_BASE, off: 0, out: 0.2, twist: 0, fold: 0.4, flop: 0, swing: 0.3, lean: 0.5 },
    ],
    // A pointed snout, and tufts on its cheeks
    muzzle: join(
      0.05,
      stick([0, -0.09, 0.2], [0, -0.112, 0.285], 0.1, 0.058),
      mirrored(stick([0.25, -0.06, 0.02], [0.4, -0.135, 0.01], 0.13, 0.024)),
    ),
    muzzleMelt: 0.09,
  },
  monkey: {
    // On the sides, level with its eyes
    ear: ball([0.405, 0.035, -0.02], [0.105, 0.112, 0.05]),
    melt: 0.035,
    inside: ball([0.424, 0.035, 0], [0.06, 0.072, 0.06]),
    front: 0,
    colored: () => 1,
    aside: true,
    joints: [
      {
        at: [0.34, 0.035, 0],
        hinge: [0, -1, 0],
        off: 0,
        out: 0.3,
        twist: 0,
        fold: 0.4,
        flop: 0,
        swing: 0.3,
        lean: 0.4,
      },
    ],
    muzzle: ball([0, -0.118, 0.215], [0.17, 0.1, 0.1]),
    muzzleMelt: 0.05,
  },
  dog: {
    // Out to the side and down, clear of its cheek
    ear: DOG_EAR,
    melt: 0.03,
    inside: () => 1,
    front: 0,
    colored: (x, y, z) => DOG_EAR(x, y, z) - 0.014,
    aside: true,
    joints: [
      {
        at: [0.27, 0.18, -0.01],
        hinge: EAR_BASE,
        off: 0,
        out: 0.12,
        twist: 0,
        fold: 0.1,
        flop: 0,
        swing: 0.45,
        lean: 0.3,
      },
    ],
    muzzle: join(0.04, stick([0, -0.09, 0.2], [0, -0.1, 0.275], 0.115, 0.082)),
    muzzleMelt: 0.05,
  },
  mouse: {
    // Big and round
    ear: flap([0.292, 0.29, -0.01], [0.292, 0.29, -0.01], 0.158, 0.158, 0.033),
    melt: 0.04,
    inside: ball([0.304, 0.31, 0], [0.106, 0.106, 0.106]),
    front: 0,
    colored: () => 1,
    joints: [
      {
        at: [0.21, 0.19, 0],
        hinge: EAR_BASE,
        off: 0,
        out: 0.22,
        twist: 0,
        fold: 0.35,
        flop: 0,
        swing: 0.25,
        lean: 0.5,
      },
    ],
    muzzle: stick([0, -0.09, 0.2], [0, -0.108, 0.292], 0.1, 0.046),
    muzzleMelt: 0.09,
  },
  otter: {
    // Small ones, low on the sides
    ear: ball([0.33, 0.13, -0.02], [0.068, 0.066, 0.045]),
    melt: 0.03,
    inside: ball([0.342, 0.136, 0], [0.038, 0.038, 0.038]),
    front: 0,
    colored: () => 1,
    aside: true,
    joints: [
      { at: [0.28, 0.1, 0], hinge: EAR_BASE, off: 0, out: 0.2, twist: 0, fold: 0.3, flop: 0, swing: 0.3, lean: 0.4 },
    ],
    // Two full cheeks
    muzzle: mirrored(ball([0.062, -0.1, 0.232], [0.098, 0.074, 0.075])),
    muzzleMelt: 0.04,
  },
  deer: {
    // Leaves that point to the side
    ear: DEER_EAR,
    melt: 0.04,
    inside: join(
      0.01,
      stick([0.34, 0.19, 0], [0.4, 0.212, 0], 0.03, 0.036),
      stick([0.4, 0.212, 0], [0.475, 0.24, 0], 0.036, 0.008),
    ),
    front: 0,
    colored: () => 1,
    aside: true,
    joints: [
      { at: [0.28, 0.16, 0], hinge: EAR_BASE, off: 0, out: 0.6, twist: 0, fold: 0.2, flop: 0, swing: 0.4, lean: 0.5 },
    ],
    muzzle: stick([0, -0.09, 0.2], [0, -0.112, 0.29], 0.108, 0.072),
    muzzleMelt: 0.07,
    crown: {
      field: join(
        0.02,
        stick([0.1, 0.2, -0.01], [0.135, 0.345, -0.02], 0.028, 0.025),
        stick([0.135, 0.345, -0.02], [0.125, 0.455, -0.03], 0.025, 0.019),
        stick([0.135, 0.345, -0.02], [0.205, 0.415, -0.01], 0.024, 0.018),
      ),
      melt: 0.015,
      horns: true,
    },
  },
  sheep: {
    // Out to the side, hanging a little
    ear: SHEEP_EAR,
    melt: 0.03,
    inside: join(0.01, stick([0.37, 0.03, 0], [0.44, -0.005, 0], 0.024, 0.026)),
    front: 0,
    colored: (x, y, z) => SHEEP_EAR(x, y, z) - 0.014,
    aside: true,
    joints: [
      { at: [0.32, 0.05, 0], hinge: EAR_BASE, off: 0, out: 0.4, twist: 0, fold: 0.2, flop: 0, swing: 0.45, lean: 0.4 },
    ],
    muzzle: ball([0, -0.1, 0.23], [0.1, 0.072, 0.075]),
    muzzleMelt: 0.05,
    crown: { field: WOOL, melt: WOOL_MELT, horns: false },
  },
  axolotl: {
    // Not ears, but three feathery gills
    ear: GILLS,
    melt: 0.03,
    inside: () => 1,
    front: 0,
    colored: (x, y, z) => GILLS(x, y, z) - 0.012,
    aside: true,
    joints: [
      {
        at: [0.33, 0.03, 0],
        hinge: [0, -1, 0],
        off: 0,
        out: 0.25,
        twist: 0,
        fold: 0.35,
        flop: 0,
        swing: 0.35,
        lean: 0.5,
      },
    ],
    muzzle: ball([0, -0.105, 0.2], [0.17, 0.085, 0.095]),
    muzzleMelt: 0.06,
  },
};

export const earsOf = (species: Species) => HEADS[species].joints;

/** Whether they're on the sides, where no hat covers them. */
export const earsAside = (species: Species) => HEADS[species].aside ?? false;

/** How much further up the ears go than a cat's, in metres. */
export const TALLER: Record<Species, number> = {
  cat: 0,
  fox: 0.07,
  bunny: 0.24,
  bear: 0,
  redPanda: 0,
  raccoon: 0,
  monkey: 0,
  dog: 0,
  mouse: 0.05,
  otter: 0,
  deer: 0.06,
  sheep: 0,
  axolotl: 0,
};
/** The same for hats that go up further than any ears of a cat. */
const TALL_HATS: Partial<Record<Hat, number>> = { party: 0.1, witch: 0.14, chef: 0.06 };
/** How much higher someone is than a cat, in metres. */
export const tallerWith = (species: Species, hat: Hat) => Math.max(TALLER[species], TALL_HATS[hat] ?? 0);

/** Hats that leave the top of a head free, with whatever grows there. */
export const OPEN_HATS = [
  'flowers',
  'party',
  'crown',
  'antennae',
  'sprout',
  'ribbon',
  'tiara',
  'headphones',
  'earmuffs',
  'chef',
] as const satisfies readonly Hat[];
export type OpenHat = (typeof OPEN_HATS)[number];
export const isOpen = (hat: Hat): hat is OpenHat => (OPEN_HATS as readonly Hat[]).includes(hat);
/** Whether there's no room for anything on top of a head. */
export const isCovered = (hat: Hat) => hat !== 'none' && !isOpen(hat);
/** Whether there's wool on top of a head, which is much higher than a skull. */
export const hasWool = (species: Species) => species === 'sheep';
/**
 * Which of the shapes of a hat fits a head: most have only one, and another on wool. A bow sits next to an ear, wherever that is, and
 * what goes over the feet of ears is made for whoever has those.
 */
export type Fit = 'usual' | 'wool' | 'aside' | Species;
const EARS_ON_TOP: ReadonlySet<Species> = new Set(['cat', 'fox', 'redPanda', 'raccoon', 'bear', 'mouse']);
/** Whose ears begin so far ahead and so close to the middle that a band in front of them, or a crown between them, is on their feet. */
const EARS_AHEAD: ReadonlySet<Species> = new Set(['cat', 'fox', 'redPanda', 'raccoon']);
/** What goes over a head from one side to the other, or stands on it, and is made for each of them. */
const OWN_FIT: ReadonlySet<Hat> = new Set(['headphones', 'earmuffs', 'chef']);
const EARS_ASIDE: ReadonlySet<Species> = new Set(['monkey', 'dog', 'otter', 'deer', 'axolotl']);
export function fitOf(hat: Hat, species: Species): Fit {
  if (OWN_FIT.has(hat)) return species;
  if (isOpen(hat) && hasWool(species)) return 'wool';
  if (hat === 'flowers') return EARS_ON_TOP.has(species) ? species : 'usual';
  if (hat !== 'ribbon') return hat !== 'sprout' && isOpen(hat) && EARS_AHEAD.has(species) ? species : 'usual';
  return EARS_ASIDE.has(species) ? 'aside' : species;
}
/** What a hat that leaves the top of a head free lies on. */
export function belowHat(hat: OpenHat, species: Species): Field {
  if (hasWool(species)) return WOOLLY_SKULL;
  return EARS_ON_TOP.has(species) && fitOf(hat, species) === species ? headField(species, true) : SKULL;
}
/** Whether a head looks different then. */
const hasCrown = (species: Species) => HEADS[species].crown !== undefined;
const headKey = (species: Species, bare: boolean) =>
  `${species} head${bare && hasCrown(species) ? ' under a hat' : ''}`;
const bodyKey = (species: Species) => `${species} body`;

/** A head with its ears up, and with what grows on top of it unless that's `bare`. */
export function headField(species: Species, bare: boolean) {
  const { ear, melt, muzzle, muzzleMelt, crown } = HEADS[species];
  const face = join(muzzleMelt, join(melt, SKULL, mirrored(ear)), muzzle);
  return crown && !bare ? join(crown.melt, face, mirrored(crown.field)) : face;
}

/** A head as straps lie on it: with its muzzle, cheeks and wool, but without ears that hang or stand off its sides. */
const grounds = new Map<Species, Field>();
export function groundOf(species: Species): Field {
  let field = grounds.get(species);
  if (!field) {
    const { muzzle, muzzleMelt, aside, crown } = HEADS[species];
    const face = join(muzzleMelt, SKULL, muzzle);
    field = !aside ? headField(species, true) : crown && !crown.horns ? join(0.05, face, mirrored(crown.field)) : face;
    grounds.set(species, field);
  }
  return field;
}

function makeHead(species: Species, bare: boolean) {
  const { inside, front, colored, crown, aside } = HEADS[species];
  const field = headField(species, bare);
  const geometry = sculpt(field, [-0.58, -0.32, -0.36], [0.58, 0.7, 0.42], 0.0145);
  const soft = mirrored(inside);
  const paint = mirrored(colored);
  // Where an ear on the side is off the head, or its colors would go on next to it
  const offHead: Field = (x, y, z) => (aside ? 0.026 - SKULL(x, y, z) : -1);
  const horns = mirrored(crown?.horns && !bare ? crown.field : () => 1);
  measure(
    geometry,
    'zones',
    (x, y, z) => Math.max(soft(x, y, 0), front - z, offHead(x, y, z)),
    (x, y, z) => Math.max(paint(x, y, z), offHead(x, y, z)),
    (x, y, z) => horns(x, y, z) - 0.008,
  );
  bendEars(geometry, HEADS[species]);
  return markFolds(geometry, field);
}

/** How far to each side of a joint its bend goes, in metres off the skull. */
const EAR_BEND = 0.05;

/** Which of the head's joints moves each spot: 0 for the skull, then those of the left ear, and those of the right one. */
function bendEars(geometry: THREE.BufferGeometry, { ear: field, joints: ear, aside }: EarShape) {
  const position = geometry.getAttribute('position');
  const joints = new Uint16Array(position.count * 4);
  const weights = new Float32Array(position.count * 4);
  const { smoothstep } = THREE.MathUtils;
  const [root] = ear;
  if (!root) return;
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    // Whatever sticks out of the top of the skull is an ear, the more the further out
    const off = SKULL(x, y, z);
    const first = x > 0 ? 1 : 1 + ear.length;
    // How much of a spot is past the skull, and past each joint after that
    const past = [
      aside
        ? // One that comes close to the head again further down is told by its own shape
          (1 - smoothstep(field(Math.abs(x), y, z), 0.004, 0.02)) *
          smoothstep(Math.hypot(Math.abs(x) - root.at[0], y - root.at[1]), 0.02, 0.09)
        : smoothstep(off, 0.005, 0.07) * smoothstep(y, root.at[1] - 0.04, root.at[1] + 0.05),
      ...ear.slice(1).map((joint) => smoothstep(off, joint.off - EAR_BEND, joint.off + EAR_BEND)),
    ];
    const pulls = [{ joint: 0, pull: 1 - (past[0] ?? 0) }];
    past.forEach((share, n) =>
      pulls.push({ joint: first + n, pull: Math.min(share, past[0] ?? 0) - (past[n + 1] ?? 0) }),
    );
    const strongest = pulls
      .map(({ joint, pull }) => ({ joint, pull: Math.max(0, pull) }))
      .sort((a, b) => b.pull - a.pull)
      .slice(0, 4);
    const total = strongest.reduce((sum, { pull }) => sum + pull, 0);
    strongest.forEach(({ joint, pull }, slot) => {
      joints[i * 4 + slot] = joint;
      weights[i * 4 + slot] = pull / total;
    });
  }
  geometry.setAttribute('skinIndex', new THREE.BufferAttribute(joints, 4));
  geometry.setAttribute('skinWeight', new THREE.BufferAttribute(weights, 4));
}

/** Where neckwear goes, just under the chin. */
export const NECK_HEIGHT = 0.487;
const NECK: Vector = [0, NECK_HEIGHT, 0.004];

function neckwearField(kind: Exclude<Neckwear, 'none'>): Field {
  const { smoothstep } = THREE.MathUtils;
  const [, y] = NECK;
  switch (kind) {
    case 'collar':
      // A strap: thin, but tall
      return ring([0, y + 0.006, 0.005], [0.139, 0.134], 0.018, 1.7);
    case 'bandana': {
      // A cloth that lies on the chest, in a point, with a fold or two across it
      const tip = y - 0.165;
      const cloth: Field = (x, up, z) => {
        const low = smoothstep(y - up, 0.02, 0.06);
        const fold = 0.005 * Math.sin((up + Math.abs(x) * 0.7) * 52) * low * smoothstep(up, tip + 0.02, tip + 0.08);
        const sheet = Math.abs(TORSO(x, up, z) - 0.03 - fold) - 0.004;
        const edge = Math.max((Math.abs(x) - (up - tip) * 0.86) * 0.76, up - y - 0.01, 0.03 - z);
        return Math.hypot(Math.max(sheet, 0), Math.max(edge, 0)) + Math.min(0, Math.max(sheet, edge)) - 0.006;
      };
      // Tied behind, with both ends to the sides
      const knot = ball([0, y - 0.004, -0.182], [0.027, 0.026, 0.024]);
      const ends = mirrored(stick([0.018, y - 0.004, -0.186], [0.078, y - 0.012, -0.172], 0.011, 0.023, 0.45));
      return join(0.012, ring(NECK, [0.158, 0.148], 0.031), cloth, join(0.008, knot, ends));
    }
    case 'scarf': {
      // The lower turn climbs behind the neck, where it lies in a hood instead of cutting through it
      const lower = ring([0, y - 0.03, 0.013], [0.17, 0.153], 0.038, 0.8);
      const wrap = join(0.015, ring([0, y + 0.014, 0.004], [0.158, 0.148], 0.04, 0.8), (a, b, c) =>
        lower(a, b - 0.03 * smoothstep(-c, -0.02, 0.09), c),
      );
      // Both ends come out of a loop that goes around it, each with a fringe
      const loop = stick([0.068, y + 0.016, 0.158], [0.08, y - 0.048, 0.18], 0.036, 0.04, 0.75);
      const end = (x: number, length: number, z: number, lean: number): Field => {
        const at = (along: number, aside = 0): Vector => [x + along * lean + aside, y - 0.05 - along, z + along * 0.12];
        const cloth = stick(at(0), at(length), 0.03, 0.04, 0.34);
        const fringe = [-0.03, -0.01, 0.01, 0.03].map((aside) =>
          stick(at(length + 0.02, aside), at(length + 0.056, aside * 1.15), 0.0095, 0.0085, 0.9),
        );
        return (a, b, c) => Math.min(cloth(a, b, c), ...fringe.map((one) => one(a, b, c)));
      };
      return join(0.006, wrap, loop, end(0.092, 0.105, 0.183, 0.2), end(0.05, 0.07, 0.178, -0.18));
    }
    case 'bow': {
      const loop = stick([0.022, y - 0.03, 0.172], [0.098, y - 0.024, 0.176], 0.02, 0.054, 0.55);
      // Where the knot gathers the cloth
      const folded = [0.3, -0.3].reduce<Field>(
        (left, angle) =>
          cut(0.006, left, stick([0.024, y - 0.03, 0.196], [0.082, y - 0.029 + 0.062 * angle, 0.212], 0.009, 0.004)),
        loop,
      );
      const middle = ball([0, y - 0.03, 0.182], [0.028, 0.034, 0.03]);
      return join(0.006, ring(NECK, [0.132, 0.127], 0.021), mirrored(folded), middle);
    }
  }
}

function makeNeckwear(kind: Exclude<Neckwear, 'none'>) {
  const { smoothstep } = THREE.MathUtils;
  const field = neckwearField(kind);
  // The edge of a cloth is so thin that it has teeth like a saw otherwise
  const cell = kind === 'bandana' ? 0.0055 : 0.008;
  const geometry = sculpt(field, [-0.26, 0.24, -0.24], [0.26, 0.6, 0.3], cell);
  markLine(geometry, field, OUTLINE_WIDTH);
  // No line along the side that faces the neck, where it would only peek out. What hangs down from there has one all around.
  const folds = geometry.getAttribute('fold');
  const position = geometry.getAttribute('position');
  const normal = geometry.getAttribute('normal');
  for (let i = 0; i < position.count; i++) {
    const [x, z] = [position.getX(i), position.getZ(i)];
    const outward = (x * normal.getX(i) + z * normal.getZ(i)) / Math.hypot(x, z);
    const isAround = smoothstep(position.getY(i), NECK_HEIGHT - 0.075, NECK_HEIGHT - 0.045);
    if (Math.hypot(x, z) > 0.2) continue;
    folds.setX(i, Math.max(folds.getX(i), isAround * (1 - smoothstep(outward, 0.1, 0.6))));
  }
  return geometry;
}

/** Where the bell hangs from the collar. It swings around this point. */
export const BELL: Vector = [0, NECK[1] - 0.012, 0.158];
/** The middle of the bell, from there. */
export const BELL_MIDDLE: Vector = [0, -0.042, 0.016];

function makeBell() {
  return markFolds(new THREE.SphereGeometry(0.05, 40, 28).translate(...BELL_MIDDLE), () => 1);
}

/** Evenly spread directions, enough to find what sticks out of a shape. */
const DIRECTIONS = Array.from({ length: 160 }, (_, i) => {
  const y = 1 - (2 * i + 1) / 160;
  const angle = i * Math.PI * (3 - Math.sqrt(5));
  const width = Math.sqrt(1 - y * y);
  return new THREE.Vector3(Math.cos(angle) * width, y, Math.sin(angle) * width);
});

/** The spots of a shape that touch the ground first, whichever way it's turned. */
function outermost(spots: THREE.Vector3[]) {
  const found = DIRECTIONS.map((direction) =>
    spots.reduce((best, spot) => (spot.dot(direction) > best.dot(direction) ? spot : best)),
  );
  return [...new Set(found)];
}

function spotsOf(geometry: THREE.BufferGeometry) {
  const position = geometry.getAttribute('position');
  return Array.from({ length: position.count }, (_, i) => new THREE.Vector3().fromBufferAttribute(position, i));
}

/** What a character can lie on, seen from the joint that moves it. The tail bends too much to lie on. */
function makeTouching() {
  // Close enough for the others: only their ears and noses are different
  const body = catShapes.body('cat');
  const skin = spotsOf(body);
  const joints = body.getAttribute('skinIndex');
  const skinOf = (index: number, joint: Vector) =>
    skin.filter((_, i) => joints.getX(i) === index).map((spot) => spot.sub(new THREE.Vector3(...joint)));
  return {
    hips: outermost(skinOf(0, JOINTS.hips)),
    chest: outermost(skinOf(CHEST.joint, JOINTS.chest)),
    leftLeg: outermost(skinOf(4, JOINTS.leftLeg)),
    rightLeg: outermost(skinOf(5, JOINTS.rightLeg)),
    head: outermost(spotsOf(catShapes.head('cat'))),
    leftArm: outermost(spotsOf(catShapes.leftArm)),
    rightArm: outermost(spotsOf(catShapes.rightArm)),
  };
}

/** Shapes every cat shares, each made when it's first needed. */
class CatShapes {
  private made = new Map<string, THREE.BufferGeometry>();
  private spots: ReturnType<typeof makeTouching> | null = null;

  private get(key: string, make: () => THREE.BufferGeometry) {
    let geometry = this.made.get(key);
    if (!geometry) this.made.set(key, (geometry = make()));
    return geometry;
  }

  /** `bare` for what fits under a hat. */
  head(species: Species, bare = false) {
    return this.get(headKey(species, bare), () => makeHead(species, bare));
  }

  body(species: Species) {
    return this.get(bodyKey(species), () => makeBody(species));
  }

  /** Whether an animal is made already. */
  has(species: Species, bare: boolean) {
    return this.made.has(headKey(species, bare)) && this.made.has(bodyKey(species));
  }

  /** Takes in a shape that was made elsewhere, unless it's here by now. */
  keep(key: string, geometry: THREE.BufferGeometry) {
    this.get(key, () => geometry);
  }

  /** The parts of every animal, and how to make each. */
  animals() {
    return SPECIES.flatMap((species) => [
      { key: headKey(species, false), make: () => makeHead(species, false) },
      { key: bodyKey(species), make: () => makeBody(species) },
      ...(hasCrown(species) ? [{ key: headKey(species, true), make: () => makeHead(species, true) }] : []),
    ]);
  }

  get leftArm() {
    return this.get('leftArm', () => makeArm(1));
  }

  get rightArm() {
    return this.get('rightArm', () => makeArm(-1));
  }

  get bell() {
    return this.get('bell', makeBell);
  }

  get touching() {
    return (this.spots ??= makeTouching());
  }

  neckwear(kind: Exclude<Neckwear, 'none'>) {
    return this.get(kind, () => makeNeckwear(kind));
  }

  dispose() {
    for (const geometry of this.made.values()) geometry.dispose();
    this.made.clear();
  }
}

export const catShapes = new CatShapes();
