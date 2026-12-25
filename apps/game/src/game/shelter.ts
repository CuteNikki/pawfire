import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, HUT, LONG, PLANKS, shelterKind, type Prop, type ShelterKind } from '@campfire/shared';

import { backrest, BEAM, bench, box, DEEP, plankColor, post, shaded, wooden } from './carpentry';
import { WOOD } from './decks';
import { makeBoat, makeMushroom, makeRound } from './round-shelters';
import { seeThrough, type Air } from './scatter';
import { snowy } from './settled';
import { makeOutline, outlined, toon } from './toon';
import { BARK } from './trees';

/** `roof` is what snow lies on. */
export interface ShelterParts {
  frame: THREE.BufferGeometry[];
  roof: THREE.BufferGeometry[];
}

const ROOFS = { hut: '#a8573f', long: '#5d7a63' };
/** The roof gives way to the player from this many metres in front of them on, and its lines a little further around. */
const CLEARS = { closest: 1, wider: 0.02 };
/** How long and wide the boards on a roof are, how thick, and how far they overlap. */
const BOARD = { long: 0.4, wide: 0.52, thick: 0.05, over: 0.07 };

/** A roof that goes down to both sides of x, and is as long as twice its `depth` along z. */
interface Pitched {
  half: number;
  depth: number;
  ridge: number;
  eaves: number;
}
const slopeOf = ({ half, ridge, eaves }: Pitched) => ({
  long: Math.hypot(half, ridge - eaves),
  tilt: Math.atan2(ridge - eaves, half),
  /** How high the underside of it is, so far from its middle. */
  under: (x: number) => ridge - ((ridge - eaves) * Math.abs(x)) / half,
});

/** Rows of short boards, each lying on the one below it, and a cap over the ridge. */
function boards(random: () => number, roof: Pitched, color: string) {
  const { depth, ridge } = roof;
  const slope = slopeOf(roof);
  const parts: THREE.BufferGeometry[] = [];
  const rows = Math.round(slope.long / BOARD.long);
  const across = Math.round((depth * 2) / BOARD.wide);
  const [long, wide] = [slope.long / rows, (depth * 2) / across];
  for (const side of [-1, 1]) {
    for (let row = 0; row < rows; row++) {
      // Every other row begins with half a board
      const shift = row % 2 ? 0.5 : 0;
      for (let i = 0; i < across + shift * 2; i++) {
        const from = Math.max(-depth, -depth + (i - shift) * wide);
        const to = Math.min(depth, -depth + (i - shift + 1) * wide);
        const down = (row + 0.5) * long;
        const board = new THREE.BoxGeometry(
          long + BOARD.over + between(random, 0, 0.035),
          BOARD.thick,
          to - from - 0.018,
        )
          // The lower end rests on the next row
          .rotateZ(-side * (slope.tilt - 0.07))
          .translate(side * down * Math.cos(slope.tilt), ridge - down * Math.sin(slope.tilt) + 0.055, (from + to) / 2);
        parts.push(wooden(board, shaded(random, color, 0.86, 1.12)));
      }
    }
    // What's below them, so that no light gets through between two
    const sheet = new THREE.BoxGeometry(slope.long - 0.04, 0.02, depth * 2 - 0.06).rotateZ(-side * slope.tilt);
    const middle = [(side * roof.half) / 2, (ridge + roof.eaves) / 2 + 0.03, 0] as const;
    parts.push(wooden(sheet.translate(...middle), new THREE.Color(color).multiplyScalar(0.8)));
    const cap = new THREE.BoxGeometry(0.24, 0.05, depth * 2 + 0.06).rotateZ(-side * slope.tilt);
    parts.push(wooden(cap.translate(side * 0.1, ridge + 0.085, 0), new THREE.Color(color).multiplyScalar(0.8)));
  }
  return parts;
}

/** What holds up a roof: posts so far to both sides and at these places along it, beams, and rafters. */
function timber(roof: Pitched, { x, radius }: { x: number; radius: number }, along: readonly number[], seed: number) {
  const { half, depth, ridge, eaves } = roof;
  const { long, tilt, under } = slopeOf(roof);
  const parts: THREE.BufferGeometry[] = [];
  const last = Math.max(...along);
  for (const [i, z] of along.entries()) {
    for (const side of [-1, 1]) {
      const top = under(x) - BEAM;
      parts.push(post(seed + i * 2 + side, side * x, z, top, radius));
      // Held up at an angle to the beam on the side
      for (const way of Math.abs(z) === last ? [Math.sign(z)] : [-1, 1]) {
        const brace = new THREE.BoxGeometry(0.07, 0.62, 0.07).rotateX(-way * 0.8);
        parts.push(wooden(brace.translate(side * x, top - 0.2, z - way * 0.24), WOOD.dark));
      }
    }
    // Across, with a short post up to the ridge
    parts.push(box([x * 2 + 0.4, BEAM, BEAM], [0, under(x) - BEAM * 1.5, z], WOOD.dark));
    const king = ridge - under(x) + BEAM;
    parts.push(box([0.1, king, 0.1], [0, ridge - king / 2 - 0.04, z], WOOD.dark));
  }
  const rafters = Math.round((depth * 2) / 1.7) + 1;
  for (const side of [-1, 1]) {
    parts.push(box([BEAM, BEAM, depth * 2 - 0.14], [side * x, under(x) - BEAM / 2 - 0.02, 0], WOOD.dark));
    for (let i = 0; i < rafters; i++) {
      const rafter = new THREE.BoxGeometry(long - 0.04, 0.09, 0.08).rotateZ(-side * tilt);
      const z = (i / (rafters - 1) - 0.5) * 2 * (depth - 0.1);
      parts.push(wooden(rafter.translate((side * half) / 2, (ridge + eaves) / 2 - 0.035, z), WOOD.dark));
    }
  }
  parts.push(box([0.1, 0.12, depth * 2 - 0.1], [0, ridge - 0.1, 0], WOOD.dark));
  return parts;
}

