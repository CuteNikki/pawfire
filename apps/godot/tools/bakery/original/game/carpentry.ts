import * as THREE from 'three';

import { between } from '@campfire/shared';

import { WOOD } from './decks';
import { painted } from './painted';
import { trunk } from './wood';

/** What shelters are built from: everything they stand on goes this far into the ground, for uneven spots, in metres. */
export const DEEP = 0.5;
export const BEAM = 0.13;
const SEAT = 0.06;
/** Half of what's left open between two planks that meet at an angle. */
const JOINT = 0.012;

export type Size = readonly [x: number, y: number, z: number];

/** One color all over, without what's for pictures on it, which round logs don't have either. */
export const wooden = (geometry: THREE.BufferGeometry, color: THREE.ColorRepresentation) =>
  painted(geometry.deleteAttribute('uv'), color);

/** A color of its own for every corner of it. */
export function colored(geometry: THREE.BufferGeometry, colorAt: (spot: THREE.Vector3, index: number) => THREE.Color) {
  const position = geometry.getAttribute('position');
  const colors = new Float32Array(position.count * 3);
  const spot = new THREE.Vector3();
  for (let i = 0; i < position.count; i++) colorAt(spot.fromBufferAttribute(position, i), i).toArray(colors, i * 3);
  geometry.deleteAttribute('uv');
  return geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
}

/** Turned around the middle by `turn` in the end. */
export const box = (size: Size, at: Size, color: THREE.ColorRepresentation, turn = 0) =>
  wooden(new THREE.BoxGeometry(...size).translate(...at).rotateY(turn), color);

/**
 * One that leans, going `lean` metres along z on its way up. Its ends are cut level, so they lie flat on the floor and
 * against what they hold up, instead of a corner poking through as with a box that's turned.
 */
export const leaning = (size: Size, lean: number, at: Size, color: THREE.ColorRepresentation) =>
  wooden(
    new THREE.BoxGeometry(...size)
      .applyMatrix4(new THREE.Matrix4().makeShear(0, 0, 0, lean / size[1], 0, 0))
      .translate(...at),
    color,
  );

/** A plank between `near` and `far` from the middle, cut to meet the next of as many `sides` as go around it. */
export function sidePlank(
  sides: number,
  { near, far, top }: { near: number; far: number; top: number },
  color: THREE.ColorRepresentation,
  turn: number,
) {
  const plank = new THREE.BoxGeometry(1, SEAT, far - near).translate(0, top - SEAT / 2, (near + far) / 2);
  const position = plank.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const away = position.getZ(i) > (near + far) / 2 ? far : near;
    position.setX(i, Math.sign(position.getX(i)) * (away * Math.tan(Math.PI / sides) - JOINT));
  }
  plank.computeVertexNormals();
  return wooden(plank.rotateY(turn), color);
}

/** A slightly different color every time. */
export const shaded = (random: () => number, color: string, least = 0.88, most = 1.1) =>
  new THREE.Color(color).multiplyScalar(between(random, least, most));
export const plankColor = (random: () => number) => shaded(random, WOOD.light);

/** A round post out of the ground, up to `top`. */
export const post = (seed: number, x: number, z: number, top: number, radius: number) =>
  trunk({ length: top + DEEP, radius, seed, taper: 0.12, bend: 0.02, sides: 8 })
    .rotateZ(Math.PI / 2)
    .translate(x, (top - DEEP) / 2, z);

interface Seat {
  half: number;
  /** Half of how far it goes from its front to its back. */
  depth: number;
  height: number;
  /** How high what it stands on is. */
  from: number;
  /** One side of as many around the middle: its ends are cut to meet those of the next ones, rather than run into them. */
  sides?: number;
}

/** A bench out of two planks and two legs, `away` from the middle and turned around that. */
export function bench(
  random: () => number,
  { half, depth, height, from, sides }: Seat,
  away: number,
  turn = 0,
): THREE.BufferGeometry[] {
  const leg = height - SEAT - from;
  const wide = depth - 0.02;
  return [-1, 1].flatMap((side) => {
    const at = away + (side * depth) / 2;
    return [
      sides
        ? sidePlank(sides, { near: at - wide / 2, far: at + wide / 2, top: height }, plankColor(random), turn)
        : box([half * 2, SEAT, wide], [0, height - SEAT / 2, at], plankColor(random), turn),
      box([0.09, leg, depth * 2 - 0.1], [side * (half - 0.2), from + leg / 2, away], WOOD.dark, turn),
    ];
  });
}

/** Two boards to lean on. */
export const backrest = (random: () => number, half: number, from: number, away: number, turn = 0) =>
  [0.28, 0.5].map((up, i) =>
    wooden(
      new THREE.BoxGeometry(half * 2, 0.13, 0.05)
        .rotateZ(i ? 0.006 : -0.008)
        .translate(0, from + up, away)
        .rotateY(turn),
      plankColor(random),
    ),
  );
