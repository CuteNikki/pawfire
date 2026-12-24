import * as THREE from 'three';

import type { Neckwear } from '@campfire/shared';

import {
  ball,
  cut,
  join,
  markFolds,
  measure,
  mirrored,
  ring,
  sculpt,
  stick,
  wedge,
  type Field,
  type Vector,
} from './sculpt';

/**
 * The cat's shape, in metres, standing on y = 0 and looking along +z. The body is one skin over these
 * joints. The head and the arms never bend, and are shapes of their own.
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
const TAIL_WIDTHS = [0.045, 0.055, 0.068, 0.08, 0.062];

const torso = join(
  0.04,
  join(0.12, ball([0, 0.26, 0], [0.198, 0.165, 0.17]), ball([0, 0.42, 0], [0.142, 0.15, 0.128])),
  // The neck, up into the head
  stick([0, 0.42, 0.003], [0, 0.6, 0.003], 0.118, 0.118),
);
const leg = join(
  0.05,
  stick(JOINTS.leftLeg, [0.103, 0.105, 0.005], 0.088, 0.084),
  ball([0.105, 0.077, 0.03], [0.09, 0.058, 0.112]),
);
/** The tail's middle line in short pieces, as a curve through its joints. `along` counts joints from its root. */
const TAIL_LINE = (() => {
  const curve = new THREE.CatmullRomCurve3(TAIL.map((joint) => new THREE.Vector3(...joint)));
  const pieces = 12;
  return Array.from({ length: pieces + 1 }, (_, i) => {
    const along = (i / pieces) * (TAIL.length - 1);
    const from = Math.min(Math.floor(along), TAIL.length - 2);
    const width = THREE.MathUtils.lerp(TAIL_WIDTHS[from] ?? 0, TAIL_WIDTHS[from + 1] ?? 0, along - from);
    return { spot: curve.getPoint(i / pieces), along, width };
  });
})();
const tail = TAIL_LINE.slice(1).map((end, i) => {
  const start = TAIL_LINE[i] ?? end;
  return stick(start.spot.toArray(), end.spot.toArray(), start.width, end.width);
});

/** How high up the round paws are cut off, for flat soles to stand on. */
export const SOLES = 0.022;

/** The chest's place among the joints, and between which heights the belly turns into it. */
const CHEST = { joint: 6, from: 0.23, to: 0.43 };

/** The first of the tail's joints. */
const TAIL_JOINT = 7;

/** Where along the tail a spot is, counted in parts from its root. */
function alongTail(spot: Vector) {
  const point = new THREE.Vector3(...spot);
  let [sum, total] = [0, 0];
  for (const [i, end] of TAIL_LINE.slice(1).entries()) {
    const start = TAIL_LINE[i] ?? end;
    const line = new THREE.Line3(start.spot, end.spot);
    const part = line.closestPointToPointParameter(point, true);
    // Close to a corner both pieces have a say, or there would be a crease
    const pull = Math.exp(-line.at(part, new THREE.Vector3()).distanceTo(point) / 0.012);
    sum += THREE.MathUtils.lerp(start.along, end.along, part) * pull;
    total += pull;
  }
  return total > 0 ? sum / total : 0;
}

/** The parts of the skin, by the joint that moves them. */
/** The body without its tail, for clothes. */
export const BODY = join(0.05, torso, mirrored(leg));

const SKIN: [joint: number, field: Field][] = [
  [0, torso],
  [4, leg],
  [5, (x, y, z) => leg(-x, y, z)],
  [TAIL_JOINT, join(0.01, ...tail)],
];

function makeBody() {
  const whole = join(0.05, torso, mirrored(leg), join(0.05, ...tail));
  const field = cut(0.012, whole, (_x, y) => y - SOLES);
  const geometry = bend(sculpt(field, [-0.46, -0.03, -0.55], [0.46, 0.75, 0.22], 0.0165), SKIN);

  markFolds(geometry, field);
  // No line inside the neckwear, where it would only peek out
  const position = geometry.getAttribute('position');
  const folds = geometry.getAttribute('fold');
  for (let i = 0; i < position.count; i++) {
    folds.setX(i, Math.max(folds.getX(i), THREE.MathUtils.smoothstep(position.getY(i), 0.46, 0.5)));
  }
  return geometry;
}

/** Clothes follow the same joints as what's below them, but not the tail that comes out of them. */
export const bendWithBody = (geometry: THREE.BufferGeometry) => bend(geometry, SKIN.slice(0, 3));

