import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, CAMPFIRE, createRandom, type Prop } from '@campfire/shared';

import type { Bulb } from '../fairy-lights';
import { overTrees, waysAround } from '../flyways';
import { extras, land } from '../here';
import { fogUniforms, LOST_IN_FOG } from '../in-fog';
import { changeShader } from '../scatter';
import { join, sculpt, stick, type Field, type Vector } from '../sculpt';
import { disposeTree, drawn, outlined, thinner, toon } from '../toon';
import {
  at,
  ball,
  crooked,
  once,
  part,
  placed,
  standing,
  TIED,
  type Festivity,
  type Moment,
  type Moving,
} from './parts';

const { abs, atan2, cos, exp, hypot, max, PI, sin, sqrt } = Math;
const ORANGE = '#ee7f27';
const CANDLE = '#ffb52e';
const BARK = '#5d4450';
const STEM = '#6f7a3c';

type Shape = readonly (readonly [x: number, y: number])[];
/** What a face is carved with, on a square with 0 in its middle and 1 at its edges. Eyes are there on both sides. */
interface Carving {
  eye: Shape;
  nose?: Shape;
  mouth: Shape;
}
const HAPPY: Carving = {
  eye: [
    [0.2, 0.12],
    [0.42, 0.58],
    [0.68, 0.14],
  ],
  nose: [
    [-0.09, 0],
    [0, 0.17],
    [0.09, 0],
  ],
  // From ear to ear, with a tooth up and two down
  mouth: [
    [-0.78, -0.12],
    [-0.4, -0.24],
    [-0.36, -0.42],
    [-0.18, -0.44],
    [-0.16, -0.27],
    [0.16, -0.27],
    [0.18, -0.44],
    [0.36, -0.42],
    [0.4, -0.24],
    [0.78, -0.12],
    [0.62, -0.46],
    [0.34, -0.68],
    [0.12, -0.74],
    [0.1, -0.58],
    [-0.1, -0.58],
    [-0.12, -0.74],
    [-0.34, -0.68],
    [-0.62, -0.46],
  ],
};
const SLY: Carving = {
  eye: [
    [0.19, 0.12],
    [0.7, 0.52],
    [0.66, 0.16],
    [0.4, 0.04],
  ],
  mouth: [
    [-0.66, -0.2],
    [-0.42, -0.3],
    [-0.28, -0.18],
    [-0.12, -0.36],
    [0.02, -0.22],
    [0.18, -0.36],
    [0.32, -0.18],
    [0.44, -0.3],
    [0.66, -0.2],
    [0.4, -0.58],
    [0, -0.68],
    [-0.4, -0.58],
  ],
};

/** Cuts a face into whatever is drawn already, `reach` pixels around a spot. */
function carve(
  context: CanvasRenderingContext2D,
  { eye, nose, mouth }: Carving,
  [x, y]: [number, number],
  reach: number,
  rim: string | null,
) {
  const mirrored = eye.map(([across, up]) => [-across, up] as const);
  for (const shape of [eye, mirrored, ...(nose ? [nose] : []), mouth]) {
    context.beginPath();
    for (const [across, up] of shape) context.lineTo(x + across * reach, y - up * reach);
    context.closePath();
    context.lineJoin = 'round';
    if (rim) {
      context.strokeStyle = rim;
      context.lineWidth = reach * 0.13;
      context.stroke();
    }
    // Round corners
    context.strokeStyle = context.fillStyle = CANDLE;
    context.lineWidth = reach * 0.045;
    context.stroke();
    context.fill();
  }
}

