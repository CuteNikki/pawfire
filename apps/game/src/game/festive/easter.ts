import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, type Prop } from '@campfire/shared';

import { castShadows } from '../casters';
import { Crowd } from '../crowd';
import { Dangling, Danglings } from '../dangling';
import { SUN_ONLY } from '../fire-light';
import { clump } from '../plants';
import { isFree, onGround, randomSpot, sameFromBehind, seeThrough, type Air, type Spot } from '../scatter';
import type { Looking } from '../scenery';
import { join, sculpt, stick, type Field, type Vector } from '../sculpt';
import { drawn, outlined, thinner, toon } from '../toon';
import {
  at,
  ball,
  CREAM,
  crooked,
  once,
  part,
  placed,
  standing,
  striped,
  TIED,
  type Festivity,
  type Moment,
  type Moving,
} from './parts';

const { cos, max, PI, sin } = Math;
const PINK = '#ff9fc0';
const YELLOW = '#ffd65c';
const MINT = '#8fdcb4';
const SKY = '#8cc8f5';
const LILAC = '#c3a4f2';

type Paint = (context: CanvasRenderingContext2D) => void;
const [WIDE, HIGH] = [1024, 512];
/** A band around the egg, between two heights from 0 at its top to 1. */
const band =
  (color: string, from: number, to: number): Paint =>
  (context) => {
    context.fillStyle = color;
    context.fillRect(0, from * HIGH, WIDE, (to - from) * HIGH);
  };
/** A line up and down around it, in sharp corners or in waves. */
const zigzag =
  (color: string, height: number, thick: number, round = false): Paint =>
  (context) => {
    const count = 10;
    context.strokeStyle = color;
    context.lineWidth = thick;
    context.lineJoin = 'round';
    context.beginPath();
    for (let i = -8; i <= count * 16 + 8; i++) {
      const part = i / 16;
      const up = round ? sin(part * PI * 2) : 1 - 4 * Math.abs(part - Math.floor(part) - 0.5);
      context.lineTo((part / count) * WIDE, height * HIGH + up * 24);
    }
    context.stroke();
  };
const dots =
  (color: string, height: number, size: number, count: number, shift = 0): Paint =>
  (context) => {
    context.fillStyle = color;
    for (let i = 0; i <= count; i++) {
      context.beginPath();
      // Wider the closer to its ends, where the picture gets squeezed
      context.ellipse(((i + shift) / count) * WIDE, height * HIGH, size / sin(height * PI), size, 0, 0, PI * 2);
      context.fill();
    }
  };

const DESIGNS: readonly (readonly [base: string, ...paints: Paint[]])[] = [
  [PINK, band(CREAM, 0.36, 0.62), zigzag(LILAC, 0.49, 16), dots(CREAM, 0.24, 11, 9), dots(CREAM, 0.75, 11, 9, 0.5)],
  [SKY, zigzag(CREAM, 0.34, 18, true), zigzag(YELLOW, 0.5, 18, true), zigzag(CREAM, 0.66, 18, true)],
  [YELLOW, dots(PINK, 0.3, 20, 7), dots(CREAM, 0.5, 20, 8, 0.5), dots(PINK, 0.7, 20, 7)],
  [MINT, band(YELLOW, 0.3, 0.38), band(CREAM, 0.38, 0.6), band(YELLOW, 0.6, 0.68), dots(PINK, 0.49, 17, 9)],
  [LILAC, zigzag(YELLOW, 0.32, 16), band(CREAM, 0.45, 0.53), zigzag(PINK, 0.67, 16)],
];
const SKINS = DESIGNS.map(([base, ...paints]) =>
  once(() =>
    drawn(WIDE, HIGH, (context) => {
      band(base, 0, 1)(context);
      for (const paint of paints) paint(context);
    }),
  ),
);
const paintOf = (design: number) => toon({ map: SKINS[design % SKINS.length]?.() ?? null });

