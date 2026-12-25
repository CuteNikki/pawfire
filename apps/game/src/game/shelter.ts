import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, SHELTER } from '@campfire/shared';

import { WOOD } from './decks';
import { painted } from './painted';
import { seeThrough, type Air } from './scatter';
import { snowy } from './settled';
import { makeOutline, outlined, toon } from './toon';
import { BARK } from './trees';
import { trunk } from './wood';

const ROOF = '#a8573f';
/** The roof gives way to the player from this many metres in front of them on, and its lines a little further around. */
const CLEARS = { closest: 1, wider: 0.02 };
/** Rows of boards on each side of the roof, how many there are in one, how thick they are, and how far they overlap. */
const BOARDS = { rows: 6, across: 7, thick: 0.05, over: 0.07 };
/** Posts go this far into the ground, for uneven spots, in metres. */
const DEEP = 0.5;
const BEAM = 0.13;
const SEAT = 0.06;

const { half, depth, ridge, eaves, floor, posts, bench, step: ahead } = SHELTER;
const SLOPE = Math.hypot(half, ridge - eaves);
const TILT = Math.atan2(ridge - eaves, half);
/** How high the underside of the roof is, so far from its middle. */
const under = (x: number) => ridge - ((ridge - eaves) * Math.abs(x)) / half;

/** Without what's for pictures on it, which round logs don't have either. */
const wooden = (geometry: THREE.BufferGeometry, color: THREE.ColorRepresentation) =>
  painted(geometry.deleteAttribute('uv'), color);

type Size = readonly [x: number, y: number, z: number];
const box = (size: Size, at: Size, color: THREE.ColorRepresentation) =>
  wooden(new THREE.BoxGeometry(...size).translate(...at), color);

/** Rows of short boards, each lying on the one below it, and a cap over the ridge. */
function makeRoof(random: () => number) {
  const parts: THREE.BufferGeometry[] = [];
  const shade = () => new THREE.Color(ROOF).multiplyScalar(between(random, 0.86, 1.12));
  const long = SLOPE / BOARDS.rows;
  const wide = (depth * 2) / BOARDS.across;
  for (const side of [-1, 1]) {
    for (let row = 0; row < BOARDS.rows; row++) {
      // Every other row begins with half a board
      const shift = row % 2 ? 0.5 : 0;
      for (let i = 0; i < BOARDS.across + shift * 2; i++) {
        const from = Math.max(-depth, -depth + (i - shift) * wide);
        const to = Math.min(depth, -depth + (i - shift + 1) * wide);
        const down = (row + 0.5) * long;
        const board = new THREE.BoxGeometry(
          long + BOARDS.over + between(random, 0, 0.035),
          BOARDS.thick,
          to - from - 0.018,
        )
          // The lower end rests on the next row
          .rotateZ(-side * (TILT - 0.07))
          .translate(side * down * Math.cos(TILT), ridge - down * Math.sin(TILT) + 0.055, (from + to) / 2);
        parts.push(wooden(board, shade()));
      }
    }
    const cap = new THREE.BoxGeometry(0.24, 0.05, depth * 2 + 0.06).rotateZ(-side * TILT);
    parts.push(wooden(cap.translate(side * 0.1, ridge + 0.085, 0), new THREE.Color(ROOF).multiplyScalar(0.8)));
  }
  return parts;
}