/** How many ribs a pumpkin has. */
const RIBS = 10;
/** The skin of a pumpkin all around, with its face in the middle, or only what shines. */
const skin = (face: Carving, shines: boolean) =>
  drawn(2048, 1024, (context) => {
    context.fillStyle = shines ? '#000' : ORANGE;
    context.fillRect(0, 0, 2048, 1024);
    if (!shines) {
      const rib = 2048 / RIBS;
      for (let i = 0; i <= RIBS; i++) {
        const shade = context.createLinearGradient((i - 0.22) * rib, 0, (i + 0.22) * rib, 0);
        shade.addColorStop(0, '#d9641800');
        shade.addColorStop(0.5, '#d96418');
        shade.addColorStop(1, '#d9641800');
        context.fillStyle = shade;
        context.fillRect((i - 0.22) * rib, 0, 0.44 * rib, 1024);
      }
    }
    const at: [number, number] = [1024, 500];
    if (shines) {
      // The light inside gets through the skin around the holes
      context.shadowColor = '#ff6a14';
      context.shadowBlur = 130;
      carve(context, face, at, 330, null);
      context.shadowBlur = 0;
    }
    carve(context, face, at, 330, shines ? null : '#a8480f');
  });
const SKINS = [HAPPY, SLY].map((face) => once(() => ({ map: skin(face, false), emissiveMap: skin(face, true) })));

/** How high a pumpkin is, as a share of how wide. */
const FLAT = 0.82;
/** A carved pumpkin with its middle at 0, looking towards +z. */
function makePumpkin(radius: number, face: number, turn = 0) {
  const [around, down] = [80, 48];
  const shape = new THREE.SphereGeometry(1, around, down);
  const position = shape.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    const flat = hypot(x, z);
    // Its ribs begin where the skin's do, on the side that is turned to the back
    const rib = 1 - 0.13 * (1 - sqrt(abs(sin((atan2(z, -x) * RIBS) / 2)))) * flat;
    const dent = 0.24 * exp(-((flat / 0.3) ** 2)) * Math.sign(y);
    position.setXYZ(i, x * rib, (y - dent) * FLAT, z * rib);
  }
  shape.computeVertexNormals();
  // Where the skin's two ends meet, there would be an edge
  const normal = shape.getAttribute('normal');
  for (let row = 0; row <= down; row++) {
    const [first, last] = [row * (around + 1), row * (around + 1) + around];
    const both = new THREE.Vector3()
      .fromBufferAttribute(normal, first)
      .add(new THREE.Vector3().fromBufferAttribute(normal, last));
    both.normalize();
    for (const corner of [first, last]) normal.setXYZ(corner, ...both.toArray());
  }
  shape.scale(radius, radius, radius).rotateY(-PI / 2);
  const maps = SKINS[face % SKINS.length]?.();
  const pumpkin = new THREE.Group();
  const line = thinner(radius > 0.3 ? 1 : 0.7);
  pumpkin.add(outlined(shape, toon({ ...maps, emissive: '#fff', emissiveIntensity: 0.75 }), line, true));
  const [low, high] = [radius * FLAT * 0.7, radius * FLAT * 1.3];
  const stem = sculpt(
    join(
      radius * 0.1,
      stick([0, low, 0], [radius * 0.04, high * 0.86, 0], radius * 0.17, radius * 0.1),
      stick([radius * 0.04, high * 0.86, 0], [radius * 0.2, high, 0], radius * 0.1, radius * 0.11),
    ),
    [-radius * 0.35, low - radius * 0.2, -radius * 0.35],
    [radius * 0.45, high + radius * 0.2, radius * 0.35],
    radius * 0.05,
  );
  pumpkin.add(outlined(part(stem, STEM), toon({ vertexColors: true }), line));
  pumpkin.rotation.y = turn;
  return pumpkin;
}

/** Those that lie on the ground next to each other. */
const PILE = [
  { x: 0, z: -0.08, radius: 0.46, face: 0, turn: 0 },
  { x: 0.56, z: 0.26, radius: 0.27, face: 1, turn: 0.35 },
  { x: -0.44, z: 0.4, radius: 0.19, face: 0, turn: -0.4 },
] as const;
/** How much of a pumpkin is above the ground, below its middle. */
const lying = (radius: number) => radius * FLAT * 0.78;