/** An egg with its middle at 0, `size` metres from there to its sides. */
function eggShape(size: number, around = 32, down = 24) {
  const egg = new THREE.SphereGeometry(size, around, down);
  const position = egg.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const up = position.getY(i) / size;
    const slim = 1 - 0.13 * up - 0.05 * max(0, up);
    position.setXYZ(i, position.getX(i) * slim, position.getY(i) * 1.3, position.getZ(i) * slim);
  }
  const normal = egg.getAttribute('normal');
  for (let i = 0; i < normal.count; i++) {
    const way = new THREE.Vector3().fromBufferAttribute(normal, i);
    normal.setXYZ(
      i,
      ...way
        .setY(way.y / 1.3 + 0.13)
        .normalize()
        .toArray(),
    );
  }
  return egg;
}
const makeEgg = (size: number, design: number, turn = 0) =>
  outlined(eggShape(size).rotateY(turn), paintOf(design), thinner(size > 0.16 ? 0.8 : 0.6), true);

/** A chick that just looks around, sitting with its middle at 0. */
function makeChick() {
  const [fluff, wing] = ['#ffdc5e', '#fbc63f'];
  const body = [
    ball(0.15, fluff, at(0, 0, 0), [1, 0.9, 1.05]),
    ball(0.118, fluff, at(0, 0.165, 0.035)),
    ...[-1, 1].map((side) => ball(0.075, wing, at(side * 0.135, 0.01, -0.01), [0.45, 0.8, 1.15])),
    ball(0.022, fluff, at(0.012, 0.29, 0.02), [0.6, 1.6, 0.6]),
    ball(0.018, fluff, at(-0.022, 0.283, 0.02), [0.6, 1.4, 0.6]),
    part(new THREE.ConeGeometry(0.026, 0.055, 10).rotateX(PI / 2).translate(0, 0.152, 0.165), '#f08a3c'),
  ];
  const chick = new THREE.Group();
  chick.add(outlined(mergeGeometries(body), toon({ vertexColors: true }), thinner(0.6), true));
  const face = [-1, 1].flatMap((side) => [
    ball(0.016, '#3a2f38', at(side * 0.05, 0.187, 0.136), [1, 1.25, 0.6]),
    ball(0.016, '#ffa98f', at(side * 0.075, 0.147, 0.12), [1, 0.7, 0.5]),
  ]);
  chick.add(new THREE.Mesh(mergeGeometries(face), toon({ vertexColors: true })));
  return chick;
}

/** The basket: how wide it is at the bottom and at its rim, and how high, in metres. */
const BASKET = { low: 0.34, rim: 0.5, high: 0.42, rows: 6 };
const EGGS = [
  { x: -0.22, y: 0.52, z: 0.17, size: 0.17, design: 0, leans: [0.25, 0.35] },
  { x: 0.2, y: 0.5, z: 0.21, size: 0.16, design: 1, leans: [0.35, -0.3] },
  { x: -0.02, y: 0.48, z: 0.3, size: 0.13, design: 2, leans: [0.6, 0.1] },
  { x: -0.2, y: 0.53, z: -0.19, size: 0.17, design: 4, leans: [-0.35, 0.3] },
  { x: 0.24, y: 0.52, z: -0.14, size: 0.16, design: 3, leans: [-0.25, -0.35] },
] as const;

/** Full of eggs, with a chick in the middle of them. */
function makeBasket() {
  const { low, rim, high, rows } = BASKET;
  const wicker = Array.from({ length: rows }, (_, i) => {
    const share = i / (rows - 1);
    const wide = low + (rim - low) * share ** 0.7;
    const row = new THREE.TorusGeometry(wide, 0.048, 8, 72).rotateX(PI / 2);
    const position = row.getAttribute('position');
    for (let k = 0; k < position.count; k++) {
      const turn = Math.atan2(position.getX(k), position.getZ(k));
      // In front of a rod and behind the next one, the other way around in every other row
      const woven = 1 + 0.045 * sin(turn * 12 + i * PI);
      position.setX(k, position.getX(k) * woven);
      position.setZ(k, position.getZ(k) * woven);
    }
    row.computeVertexNormals();
    return part(row.translate(0, 0.05 + share * (high - 0.05), 0), i % 2 ? '#c98f4e' : '#dba765');
  });
  const handle = part(
    new THREE.TorusGeometry(rim, 0.034, 8, 40, PI).scale(1, 1.12, 1).translate(0, high, 0),
    '#c98f4e',
  );
  const edge = part(
    new THREE.TorusGeometry(rim + 0.02, 0.052, 8, 48).rotateX(PI / 2).translate(0, high + 0.02, 0),
    '#b87d3f',
  );
  const grass = part(new THREE.SphereGeometry(rim - 0.03, 32, 12).scale(1, 0.2, 1).translate(0, high, 0), '#8ccf62');
  const bow = [-1, 1].map((side) =>
    part(
      new THREE.TorusGeometry(0.075, 0.026, 8, 18)
        .scale(1.3, 0.8, 1)
        .rotateZ(side * 0.45)
        .translate(side * 0.095, high + rim * 1.12 + 0.045, 0),
      PINK,
    ),
  );
  const basket = new THREE.Group();
  basket.add(
    outlined(
      mergeGeometries([...wicker, handle, edge, grass, ...bow]),
      toon({ vertexColors: true }),
      thinner(0.8),
      true,
    ),
  );
  for (const { x, y, z, size, design, leans } of EGGS) {
    const egg = makeEgg(size, design);
    egg.position.set(x, y, z);
    egg.rotation.set(leans[0], 0, leans[1]);
    basket.add(egg);
  }
  const chick = makeChick();
  chick.position.set(0.02, 0.62, 0.02);
  basket.add(chick);
  return basket;
}

