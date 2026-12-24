import * as THREE from 'three';

import type { Neckwear } from '@campfire/shared';

import { ball, carve, join, measure, mirrored, ring, sculpt, stick, type Field, type Vector } from './sculpt';

/**
 * The cat's shape, in metres, standing on y = 0 and looking along +z. The body is one skin over these
 * joints. The head, which never bends, is a shape of its own around its middle.
 */

/** Where each joint sits while the cat is sculpted. */
export const JOINTS = {
  hips: [0, 0.2, 0],
  head: [0, 0.795, 0.01],
  leftArm: [0.125, 0.425, 0],
  rightArm: [-0.125, 0.425, 0],
  leftLeg: [0.1, 0.18, 0],
  rightLeg: [-0.1, 0.18, 0],
} as const satisfies Record<string, Vector>;

/** The tail's joints, from its root to its tip. */
export const TAIL: readonly Vector[] = [
  [0, 0.17, -0.12],
  [0, 0.17, -0.25],
  [0, 0.24, -0.36],
  [0, 0.36, -0.41],
  [0, 0.48, -0.4],
];
const TAIL_WIDTHS = [0.045, 0.055, 0.068, 0.08, 0.062];

const HAND: Vector = [0.3, 0.262, 0.015];
/** How far the arms are held out while the cat is sculpted, as an angle from straight down. */
export const ARM_REST = Math.atan2(HAND[0] - JOINTS.leftArm[0], JOINTS.leftArm[1] - HAND[1]);

const torso = join(0.12, ball([0, 0.26, 0], [0.198, 0.165, 0.17]), ball([0, 0.42, 0], [0.142, 0.15, 0.128]));
const arm = stick(JOINTS.leftArm, HAND, 0.054, 0.076);
const leg = join(
  0.05,
  stick(JOINTS.leftLeg, [0.103, 0.09, 0.005], 0.088, 0.084),
  ball([0.105, 0.068, 0.03], [0.09, 0.058, 0.112]),
);
const tail = TAIL.slice(1).map((joint, i) =>
  stick(TAIL[i] ?? joint, joint, TAIL_WIDTHS[i] ?? 0, TAIL_WIDTHS[i + 1] ?? 0),
);

/** The parts of the skin, by the joint that moves them. */
const SKIN: [joint: number, field: Field][] = [
  [0, torso],
  [2, arm],
  [3, (x, y, z) => arm(-x, y, z)],
  [4, leg],
  [5, (x, y, z) => leg(-x, y, z)],
  ...tail.map((field, i): [number, Field] => [6 + i, field]),
];

function makeBody() {
  const field = join(0.05, torso, mirrored(arm), mirrored(leg), join(0.02, ...tail));
  const geometry = sculpt(field, [-0.42, -0.03, -0.53], [0.42, 0.62, 0.22], 0.0165);

  // Every spot follows the joints it's closest to, so the skin bends softly between them
  const position = geometry.getAttribute('position');
  const joints = new Uint16Array(position.count * 4);
  const weights = new Float32Array(position.count * 4);
  for (let i = 0; i < position.count; i++) {
    const spot: Vector = [position.getX(i), position.getY(i), position.getZ(i)];
    const pulls = SKIN.map(([joint, part]) => ({ joint, pull: Math.exp(-Math.max(0, part(...spot)) / 0.014) }))
      .sort((a, b) => b.pull - a.pull)
      .slice(0, 4);
    const total = pulls.reduce((sum, { pull }) => sum + pull, 0);
    pulls.forEach(({ joint, pull }, slot) => {
      joints[i * 4 + slot] = joint;
      weights[i * 4 + slot] = pull / total;
    });
  }
  geometry.setAttribute('skinIndex', new THREE.BufferAttribute(joints, 4));
  geometry.setAttribute('skinWeight', new THREE.BufferAttribute(weights, 4));

  const paw: Field = (x, y, z) =>
    Math.min(y - 0.085, Math.hypot(Math.abs(x) - HAND[0], y - HAND[1], z - HAND[2]) - 0.1);
  const tailTip: Field = (_x, y, z) => (z < -0.3 ? 0.4 - y : 0.2);
  measure(
    geometry,
    'zones',
    // The belly, up to the chin
    join(0.08, ball([0, 0.25, 0.17], [0.125, 0.15, 0.1]), ball([0, 0.42, 0.14], [0.085, 0.13, 0.08])),
    (x, y, z) => Math.min(paw(x, y, z), tailTip(x, y, z)),
    // Bands over the back, arms and tail
    (x, y, z) => {
      if (z < -0.2) return Math.abs(((y - z * 0.9 + 0.04) % 0.13) - 0.065) - 0.02;
      if (Math.abs(x) > 0.19 && y > 0.2) return Math.abs(((Math.abs(x) - y * 0.75 + 0.5) % 0.085) - 0.0425) - 0.013;
      return Math.max(z + 0.02, Math.abs(((y + Math.abs(x) * 0.35) % 0.11) - 0.055) - 0.017);
    },
    // Three big spots
    (x, y, z) =>
      Math.min(
        ball([0.17, 0.3, -0.06], [0.13, 0.12, 0.15])(x, y, z),
        ball([-0.12, 0.14, 0.02], [0.11, 0.13, 0.15])(x, y, z),
        ball([-0.31, 0.25, 0], [0.1, 0.1, 0.12])(x, y, z),
        ball([0, 0.33, -0.4], [0.12, 0.1, 0.12])(x, y, z),
      ),
  );
  return geometry;
}