function makePile() {
  const pile = new THREE.Group();
  for (const { x, z, radius, face, turn } of PILE) {
    const pumpkin = makePumpkin(radius, face, turn);
    pumpkin.position.set(x, lying(radius), z);
    pile.add(pumpkin);
  }
  return pile;
}

/** Where the lantern hangs on its pole. */
const LANTERN = { x: 0.03, y: 2.85, z: 0.62, radius: 0.24 };

/** A pole that has seen better days, with a pumpkin for a lantern on the side towards the fire. */
function makePole() {
  const { x, y, z, radius } = LANTERN;
  const trunk: readonly Vector[] = [
    [0, -0.2, 0],
    [0.07, 1.1, -0.03],
    [-0.05, 2.3, 0.04],
    [0.05, 3.4, 0],
    [0, TIED + 0.05, 0],
  ];
  const arm: readonly Vector[] = [
    [0.03, 3.25, 0],
    [0.05, 3.6, 0.34],
    [x, 3.53, z],
    [x, 3.43, z + 0.1],
  ];
  const wood = join(0.05, ...crooked(trunk, 0.115, 0.065), ...crooked(arm, 0.055, 0.03));
  const pole = new THREE.Group();
  const lantern = makePumpkin(radius, 1);
  lantern.position.set(x, y, z);
  const rope = new THREE.CylinderGeometry(0.009, 0.009, 0.5, 5).translate(x, 3.33, z);
  pole.add(
    standing(part(sculpt(wood, [-0.2, -0.3, -0.2], [0.25, TIED + 0.2, 0.85], 0.028), BARK)),
    new THREE.Mesh(part(rope, '#d9b98a'), toon({ vertexColors: true })),
    lantern,
  );
  return pole;
}

/** The old tree: its trunk, and its bare branches with where they end. */
const TRUNK: readonly Vector[] = [
  [0, -0.3, 0],
  [0.03, 0.7, 0.02],
  [-0.06, 1.5, 0],
  [0.05, 2.2, -0.05],
];
const BRANCHES: readonly { spots: readonly Vector[]; thick: number }[] = [
  {
    spots: [
      [0.03, 2, 0],
      [0.55, 2.55, 0.1],
      [1.05, 2.65, 0.2],
      [1.5, 3.05, 0.15],
    ],
    thick: 0.17,
  },
  {
    spots: [
      [0.8, 2.6, 0.15],
      [1.1, 2.35, 0.4],
      [1.42, 2.4, 0.5],
    ],
    thick: 0.08,
  },
  {
    spots: [
      [0, 1.95, 0],
      [-0.5, 2.4, 0.12],
      [-1.05, 2.42, 0.25],
      [-1.55, 2.8, 0.2],
    ],
    thick: 0.16,
  },
  {
    spots: [
      [-0.75, 2.42, 0.2],
      [-0.95, 2.85, 0.05],
      [-1.0, 3.3, 0.1],
    ],
    thick: 0.08,
  },
  {
    spots: [
      [0.05, 2.1, -0.05],
      [-0.12, 2.8, -0.1],
      [0.12, 3.35, -0.05],
      [0, 3.95, -0.1],
    ],
    thick: 0.18,
  },
  {
    spots: [
      [0.02, 2.95, -0.1],
      [0.45, 3.4, -0.15],
      [0.55, 3.85, -0.05],
    ],
    thick: 0.09,
  },
  {
    spots: [
      [0.05, 3.2, -0.08],
      [-0.4, 3.55, 0.05],
      [-0.5, 3.9, 0],
    ],
    thick: 0.07,
  },
  {
    spots: [
      [0, 2, -0.1],
      [0.3, 2.6, -0.6],
      [0.2, 3, -1.05],
    ],
    thick: 0.13,
  },
];
const ROOTS = [0.2, 1.5, 2.7, 3.9, 5.2];
/** At the end of its highest branch. */
const TREE_TOP = at(0, 3.85, -0.1);
/** Where its face is, how big, and how deep into its trunk to look for the bark, in metres. */
const FACE = { y: 1.16, half: 0.46, out: 0.02, deep: 0.7 };