const BARK = '#9a7052';
const TRUNK: readonly Vector[] = [
  [0, -0.3, 0],
  [0.1, 0.9, 0.02],
  [-0.06, 1.8, 0.05],
  [0.04, 2.7, 0],
];
/** The light and the shade of its blossoms, and of the first leaves between them. */
const BLOSSOMS: [string, string] = ['#e98fb0', '#ffd5e2'];
const LEAVES: [string, string] = ['#69ab4c', '#b9e07c'];
/** How wide a clump of leaves is for how high it is. */
const FLAT = 0.86;

interface Bough {
  /** Which way it goes from the trunk, how far, and up to where. */
  turn: number;
  out: number;
  high: number;
  /** How big the clump of blossoms at its end is. */
  size: number;
  /** The eggs below that: how far they are from its middle to the side and outwards, and how high above the ground, for a jump to reach them. */
  eggs: readonly (readonly [aside: number, out: number, high: number])[];
}
const BOUGHS: readonly Bough[] = [
  // All around, low enough to see the eggs from close by
  ...[0.1, 1.35, 2.6, 3.85, 5.1].map((turn, i): Bough => ({
    turn,
    out: 1.85 + (i % 2) * 0.2,
    high: 3.95 + ((i * 2) % 3) * 0.2,
    size: 1.4 - (i % 2) * 0.12,
    eggs: [
      [-0.5, 0.2, 2.28 + (i % 2) * 0.14],
      [0.45, 0.35, 2.52 - (i % 3) * 0.1],
    ],
  })),
  ...[0.75, 2.85, 4.9].map((turn, i): Bough => ({
    turn,
    out: 1.15,
    high: 5.05 + i * 0.12,
    size: 1.45,
    eggs: [],
  })),
  { turn: 0, out: 0.05, high: 5.95, size: 1.35, eggs: [] },
];

/** Which way a bough goes, and where it ends. */
function boughAt({ turn, out, high }: Bough) {
  const way = at(sin(turn), 0, cos(turn));
  return { way, tip: way.clone().multiplyScalar(out).setY(high) };
}

/** How big the eggs on it are, in metres from their middle to their sides, and how far it is from there to their strings. */
const EGG = 0.2;
const EGG_TOP = EGG * 1.25;
const STRING = 0.01;
/** The leaves of a clump start this far above its lower side, in metres. */
const COVERED = 0.23;
/** Where the eggs hang: from just inside the blossoms at `from`, down to the middle of an egg at `high`. */
const HANGING = BOUGHS.flatMap((bough) => {
  const { way, tip } = boughAt(bough);
  const across = at(way.z, 0, -way.x);
  return bough.eggs.map(([aside, out, high]) => {
    const deep = Math.sqrt(max(0, 1 - aside ** 2 - out ** 2)) * bough.size * FLAT;
    const from = tip
      .clone()
      .addScaledVector(across, aside * bough.size)
      .addScaledVector(way, out * bough.size)
      .setY(tip.y - deep + COVERED);
    return { from, high };
  });
});

