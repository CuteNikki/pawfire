import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { GLASSES, type Glasses } from '@campfire/shared';

import { onHead } from './cat-shapes';
import { CREAM, INK, piece, thinLine, towards, wire } from './sewing';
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
/** How far off the fur the middle of a wire that lies on it is. */
const ON_FUR = 0.0075;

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

function make(kind: Exclude<Glasses, 'none'>) {
  const edge = EDGES[kind];
  const pieces: THREE.BufferGeometry[] = [];
  const inner: THREE.Vector3[] = [];
  const temples: THREE.Vector3[][] = [];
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
    // Along the side of the head, and lower behind it, where hats end
    const temple = [outermost, spot(side, 60, -2, 0.019), spot(side, 78, 1, 0.01), spot(side, 98, 1, ON_FUR)];
    temples.push([...temple, spot(side, 122, -3, ON_FUR), spot(side, 150, -10, ON_FUR)]);
  }
  // One wire all around the head: ends would lie on the fur with nothing to hold on to, as most ears are on top
  const [from, to] = temples as [THREE.Vector3[], THREE.Vector3[]];
  pieces.push(piece(wire([...from, spot(1, 180, -13, ON_FUR), ...to.reverse()], WIRE * 0.85, false, 44), 'plain'));
  const [right, left] = inner as [THREE.Vector3, THREE.Vector3];
  const over = right.clone().lerp(left, 0.5);
  over.set(0, over.y + 0.012, onHead(towards(0, -3)).z + 0.02);
  pieces.push(piece(wire([right, over, left], WIRE, false, 12), 'plain'));
  return mergeGeometries(pieces);
}

export const glassesShape = (kind: Exclude<Glasses, 'none'>) => once(`${kind} glasses`, () => make(kind));
export const glassesTasks = () => GLASSES.flatMap((kind) => (kind === 'none' ? [] : [() => glassesShape(kind)]));