const tree = once((): Field =>
  join(
    0.14,
    ...crooked(TRUNK, 0.36, 0.25),
    ...BRANCHES.flatMap(({ spots, thick }) => crooked(spots, thick, 0.022)),
    ...ROOTS.map((turn) =>
      stick([sin(turn) * 0.2, 0.28, cos(turn) * 0.2], [sin(turn) * 0.75, -0.12, cos(turn) * 0.75], 0.17, 0.06),
    ),
  ),
);
/** Only what shines through the bark. */
const grin = once(() => drawn(512, 512, (context) => carve(context, HAPPY, [256, 256], 215, null)));

/** The face, which lies on the bark. */
function makeGrin() {
  const { y, half, out, deep } = FACE;
  const plane = new THREE.PlaneGeometry(half * 2, half * 2, 48, 48);
  const position = plane.getAttribute('position');
  const field = tree();
  for (let i = 0; i < position.count; i++) {
    const [x, up] = [position.getX(i), position.getY(i) + y];
    let z = deep;
    // It gets there in a few steps, as the field tells how far away it is
    for (let step = 0; step < 24 && z > 0; step++) z -= field(x, up, z) * 0.8;
    position.setXYZ(i, x, up, max(0, z) + out);
  }
  plane.computeVertexNormals();
  return new THREE.Mesh(plane, new THREE.MeshBasicMaterial({ map: grin(), transparent: true, depthWrite: false }));
}

/** What hangs in its branches: where from, and how far down. */
const HUNG = [
  { x: 1.08, y: 2.6, z: 0.24, down: 0.42 },
  { x: -1.02, y: 2.38, z: 0.27, down: 0.34 },
  { x: -0.48, y: 3.72, z: 0.03, down: 0.5 },
] as const;

function makeGrinningTree() {
  const root = new THREE.Group();
  root.add(
    outlined(part(sculpt(tree(), [-1.75, -0.35, -1.25], [1.75, 4.15, 0.95], 0.04), BARK), toon({ vertexColors: true })),
  );
  root.add(makeGrin());
  const ropes = HUNG.map(({ x, y, z, down }) =>
    part(new THREE.CylinderGeometry(0.008, 0.008, down, 5).translate(x, y - down / 2, z), '#d9b98a'),
  );
  root.add(new THREE.Mesh(mergeGeometries(ropes), toon({ vertexColors: true })));
  for (const { x, y, z, down } of HUNG) {
    const ghost = makeGhost(toon({ color: SHEET, side: THREE.DoubleSide }), 0.75);
    ghost.position.set(x, y - down - 0.12, z);
    root.add(ghost);
  }
  const pumpkin = makePumpkin(0.24, 1, -0.3);
  pumpkin.position.set(0.72, lying(0.24), 0.5);
  root.add(pumpkin);
  return root;
}

const SHEET = '#fbf7ff';
/** A little ghost, its middle at 0, looking towards +z. */
function makeGhost(material: THREE.Material, size: number) {
  const [around, rows] = [48, 26];
  const shape = new THREE.CylinderGeometry(1, 1, 1, around, rows, true);
  const position = shape.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    // From the top of its head down to its hem, which has waves
    const down = 0.5 - position.getY(i);
    const turn = atan2(position.getX(i), position.getZ(i));
    const head = 0.34;
    const wide = down < head ? sqrt(max(0, 1 - ((head - down) / head) ** 2)) : 1 + (down - head) * 0.42;
    const wave = max(0, down - 0.6) * 0.32 * sin(turn * 6);
    const reach = (wide + wave) * 0.16;
    position.setXYZ(
      i,
      sin(turn) * reach,
      0.2 - down * 0.44 + max(0, down - 0.7) * 0.18 * cos(turn * 6),
      cos(turn) * reach,
    );
  }
  shape.computeVertexNormals();
  const ghost = new THREE.Group();
  ghost.add(outlined(shape.scale(size, size, size), material, thinner(0.6), true));
  const [ink, blush] = ['#3a2f48', '#ffb3c7'];
  const face = [-1, 1].flatMap((side) => [
    ball(0.021, ink, at(side * 0.054, 0.085, 0.146), [1, 1.35, 0.5]),
    ball(0.02, blush, at(side * 0.092, 0.04, 0.128), [1, 0.6, 0.5]),
  ]);
  face.push(ball(0.017, ink, at(0, 0.036, 0.158), [1, 1.25, 0.5]));
  ghost.add(
    new THREE.Mesh(mergeGeometries(face).scale(size, size, size), new THREE.MeshBasicMaterial({ vertexColors: true })),
  );
  return ghost;
}

