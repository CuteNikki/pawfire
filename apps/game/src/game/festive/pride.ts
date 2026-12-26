import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { ARCH, between, createRandom, type Prop } from '@campfire/shared';

import { disposeTree, outlined, thinner, toon } from '../toon';
import { Balloons, garland, type Balloon } from './balloons';
import { at, ball, CREAM, GOLD, part, placed, standing, type Festivity, type Moment, type Moving } from './parts';

const { cos, floor, min, PI, sin } = Math;
const RAINBOW = ['#e8414b', '#f98f33', '#fbd43c', '#4fb765', '#3f83e0', '#8c52c9'] as const;

/** How high the arch is, and how thick, in metres. */
const TALL = 3;
const THICK = 0.17;
/** Balloons in a rainbow that players can walk through. It stands on two feet, and is drawn from the first of them. */
function makeArch({ shape }: Prop) {
  if (shape) return null;
  const random = createRandom(606);
  const steps = 30;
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

/** Where the lights are tied to a pole, how high that is, and how big its flag is, in metres. */
const POLE = { tied: 2.75, high: 3.55, radius: 0.045 };
const FLAG = { wide: 1.05, high: 0.66, top: 3.48 };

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
  readonly root = new THREE.Group();
  private cloth: THREE.BufferGeometry;
  private flat: Float32Array;

  constructor(poles: readonly Prop[]) {
    const { wide, high } = FLAG;
    const stripes = RAINBOW.map((color, i) => {
      const stripe = high / RAINBOW.length;
      return part(
        new THREE.PlaneGeometry(wide, stripe, 22, 1).translate(wide / 2 + POLE.radius, -(i + 0.5) * stripe, 0),
        color,
      );
    });
    this.cloth = mergeGeometries(stripes);
    this.flat = Float32Array.from(this.cloth.getAttribute('position').array);
    const material = toon({ vertexColors: true, side: THREE.DoubleSide });
    poles.forEach((pole, i) => {
      const flag = new THREE.Mesh(this.cloth, material);
      flag.position.copy(placed(pole, at(0, FLAG.top, 0)));
      flag.rotation.y = 0.5 + i * 0.06;
      flag.castShadow = flag.receiveShadow = true;
      flag.frustumCulled = false;
      this.root.add(flag);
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
  strings: { colors: RAINBOW, from: { arch: ARCH_TOP, flagPole: at(0, POLE.tied, 0) } },
  moving: (props) => [
    new Flags(props.filter(({ kind }) => kind === 'flagPole')),
    ...props.filter(({ kind }) => kind === 'balloons').map((prop) => new Balloons(prop, BUNCH, RAINBOW[4])),
  ],
};