/** Planks to stand on, and a skirt that hides what's below them. */
function floorOf(random: () => number, { half, depth }: { half: number; depth: number }) {
  const parts: THREE.BufferGeometry[] = [];
  const count = Math.round((depth * 2) / 0.33);
  const wide = (depth * 2) / count;
  for (let i = 0; i < count; i++) {
    const at = -depth + (i + 0.5) * wide;
    const length = half * 2 + between(random, -0.05, 0.05);
    parts.push(
      box([length, 0.07, wide - 0.025], [between(random, -0.02, 0.02), PLANKS.floor - 0.035, at], plankColor(random)),
    );
  }
  parts.push(box([half * 2 - 0.12, DEEP, depth * 2 - 0.12], [0, PLANKS.floor - 0.06 - DEEP / 2, 0], BARK));
  return parts;
}

/** In front of the planks, from below them to where it ends. */
function step(random: () => number, half: number, from: number, to: number) {
  const start = from - Math.sign(from) * 0.1;
  const size = [half * 2, DEEP, Math.abs(to - start)] as const;
  return box(size, [0, PLANKS.step - DEEP / 2, (start + to) / 2], plankColor(random));
}

function makeHut(random: () => number): ShelterParts {
  const { roof, posts, floor, bench: seat, rest } = HUT;
  const depth = (seat.front - seat.back) / 2;
  return {
    frame: [
      ...timber(roof, posts, [-posts.z, posts.z], Math.floor(random() * 1000)),
      ...floorOf(random, floor),
      step(random, HUT.step.half, floor.depth, HUT.step.depth),
      ...bench(random, { ...seat, depth, from: PLANKS.floor }, (seat.front + seat.back) / 2),
      ...backrest(random, posts.x, seat.height, (rest.back + rest.front) / 2),
    ],
    roof: boards(random, roof, ROOFS.hut),
  };
}

/** A wide one for many: its ridge runs from the left to the right. */
function makeLong(random: () => number): ShelterParts {
  const { roof, posts, floor, table, bench: seat } = LONG;
  // Built like the others, and then turned
  const pitched = { half: roof.depth, depth: roof.half, ridge: roof.ridge, eaves: roof.eaves };
  const turned = (parts: THREE.BufferGeometry[]) => parts.map((part) => part.rotateY(Math.PI / 2));
  const top = table.height;
  return {
    frame: [
      ...turned(
        timber(pitched, { x: posts.z, radius: posts.radius }, [-posts.x, 0, posts.x], Math.floor(random() * 1000)),
      ),
      ...floorOf(random, floor),
      ...[-1, 1].map((side) => step(random, LONG.step.half, side * floor.depth, side * LONG.step.depth)),
      ...[-1, 0, 1].map((row) =>
        box(
          [table.half * 2 + between(random, -0.04, 0.04), 0.06, (table.depth * 2) / 3 - 0.02],
          [0, top - 0.03, (row * table.depth * 2) / 3],
          plankColor(random),
        ),
      ),
      ...[-1, 1].flatMap((end) =>
        // Legs that cross
        [-1, 1].map((way) =>
          wooden(
            new THREE.BoxGeometry(0.08, 0.86, 0.09)
              .rotateX(way * 0.72)
              .translate(end * (table.half - 0.3) + way * 0.03, (PLANKS.floor + top - 0.06) / 2, 0),
            WOOD.dark,
          ),
        ),
      ),
      ...[-1, 1].flatMap((side) => bench(random, { ...seat, from: PLANKS.floor }, side * seat.away)),
    ],
    roof: turned(boards(random, pitched, ROOFS.long)),
  };
}

const MAKERS: Record<ShelterKind, (random: () => number) => ShelterParts> = {
  hut: makeHut,
  long: makeLong,
  round: makeRound,
  mushroom: makeMushroom,
  boat: makeBoat,
};

/** Somewhere to wait until the rain is over, open all around. Its roof clears for whoever is below. */
export function makeShelter(air: Air, index: number, { shape }: Prop) {
  const { frame, roof } = MAKERS[shelterKind(shape)](createRandom(index * 31 + 9));
  const group = new THREE.Group();
  const line = () => seeThrough(makeOutline(), air, CLEARS.closest, CLEARS.wider);
  const wood = seeThrough(toon({ vertexColors: true }), air, CLEARS.closest);
  const top = seeThrough(snowy(toon({ vertexColors: true })), air, CLEARS.closest);
  group.add(outlined(mergeGeometries(frame), wood, line(), true), outlined(mergeGeometries(roof), top, line(), true));
  return group;
}