/** It has to be this dark for bats and ghosts to come out, and at the latest by then. */
const COME_OUT = [0.1, 0.5] as const;
const out = (dark: number) => THREE.MathUtils.smoothstep(dark, ...COME_OUT);

/** Their middle is above everyone's head, and below the strings of lights. A lap takes them so many seconds. */
const GHOSTS = { count: 4, away: [9, 15], high: [1.75, 2.1], lap: 110, size: 1.5, wide: 0.45 } as const;
/** They drift around the camp at night, around whatever stands there and never through each other, a little see-through, and look at whoever sits by the fire. */
class Ghosts implements Moving {
  readonly is = 'else';
  readonly root = new THREE.Group();
  private material = toon({
    color: SHEET,
    emissive: '#b9a8ff',
    emissiveIntensity: 0.35,
    side: THREE.DoubleSide,
    transparent: true,
  });
  private ghosts;

  constructor(props: readonly Prop[]) {
    const random = createRandom(1031);
    const { count, away, high, size, wide } = GHOSTS;
    const ways = waysAround(
      Array.from({ length: count }, (_, i) => THREE.MathUtils.lerp(...away, i / (count - 1))),
      wide,
      props,
    );
    this.ghosts = Array.from({ length: count }, (_, i) => {
      const object = makeGhost(this.material, size);
      object.traverse((one) => {
        one.castShadow = false;
      });
      this.root.add(object);
      return {
        object,
        start: (i / count) * PI * 2 + random() * 0.6,
        way: ways[i],
        high: between(random, ...high),
        beat: random() * 10,
      };
    });
  }

  update({ now, dark }: Moment) {
    const seconds = now / 1000;
    const there = out(dark);
    this.root.visible = there > 0;
    if (!there) return;
    this.material.opacity = there * 0.88;
    for (const { object, start, way, high, beat } of this.ghosts) {
      const turn = start + (seconds / GHOSTS.lap) * PI * 2;
      const { x, z } = way?.(turn) ?? { x: 0, z: 0 };
      const y = max(0, land.terrainHeight(x, z)) + high + sin(seconds * 1.1 + beat) * 0.22;
      object.position.set(x, y, z);
      object.rotation.set(0.12, turn + PI + sin(seconds * 0.4 + beat) * 0.5, sin(seconds * 0.9 + beat) * 0.12);
      object.scale.setScalar(there);
    }
  }

  dispose() {
    this.material.dispose();
  }
}

const BATS = {
  count: 16,
  away: [5, 24],
  sways: 0.22,
  high: [5.9, 11],
  above: 0.6,
  pace: [3.2, 5.2],
  size: [0.8, 1.25],
} as const;
/** A wing from the side of the body to its tip, and back along its scalloped edge. */
const WING = [
  [0.05, 0.06],
  [0.2, 0.17],
  [0.46, 0.08],
  [0.38, -0.05],
  [0.27, -0.02],
  [0.19, -0.11],
  [0.05, -0.06],
] as const;

/** They flutter in circles above the camp and the trees, the same for everyone. */
class Bats implements Moving {
  readonly is = 'else';
  readonly root: THREE.InstancedMesh;
  private bats;
  private time = { value: 0 };
  private lowest = overTrees(BATS.away[1] * (1 + BATS.sways) + 6, BATS.above, extras.in('halloween'));
  private helper = new THREE.Object3D();