function makeFrame(random: () => number, seed: number) {
  const parts: THREE.BufferGeometry[] = [];
  const { x, z } = posts;
  for (const [i, [sideX, sideZ]] of (
    [
      [-1, -1],
      [1, -1],
      [-1, 1],
      [1, 1],
    ] as const
  ).entries()) {
    const top = under(x) - BEAM;
    const post = trunk({ length: top + DEEP, radius: posts.radius, seed: seed + i, taper: 0.12, bend: 0.02, sides: 8 });
    parts.push(post.rotateZ(Math.PI / 2).translate(sideX * x, (top - DEEP) / 2, sideZ * z));
    // Held up at an angle to the beam on the side
    const brace = new THREE.BoxGeometry(0.07, 0.62, 0.07).rotateX(-sideZ * 0.8);
    parts.push(wooden(brace.translate(sideX * x, top - 0.2, sideZ * (z - 0.24)), WOOD.dark));
  }
  for (const side of [-1, 1]) {
    parts.push(box([BEAM, BEAM, depth * 2 - 0.14], [side * x, under(x) - BEAM / 2 - 0.02, 0], WOOD.dark));
    // Across at the front and the back, with a short post up to the ridge, and what the boards lie on
    parts.push(box([x * 2 + 0.4, BEAM, BEAM], [0, under(x) - BEAM * 1.5, side * z], WOOD.dark));
    const king = ridge - under(x) + BEAM;
    parts.push(box([0.1, king, 0.1], [0, ridge - king / 2 - 0.04, side * z], WOOD.dark));
    for (const end of [-1, 0, 1]) {
      const rafter = new THREE.BoxGeometry(SLOPE - 0.04, 0.09, 0.08).rotateZ(-side * TILT);
      const at = [(side * half) / 2, (ridge + eaves) / 2 - 0.035, end * (depth - 0.1)] as const;
      parts.push(wooden(rafter.translate(...at), WOOD.dark));
    }
  }
  parts.push(box([0.1, 0.12, depth * 2 - 0.1], [0, ridge - 0.1, 0], WOOD.dark));

  const shade = () => new THREE.Color(WOOD.light).multiplyScalar(between(random, 0.88, 1.1));
  // Planks to stand on, and a skirt that hides what's below them
  const count = 9;
  const wide = (floor.depth * 2) / count;
  for (let i = 0; i < count; i++) {
    const at = -floor.depth + (i + 0.5) * wide;
    const plank = new THREE.BoxGeometry(floor.half * 2 + between(random, -0.05, 0.05), 0.07, wide - 0.025);
    parts.push(wooden(plank.translate(between(random, -0.02, 0.02), floor.height - 0.035, at), shade()));
  }
  parts.push(box([floor.half * 2 - 0.12, DEEP, floor.depth * 2 - 0.12], [0, floor.height - 0.06 - DEEP / 2, 0], BARK));

  const deep = ahead.front - floor.depth;
  parts.push(box([ahead.half * 2, DEEP, deep], [0, ahead.height - DEEP / 2, floor.depth + deep / 2], shade()));

  const middle = (bench.back + bench.front) / 2;
  const seat = (bench.front - bench.back) / 2;
  for (const side of [-1, 1]) {
    const at = [0, bench.height - SEAT / 2, middle + (side * seat) / 2] as const;
    parts.push(box([bench.half * 2, SEAT, seat - 0.02], at, shade()));
    const leg = bench.height - SEAT - floor.height;
    parts.push(
      box([0.09, leg, seat * 2 - 0.1], [side * (bench.half - 0.22), floor.height + leg / 2, middle], WOOD.dark),
    );
  }
  // To lean on, between the posts at the back
  for (const [i, y] of [0.76, 0.98].entries()) {
    const lean = new THREE.BoxGeometry(x * 2, 0.13, 0.05).rotateZ(i ? 0.006 : -0.008);
    parts.push(wooden(lean.translate(0, y, -z + 0.03), shade()));
  }
  return parts;
}

/** An open roof with a bench under it, for waiting until the rain is over. Its roof clears for whoever is below. */
export function makeShelter(air: Air, index: number) {
  const random = createRandom(index * 31 + 9);
  const group = new THREE.Group();
  const line = () => seeThrough(makeOutline(), air, CLEARS.closest, CLEARS.wider);
  const wood = seeThrough(toon({ vertexColors: true }), air, CLEARS.closest);
  const boards = seeThrough(snowy(toon({ vertexColors: true })), air, CLEARS.closest);
  group.add(
    outlined(mergeGeometries(makeFrame(random, index * 7 + 60)), wood, line(), true),
    outlined(mergeGeometries(makeRoof(random)), boards, line(), true),
  );
  return group;
}
