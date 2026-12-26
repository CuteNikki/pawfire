import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { ARCH, between, createRandom, type Prop } from '@campfire/shared';

import { castShadows } from '../casters';
import { disposeTree, drawn, outlined, thinner, toon } from '../toon';
import { Balloons, garland, type Balloon } from './balloons';
import {
  at,
  ball,
  CREAM,
  GOLD,
  once,
  part,
  placed,
  standing,
  TIED,
  type Festivity,
  type Moment,
  type Moving,
} from './parts';

const { cos, floor, min, PI, sin } = Math;
const RAINBOW = ['#e8414b', '#f98f33', '#fbd43c', '#4fb765', '#3f83e0', '#8c52c9'] as const;

/** How high the arch is, and how thick, in metres. */
const TALL = TIED + 0.05;
const THICK = 0.2;
/** Balloons in a rainbow that players can walk through. It stands on two feet, and is drawn from the first of them. */
function makeArch({ shape }: Prop) {
  if (shape) return null;
  const random = createRandom(606);
  const steps = 36;
  const line = new THREE.CatmullRomCurve3(
    Array.from({ length: 41 }, (_, i) => {
      const turn = (i / 40) * PI;
      return at(ARCH.half * (1 - cos(turn)), 0.1 + (TALL - THICK * 2) * sin(turn) ** 0.8, 0);
    }),
  );
  const balls = line
    .getSpacedPoints(steps)
    .map((middle, i) => {
      const { x: right, y: up } = line.getTangentAt(i / steps);
      const color = RAINBOW[min(RAINBOW.length - 1, floor((i / (steps + 1)) * RAINBOW.length))] ?? RAINBOW[0];
      // Four around the middle, turned a little further every time
      return Array.from({ length: 4 }, (__, k) => {
        const around = (k / 4) * PI * 2 + i * 0.8;
        const out = sin(around) * THICK * 0.75;
        return {
          spot: middle.clone().add(at(-up * out, right * out, cos(around) * THICK * 0.75)),
          size: THICK * between(random, 0.78, 1.05),
          color,
        };
      });
    })
    .flat();
  return outlined(garland(balls), toon({ vertexColors: true }), thinner(0.7), true);
}
const ARCH_TOP = at(ARCH.half, TALL - 0.05, 0);

const WHITE = '#fffaf5';
const BLACK = '#2c2830';
/** The stripes of a flag from the top down, each as high as the others or as many times that as it says. */
type Stripes = readonly (string | readonly [color: string, high: number])[];
const FLAGS = {
  rainbow: RAINBOW,
  trans: ['#66cdf5', '#f7a8bb', WHITE, '#f7a8bb', '#66cdf5'],
  lesbian: ['#d5400f', '#ff9c5b', WHITE, '#d466a6', '#a3165f'],
  gay: ['#12917a', '#33cfac', '#9ce8c4', WHITE, '#7eaee2', '#544dc9', '#40217c'],
  bi: [['#d6177a', 2], '#9b5298', ['#1c47ab', 2]],
  pan: ['#ff3a97', '#ffd91f', '#30b3fb'],
  nonbinary: ['#fbf046', WHITE, '#9d5cd0', BLACK],
  asexual: [BLACK, '#a5a3a8', WHITE, '#82207f'],
} as const satisfies Record<string, Stripes>;
/** The two on each pole, the upper one first. */
const ON_POLES = [
  ['rainbow', 'asexual'],
  ['trans', 'nonbinary'],
  ['lesbian', 'gay'],
  ['bi', 'pan'],
] as const satisfies (keyof typeof FLAGS)[][];

/** How big a flag is, how far it is from the next one, and how high up the lower one ends, above the lights. */
const FLAG = { wide: 1.2, high: 0.74, apart: 0.08, low: TIED + 0.14 };
/** How high the upper edge of each of the two is. */
const EDGES = [FLAG.low + FLAG.high * 2 + FLAG.apart, FLAG.low + FLAG.high] as const;
/** How high a pole is, and how thick, in metres. */
const POLE = { high: EDGES[0] + 0.07, radius: 0.06 };