  constructor() {
    const random = createRandom(666);
    const { count, away, high, pace, size } = BATS;
    const wings = [-1, 1].map((side) => {
      const shape = new THREE.ShapeGeometry(new THREE.Shape(WING.map(([x, z]) => new THREE.Vector2(x * side, z))));
      return part(shape.rotateX(PI / 2).scale(1, 1, 1), '#a98bd6');
    });
    const body = [
      ball(0.075, '#8a6cb8', at(0, 0, 0), [0.9, 0.85, 1.3]),
      ball(0.062, '#8a6cb8', at(0, 0.03, 0.11)),
      ...[-1, 1].map((side) =>
        part(new THREE.ConeGeometry(0.026, 0.07, 6).translate(side * 0.034, 0.1, 0.11), '#8a6cb8'),
      ),
    ];
    const shape = mergeGeometries([...wings, ...body]);
    const beats = Array.from({ length: count }, () => random() * 10);
    shape.setAttribute('beat', new THREE.InstancedBufferAttribute(new Float32Array(beats), 1));
    const material = changeShader(
      new THREE.MeshLambertMaterial({
        vertexColors: true,
        side: THREE.DoubleSide,
        emissive: '#7a5fa8',
        emissiveIntensity: 0.5,
      }),
      'bat',
      (shader) => {
        shader.uniforms.time = this.time;
        shader.vertexShader = shader.vertexShader
          .replace('#include <common>', '#include <common>\nattribute float beat;\nuniform float time;')
          .replace(
            '#include <begin_vertex>',
            `vec3 transformed = position;
          float wing = max(0.0, abs(position.x) - 0.06);
          float lift = sin(time * 15.0 + beat * 7.0) * 0.95 + 0.15;
          transformed.y += sin(lift) * wing;
          transformed.x = sign(position.x) * (min(abs(position.x), 0.06) + cos(lift) * wing);`,
          );
      },
    );
    this.root = new THREE.InstancedMesh(shape, material, count);
    this.root.frustumCulled = false;
    this.bats = beats.map((beat, i) => {
      const far = between(random, ...away);
      return {
        beat,
        far,
        start: random() * PI * 2,
        high: between(random, ...high),
        pace: ((i % 3 ? 1 : -1) * between(random, ...pace)) / far,
        size: between(random, ...size),
      };
    });
  }

  update({ now, dark, seconds, animals }: Moment) {
    this.time.value += seconds;
    const there = animals ? out(dark) : 0;
    this.root.visible = there > 0;
    if (!there) return;
    const { helper } = this;
    const time = now / 1000;
    const ground = land.terrainHeight(CAMPFIRE.x, CAMPFIRE.z);
    const spot = ({ start, pace, far, high, beat }: (typeof this.bats)[number], when: number, into: THREE.Vector3) => {
      const turn = start + when * pace;
      const reach = far * (1 + BATS.sways * sin(when * 0.7 + beat));
      const [x, z] = [sin(turn) * reach, cos(turn) * reach];
      const y = max(this.lowest(x, z), ground + high + sin(when * 1.3 + beat) * 0.7);
      return into.set(x, y + sin(when * 3.1 + beat * 2) * 0.22, z);
    };
    const ahead = new THREE.Vector3();
    this.bats.forEach((bat, i) => {
      spot(bat, time, helper.position);
      helper.lookAt(spot(bat, time + 0.1, ahead));
      helper.scale.setScalar(bat.size * there);
      helper.updateMatrix();
      this.root.setMatrixAt(i, helper.matrix);
    });
    this.root.instanceMatrix.needsUpdate = true;
  }

  dispose() {
    disposeTree(this.root);
    this.root.dispose();
  }
}