/** A big tree in blossom, for painted eggs to hang from. */
function makeEggTree(_: Prop, air: Air) {
  const random = createRandom(405);
  const boughs = BOUGHS.map((bough) => {
    const { out, high, size } = bough;
    const { way, tip } = boughAt(bough);
    // Up along the trunk first, and then outwards
    const bend = way
      .clone()
      .multiplyScalar(out * 0.5)
      .setY(2.4 + (high - 2.4) * 0.62);
    return { size, way, bend, tip };
  });
  const wood: Field = join(
    0.16,
    ...crooked(TRUNK, 0.38, 0.24),
    ...boughs.flatMap(({ bend, tip }) =>
      crooked(
        [
          [0.02, 2.2, 0],
          [bend.x, bend.y, bend.z],
          [tip.x, tip.y, tip.z],
        ],
        0.19,
        0.07,
      ),
    ),
    ...[0.4, 1.7, 3, 4.5].map((turn) =>
      stick([sin(turn) * 0.12, 0.35, cos(turn) * 0.12], [sin(turn) * 0.72, -0.16, cos(turn) * 0.72], 0.2, 0.07),
    ),
  );
  const crown = boughs.flatMap(({ way, bend, tip, size }) => [
    clump(random, tip.toArray(), size, BLOSSOMS, { count: 64, wider: 0.95, detail: 2 }),
    // Leaves come out further in
    clump(random, bend.clone().lerp(tip, 0.45).addScaledVector(way, 0.05).toArray(), size * 0.62, LEAVES),
  ]);
  const shape = mergeGeometries([part(sculpt(wood, [-2.3, -0.4, -2.3], [2.3, 6.1, 2.3], 0.06), BARK), ...crown]);
  const leafy = new THREE.Mesh(
    shape,
    sameFromBehind(seeThrough(toon({ vertexColors: true, side: THREE.DoubleSide }), air)),
  );
  castShadows(leafy);
  leafy.receiveShadow = true;
  const tree = new THREE.Group();
  tree.add(leafy);
  return tree;
}

const DOWN = at(0, -1, 0);
/** How many straight pieces a string that hangs loose is made of. */
const PIECES = 6;
/** The blossoms stop the eggs this far below where their strings start, in metres. */
const STOPPED = 0.52;

/** The painted eggs on the tree. They swing when someone jumps into them. */
class HangingEggs implements Moving {
  readonly root = new THREE.Group();
  private hanging: Danglings;
  private eggs: THREE.Object3D[];
  private strings: THREE.InstancedMesh;

  constructor(tree: Prop) {
    this.hanging = new Danglings(
      HANGING.map(
        ({ from, high }) => new Dangling(placed(tree, from.clone()), from.y - high, (EGG + EGG_TOP) / 2, STOPPED),
      ),
    );
    this.eggs = HANGING.map((_, i) => makeEgg(EGG, i, i * 2.4));
    this.strings = new THREE.InstancedMesh(
      new THREE.CylinderGeometry(STRING, STRING, 1, 5),
      toon({ color: CREAM }),
      HANGING.length * PIECES,
    );
    this.root.add(...this.eggs, this.strings);
    this.root.traverse((one) => one.layers.set(SUN_ONLY));
    this.hang();
    // Room for them to swing
    this.strings.computeBoundingSphere();
    if (this.strings.boundingSphere) this.strings.boundingSphere.radius += 1;
  }

  update({ seconds, visitors }: Moment) {
    if (this.hanging.update(seconds, visitors)) this.hang();
  }

  private hang() {
    const way = new THREE.Vector3();
    const [start, end] = [new THREE.Vector3(), new THREE.Vector3()];
    const piece = new THREE.Object3D();
    this.hanging.all.forEach(({ at: middle, from, length }, i) => {
      way.copy(middle).sub(from).normalize();
      const egg = this.eggs[i];
      egg?.position.copy(middle);
      egg?.quaternion.setFromUnitVectors(DOWN, way);
      const far = middle.distanceTo(from) - EGG_TOP;
      // A loose string is longer than the way it goes, and hangs out to one side
      const loose = Math.sqrt(max(0, 0.375 * far * (length - EGG_TOP - far)));
      const side = at(1, 0, 0).addScaledVector(way, -way.x).normalize();
      const along = (spot: THREE.Vector3, share: number) =>
        spot
          .copy(from)
          .addScaledVector(way, far * share)
          .addScaledVector(side, loose * 4 * share * (1 - share));
      for (let k = 0; k < PIECES; k++) {
        along(start, k / PIECES);
        along(end, (k + 1) / PIECES);
        piece.position.copy(start).lerp(end, 0.5);
        piece.scale.y = start.distanceTo(end);
        piece.quaternion.setFromUnitVectors(DOWN, end.sub(start).normalize());
        piece.updateMatrix();
        this.strings.setMatrixAt(i * PIECES + k, piece.matrix);
      }
    });
    this.strings.instanceMatrix.needsUpdate = true;
  }