function bend(geometry: THREE.BufferGeometry, skin: typeof SKIN) {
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
        if (joint === TAIL_JOINT) {
          // Every part passes on to the next one all along its length, so the tail bends in one curve
          const along = THREE.MathUtils.clamp(alongTail(spot) - 0.5, 0, TAIL.length - 2);
          const before = Math.min(Math.floor(along), TAIL.length - 3);
          return [
            { joint: joint + before, pull: pull * (1 - (along - before)) },
            { joint: joint + before + 1, pull: pull * (along - before) },
          ];
        }
        if (joint > 0) return [{ joint, pull }];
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

/** An arm hanging straight down from its shoulder, which sits inside the body. */
export const ARM = stick([0, 0, 0], [0, -ARM_LENGTH, 0.006], 0.06, 0.076);

/** Lets an arm, or what's on it, get twice as long, for reaching. What's above the paw stretches, and the paw stays round. */
export function stretchable(geometry: THREE.BufferGeometry) {
  const position = geometry.getAttribute('position');
  const longer = new Float32Array(position.count * 3);
  for (let i = 0; i < position.count; i++) {
    longer[i * 3 + 1] = -ARM_LENGTH * THREE.MathUtils.clamp(position.getY(i) / WRIST, 0, 1);
  }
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

function makeHead() {
  const ear = wedge(EAR, 0.024, 0.15, 0);
  const muzzle = mirrored(ball([0.035, -0.1, 0.232], [0.075, 0.056, 0.06]));
  const field = join(0.05, join(0.09, SKULL, mirrored(ear)), muzzle);
  const geometry = sculpt(field, [-0.46, -0.32, -0.36], [0.46, 0.5, 0.36], 0.0145);

  // The same triangle, smaller, on the front
  const middle = [0, 1].map((axis) => EAR.reduce((sum, corner) => sum + (corner[axis] ?? 0), 0) / 3);
  const inner = EAR.map(([x, y]) => [x + ((middle[0] ?? 0) - x) * 0.44, y + ((middle[1] ?? 0) + 0.015 - y) * 0.44, 0]);
  const pink = mirrored(wedge(inner as unknown as typeof EAR, 0.022, 1, 1));
  measure(
    geometry,
    'zones',
    (x, y, z) => (z > 0.03 ? pink(x, y, 0) : 0.1),
    // The ears, from a straight line across their base up
    (x, y) => 0.325 - Math.abs(x) * 0.5 - y,
  );
  return markFolds(geometry, field);
}

/** The left ear's corners: the base on the crown, the base on the side, and the tip. */
const EAR = [
  [0.08, 0.2, 0.02],
  [0.3, 0.09, 0.02],
  [0.286, 0.402, 0.012],
] as const satisfies [Vector, Vector, Vector];

/** Where neckwear goes, just under the chin. */
export const NECK_HEIGHT = 0.487;
const NECK: Vector = [0, NECK_HEIGHT, 0.004];

function neckwearField(kind: Exclude<Neckwear, 'none'>): Field {
  const [, y] = NECK;
  switch (kind) {
    case 'collar':
      // A strap: thin, but tall
      return ring([0, y + 0.006, 0.005], [0.139, 0.134], 0.018, 1.7);
    case 'bandana': {
      const cloth = stick([0, y - 0.015, 0.138], [0, y - 0.155, 0.206], 0.098, 0.012, 0.3);
      const knot = mirrored(stick([0.01, y, -0.15], [0.06, y - 0.055, -0.185], 0.022, 0.026, 0.6));
      return join(0.035, ring(NECK, [0.15, 0.138], 0.032), cloth, knot);
    }
    case 'scarf': {
      const wrap = join(
        0.015,
        ring([0, y + 0.014, 0.004], [0.158, 0.148], 0.04, 0.8),
        ring([0, y - 0.03, 0.008], [0.17, 0.158], 0.038, 0.8),
      );
      const end = stick([0.075, y - 0.035, 0.175], [0.1, y - 0.19, 0.198], 0.042, 0.05, 0.5);
      return join(0.012, wrap, end);
    }
    case 'bow': {
      const loop = mirrored(stick([0.022, y - 0.03, 0.172], [0.098, y - 0.024, 0.176], 0.02, 0.054, 0.55));
      const middle = ball([0, y - 0.03, 0.179], [0.03, 0.034, 0.028]);
      return join(0.01, ring(NECK, [0.132, 0.127], 0.021), loop, middle);
    }
  }
}

function makeNeckwear(kind: Exclude<Neckwear, 'none'>) {
  const field = neckwearField(kind);
  const geometry = sculpt(field, [-0.26, 0.24, -0.24], [0.26, 0.6, 0.3], 0.008);
  markFolds(geometry, join(0.001, field, torso));
  // No line along the side that faces the neck, where it would only peek out
  const folds = geometry.getAttribute('fold');
  const position = geometry.getAttribute('position');
  const normal = geometry.getAttribute('normal');
  for (let i = 0; i < position.count; i++) {
    const [x, z] = [position.getX(i), position.getZ(i)];
    const outward = (x * normal.getX(i) + z * normal.getZ(i)) / Math.hypot(x, z);
    if (Math.hypot(x, z) > 0.2) continue;
    folds.setX(i, Math.max(folds.getX(i), 1 - THREE.MathUtils.smoothstep(outward, 0.1, 0.6)));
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

/** What the cat can lie on, seen from the joint that moves it. The tail bends too much to lie on. */
function makeTouching() {
  const skin = spotsOf(catShapes.body);
  const joints = catShapes.body.getAttribute('skinIndex');
  const skinOf = (index: number, joint: Vector) =>
    skin.filter((_, i) => joints.getX(i) === index).map((spot) => spot.sub(new THREE.Vector3(...joint)));
  return {
    hips: outermost(skinOf(0, JOINTS.hips)),
    chest: outermost(skinOf(CHEST.joint, JOINTS.chest)),
    leftLeg: outermost(skinOf(4, JOINTS.leftLeg)),
    rightLeg: outermost(skinOf(5, JOINTS.rightLeg)),
    head: outermost(spotsOf(catShapes.head)),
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

  get head() {
    return this.get('head', makeHead);
  }

  get body() {
    return this.get('body', makeBody);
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