/** The glow in front of the faces above the ground, for whoever looks into them. */
function bulbs(props: readonly Prop[]): Bulb[] {
  const glow = (prop: Prop, spot: THREE.Vector3, size: number): Bulb => ({
    at: placed(prop, spot),
    color: '#ff8a1e',
    size: 0.001,
    glow: size,
    faces: at(sin(prop.rotation), 0, cos(prop.rotation)),
  });
  return props.flatMap((prop) => {
    if (prop.kind === 'lanternPole') return [glow(prop, at(LANTERN.x, LANTERN.y, LANTERN.z + LANTERN.radius), 1.3)];
    return prop.kind === 'grinningTree' ? [glow(prop, at(0, FACE.y, 0.5), 1.5)] : [];
  });
}

/** How far the light of a pumpkin gets on the ground, for how big it is, and how far that of the tree does, in metres. */
const SPILLS = { pumpkin: 4.2, tree: 3 };
/** The light that falls out of the pumpkins on the ground in front of them. */
class Spill implements Moving {
  readonly is = 'else';
  readonly root: THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private uniforms = { ...fogUniforms(), bright: { value: 0 } };

  constructor(props: readonly Prop[]) {
    const spots = props.flatMap((prop) => {
      if (prop.kind === 'grinningTree') return [{ prop, x: 0, z: 0, turn: 0, reach: SPILLS.tree }];
      if (prop.kind !== 'pumpkins') return [];
      return PILE.map(({ x, z, radius, turn }) => ({ prop, x, z, turn, reach: radius * SPILLS.pumpkin }));
    });
    const pieces = spots.map(({ prop, x, z, turn, reach }) => {
      // Ahead of it, and as far to both sides
      const piece = new THREE.PlaneGeometry(2, 1, 16, 8).rotateX(-PI / 2).translate(0, 0, 0.5);
      const position = piece.getAttribute('position');
      const ways: number[] = [];
      for (let i = 0; i < position.count; i++) {
        const [aside, ahead] = [position.getX(i), position.getZ(i)];
        ways.push(aside, ahead);
        const way = at(aside * reach, 0, ahead * reach).applyAxisAngle(at(0, 1, 0), turn);
        const spot = placed(prop, way.add(at(x, 0, z)));
        position.setXYZ(i, spot.x, land.terrainHeight(spot.x, spot.z) + 0.012, spot.z);
      }
      for (const name of ['uv', 'normal']) piece.deleteAttribute(name);
      return piece.setAttribute('way', new THREE.Float32BufferAttribute(ways, 2));
    });
    this.root = new THREE.Mesh(
      mergeGeometries(pieces),
      new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        blending: THREE.AdditiveBlending,
        fog: true,
        uniforms: this.uniforms,
        vertexShader: `
          attribute vec2 way;
          varying vec2 from;
          #include <fog_pars_vertex>
          void main() {
            from = way;
            vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
            gl_Position = projectionMatrix * mvPosition;
            #include <fog_vertex>
          }`,
        fragmentShader: `
          uniform float bright;
          varying vec2 from;
          #include <fog_pars_fragment>
          void main() {
            float far = length(from);
            float light = pow(max(0.0, 1.0 - far), 1.5) * smoothstep(0.1, 1.0, from.y / max(far, 1e-3));
            gl_FragColor = vec4(vec3(1.0, 0.36, 0.06) * light * bright, 1.0);
            #include <colorspace_fragment>
            ${LOST_IN_FOG}
          }`,
      }),
    );
  }

  update({ now, dark }: Moment) {
    // Like a candle
    this.uniforms.bright.value = dark * (0.2 + 0.02 * sin(now / 230) + 0.015 * sin(now / 97));
    this.root.visible = dark > 0;
  }

  dispose() {
    disposeTree(this.root);
    this.root.material.dispose();
  }
}

export const HALLOWEEN: Festivity = {
  make: { pumpkins: makePile, grinningTree: makeGrinningTree, lanternPole: makePole },
  strings: {
    colors: ['#ff8a2b', '#a865ff', '#ffc84a'],
    from: { lanternPole: at(0, TIED, 0), grinningTree: TREE_TOP },
  },
  bulbs,
  moving: (props) => [new Ghosts(props), new Bats(), new Spill(props)],
};