  dispose() {
    this.strings.dispose();
  }
}

const POLE = { high: TIED + 0.08, radius: 0.08 };
function makePole() {
  const pole = new THREE.Group();
  const post = striped(
    new THREE.LineCurve3(at(0, -0.2, 0), at(0, POLE.high, 0)),
    POLE.radius,
    [PINK, CREAM, YELLOW, CREAM, MINT, CREAM],
    {
      rings: 90,
      twist: 18,
    },
  );
  const egg = makeEgg(0.27, 0);
  egg.position.y = POLE.high + 0.24;
  pole.add(standing(post), egg);
  return pole;
}

/** How many eggs are hidden on an island, how many of them around the camp, how far away those are, and from how far away they can be seen, in metres. */
const HIDDEN = { all: 110, near: 26, away: [6, 22], seen: 60, size: 0.15 } as const;

/** Eggs in the grass all over the island, the same for everyone. */
class Hidden implements Moving, Looking {
  readonly root = new THREE.Group();
  private eggs: Crowd[];

  constructor() {
    const random = createRandom(2104);
    const spots: Spot[] = [];
    const nearby = () => {
      const [turn, far] = [random() * PI * 2, between(random, ...HIDDEN.away)];
      return onGround(sin(turn) * far, cos(turn) * far);
    };
    for (let tries = 0; spots.length < HIDDEN.all && tries < HIDDEN.all * 40; tries++) {
      const spot = spots.length < HIDDEN.near ? nearby() : randomSpot(random);
      // Not on the beach, where the waves would get them
      if (spot.y > 0.6 && isFree(spot, 0.2, 0.3)) spots.push(spot);
    }
    const helper = new THREE.Object3D();
    this.eggs = DESIGNS.map((_, design) => {
      const mine = spots.filter((__, i) => i % DESIGNS.length === design);
      const matrices = new Float32Array(mine.length * 16);
      mine.forEach(({ x, y, z }, i) => {
        helper.position.set(x, y + HIDDEN.size * 0.95, z);
        helper.rotation.set(between(random, -0.35, 0.35), random() * PI * 2, between(random, -0.35, 0.35));
        helper.scale.setScalar(between(random, 0.85, 1.15));
        helper.updateMatrix();
        helper.matrix.toArray(matrices, i * 16);
      });
      const white = new Float32Array(mine.length * 3).fill(1);
      return new Crowd(eggShape(HIDDEN.size, 20, 14), paintOf(design), matrices, white, mine.length, {
        far: HIDDEN.seen,
        simple: { geometry: eggShape(HIDDEN.size, 8, 6), from: 9 },
        castShadow: true,
        layer: SUN_ONLY,
      });
    });
    for (const { root } of this.eggs) this.root.add(root);
  }

  /** They wait to be found. */
  update() {}

  look(camera: THREE.Vector3) {
    for (const eggs of this.eggs) eggs.look(camera);
  }

  dispose() {
    for (const eggs of this.eggs) eggs.dispose();
    this.root.traverse((one) => one instanceof THREE.InstancedMesh && one.dispose());
  }
}

export const EASTER: Festivity = {
  make: { eggTree: makeEggTree, eggBasket: makeBasket, ribbonPole: makePole },
  strings: {
    colors: ['#ff8fb5', '#ffe07a', '#8fe3b8', '#93cdfa', '#c9a6ff'],
    from: { eggTree: at(0, TIED, 0), ribbonPole: at(0, TIED, 0) },
  },
  moving: (props) => [
    new Hidden(),
    ...props.filter(({ kind }) => kind === 'eggTree').map((tree) => new HangingEggs(tree)),
  ],
};