function makeHead() {
  const skull = join(
    0.16,
    ball([0, 0.02, 0], [0.335, 0.262, 0.285]),
    mirrored(ball([0.15, -0.075, 0.02], [0.235, 0.185, 0.252])),
  );
  const ear = stick([0.185, 0.13, 0.085], [0.284, 0.366, 0.035], 0.15, 0.036, 0.6);
  // Pressed in only a little, or the outline would show inside it
  const hollow = stick([0.205, 0.225, 0.2], [0.275, 0.33, 0.115], 0.06, 0.02, 0.62);
  const muzzle = mirrored(ball([0.035, -0.1, 0.232], [0.075, 0.056, 0.06]));
  const solid = join(0.05, join(0.15, skull, mirrored(ear)), muzzle);
  const geometry = sculpt(carve(0.04, solid, mirrored(hollow)), [-0.46, -0.32, -0.36], [0.46, 0.48, 0.36], 0.0145);

  const pink = mirrored(stick([0.212, 0.232, 0], [0.281, 0.352, 0], 0.056, 0.008));
  return measure(
    geometry,
    'zones',
    (x, y, z) => (z > 0.03 ? pink(x, y, 0) : 0.1),
    // The ears, from a straight line across their base up
    (x, y) => 0.325 - Math.abs(x) * 0.5 - y,
  );
}

/** Where neckwear goes, just under the chin. */
const NECK: Vector = [0, 0.487, 0.004];

function makeNeckwear(kind: Exclude<Neckwear, 'none'>) {
  const [, y] = NECK;
  const low: Vector = [-0.26, 0.24, -0.24];
  const high: Vector = [0.26, 0.6, 0.3];
  switch (kind) {
    case 'collar':
      return sculpt(ring(NECK, [0.146, 0.134], 0.026, 1.15), low, high, 0.008);
    case 'bandana': {
      const cloth = stick([0, y - 0.015, 0.138], [0, y - 0.155, 0.206], 0.098, 0.012, 0.3);
      const knot = mirrored(stick([0.01, y, -0.15], [0.06, y - 0.055, -0.185], 0.022, 0.026, 0.6));
      return sculpt(join(0.035, ring(NECK, [0.15, 0.138], 0.032), cloth, knot), low, high, 0.008);
    }
    case 'scarf': {
      const wrap = join(
        0.015,
        ring([0, y + 0.014, 0.004], [0.158, 0.148], 0.04, 0.8),
        ring([0, y - 0.03, 0.008], [0.17, 0.158], 0.038, 0.8),
      );
      const end = stick([0.075, y - 0.035, 0.175], [0.1, y - 0.19, 0.198], 0.042, 0.05, 0.5);
      return sculpt(join(0.012, wrap, end), low, high, 0.008);
    }
    case 'bow': {
      const loop = mirrored(stick([0.022, y - 0.03, 0.168], [0.098, y - 0.024, 0.172], 0.02, 0.054, 0.55));
      const middle = ball([0, y - 0.03, 0.175], [0.03, 0.034, 0.028]);
      return sculpt(join(0.01, ring(NECK, [0.146, 0.134], 0.02), loop, middle), low, high, 0.008);
    }
  }
}

/** Shapes every cat shares, each made when it's first needed. */
class CatShapes {
  private made = new Map<string, THREE.BufferGeometry>();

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

  get bell() {
    return this.get('bell', () => new THREE.SphereGeometry(0.036, 24, 16).translate(0, NECK[1] - 0.045, 0.18));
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