const paintFlag = (stripes: Stripes) =>
  once(() =>
    drawn(8, 512, (context) => {
      const { width, height } = context.canvas;
      const all = stripes.map((stripe) => (typeof stripe === 'string' ? ([stripe, 1] as const) : stripe));
      const share = height / all.reduce((sum, [, high]) => sum + high, 0);
      let down = 0;
      for (const [color, high] of all) {
        context.fillStyle = color;
        context.fillRect(0, down, width, high * share);
        down += high * share;
      }
    }),
  );
const PAINTS = ON_POLES.map((pair) => pair.map((name) => paintFlag(FLAGS[name])));

function makePole() {
  const { high, radius } = POLE;
  const stick = part(
    new THREE.CylinderGeometry(radius, radius * 1.15, high + 0.2, 12).translate(0, high / 2 - 0.1, 0),
    CREAM,
  );
  return standing(mergeGeometries([stick, ball(0.075, GOLD, at(0, high + 0.05, 0))]));
}

/** The flags on the poles, which all blow the same way. */
class Flags implements Moving {
  readonly is = 'thing';
  readonly root = new THREE.Group();
  private cloth: THREE.BufferGeometry;
  private flat: Float32Array;

  constructor(poles: readonly Prop[]) {
    const { wide, high } = FLAG;
    this.cloth = new THREE.PlaneGeometry(wide, high, 22, 4).translate(wide / 2 + POLE.radius, -high / 2, 0);
    this.flat = Float32Array.from(this.cloth.getAttribute('position').array);
    poles.forEach((pole, i) => {
      PAINTS[i % PAINTS.length]?.forEach((paint, k) => {
        const flag = new THREE.Mesh(this.cloth, toon({ map: paint(), side: THREE.DoubleSide }));
        flag.position.copy(placed(pole, at(0, EDGES[k] ?? 0, 0)));
        flag.rotation.y = 0.5 + i * 0.06;
        castShadows(flag);
        flag.receiveShadow = true;
        flag.frustumCulled = false;
        this.root.add(flag);
      });
    });
  }

  update({ now }: Moment) {
    const time = now / 1000;
    const position = this.cloth.getAttribute('position');
    const { flat } = this;
    for (let i = 0; i < position.count; i++) {
      const [x, y] = [flat[i * 3] ?? 0, flat[i * 3 + 1] ?? 0];
      // More the further it is from the pole
      const loose = x / FLAG.wide;
      const wave = sin(x * 6.5 - time * 4.2 + y * 1.4) * 0.085 + sin(x * 3.1 - time * 2.3) * 0.05;
      position.setXYZ(i, x * 0.97, y - loose ** 2 * 0.08 + sin(x * 5 - time * 3.4) * 0.02 * loose, wave * loose ** 0.8);
    }
    position.needsUpdate = true;
    this.cloth.computeVertexNormals();
  }

  dispose() {
    disposeTree(this.root);
  }
}

const BUNCH = RAINBOW.map((color, i): Balloon => {
  const turn = (i / RAINBOW.length) * PI * 2;
  return {
    shape: 'round',
    color,
    size: 0.21,
    string: i % 2 ? 1.55 : 1.15,
    leans: [sin(turn) * 0.24, cos(turn) * 0.24],
  };
});

/** There's a real rainbow as well, in `sky.ts`. */
export const PRIDE: Festivity = {
  make: { arch: makeArch, flagPole: makePole },
  strings: { colors: RAINBOW, from: { arch: ARCH_TOP, flagPole: at(0, TIED, 0) } },
  *moving(props) {
    yield new Flags(props.filter(({ kind }) => kind === 'flagPole'));
    for (const prop of props) if (prop.kind === 'balloons') yield new Balloons(prop, BUNCH, RAINBOW[4]);
  },
};
