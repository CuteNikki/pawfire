import * as THREE from 'three';

import { between, createRandom, type Prop } from '@campfire/shared';

import type { Bulb } from '../fairy-lights';
import { land } from '../here';
import { disposeTree, outlined, thinner, toon } from '../toon';
import { Balloons, garland, heartShape, puffyHeart, type Balloon } from './balloons';
import { at, CREAM, placed, standing, striped, type Festivity, type Moment, type Moving } from './parts';

const { PI, sin, cos } = Math;
const ROSE = '#f2607f';
const PINK = '#ff9dbb';
const PALE = '#ffd3de';
const DEEP = '#d8364f';

/** The big heart: where its middle is above the ground, how far it is from there to its sides, and how thick, in metres. */
const HEART = { y: 1.95, size: 1.35, thick: 0.14 };
/** Where the lights are tied to it, between its two halves. */
const NOTCH = at(0, HEART.y + 0.62, 0);

/** Balloons in all shades of pink that make a heart, on a post. */
function makeHeart() {
  const random = createRandom(214);
  const line = heartShape(HEART.size);
  const count = 44;
  const balls = line
    .getSpacedPoints(count)
    .slice(1)
    .flatMap(({ x, y }, i) =>
      [-1, 1].map((side) => ({
        spot: at(
          x + between(random, -0.04, 0.04),
          y + HEART.y + between(random, -0.04, 0.04),
          side * HEART.thick * 0.62 + between(random, -0.03, 0.03),
        ),
        size: HEART.thick * between(random, 0.82, 1.2),
        color: [ROSE, PINK, DEEP, PALE, PINK, ROSE, CREAM][(i * 3 + (side + 1)) % 7] ?? ROSE,
      })),
    );
  const heart = new THREE.Group();
  const post = striped(
    new THREE.LineCurve3(at(0, -0.2, 0), at(0, HEART.y - HEART.size * 0.93, 0)),
    0.07,
    [ROSE, CREAM],
    {
      rings: 24,
      twist: 9,
    },
  );
  heart.add(standing(post), outlined(garland(balls), toon({ vertexColors: true }), thinner(0.7), true));
  return heart;
}

const POLE = 2.72;
function makePole() {
  const pole = new THREE.Group();
  const stick = striped(new THREE.LineCurve3(at(0, -0.2, 0), at(0, POLE, 0)), 0.055, [PINK, CREAM], {
    rings: 60,
    twist: 24,
  });
  const heart = outlined(puffyHeart(0.23).translate(0, POLE + 0.2, 0), toon({ color: ROSE }), undefined, true);
  pole.add(standing(stick), heart);
  return pole;
}

const BUNCH: readonly Balloon[] = [
  { shape: 'heart', color: ROSE, size: 0.32, string: 1.75, leans: [0.02, 0.02] },
  { shape: 'heart', color: PINK, size: 0.27, string: 1.3, leans: [-0.27, 0.1] },
  { shape: 'heart', color: DEEP, size: 0.25, string: 1.22, leans: [0.29, 0.12] },
  { shape: 'round', color: CREAM, size: 0.2, string: 1.5, leans: [-0.2, -0.16] },
];

const FLOATING = { count: 26, away: [2.2, 13], high: 5.5, lasts: [9, 15], size: [0.07, 0.14] } as const;
/** Little hearts that rise from the ground all over the camp, the same ones for everyone. */
class Hearts implements Moving {
  readonly root: THREE.InstancedMesh;
  private hearts;
  private helper = new THREE.Object3D();

  constructor() {
    const random = createRandom(1402);
    const { count, away, lasts, size } = FLOATING;
    const material = toon({ color: '#ffffff', emissive: '#ff5f8a', emissiveIntensity: 0.35 });
    this.root = new THREE.InstancedMesh(puffyHeart(1), material, count);
    this.root.frustumCulled = false;
    this.hearts = Array.from({ length: count }, (_, i) => {
      this.root.setColorAt(i, new THREE.Color([ROSE, PINK, DEEP][i % 3]));
      return {
        lasts: between(random, ...lasts),
        start: random(),
        size: between(random, ...size),
        spot: (round: number) => {
          // Somewhere else every time
          const any = createRandom(i * 977 + round);
          const [turn, far] = [any() * PI * 2, between(any, ...away)];
          const [x, z] = [sin(turn) * far, cos(turn) * far];
          return { x, y: land.terrainHeight(x, z), z };
        },
      };
    });
  }

  update({ now }: Moment) {
    const { helper } = this;
    this.hearts.forEach(({ lasts, start, size, spot }, i) => {
      const lived = now / 1000 / lasts + start;
      const round = Math.floor(lived);
      const part = lived - round;
      const { x, y, z } = spot(round);
      const time = now / 1000 + i * 1.7;
      helper.position.set(x + sin(time * 0.8) * 0.25, y + 0.15 + part * FLOATING.high, z + cos(time * 0.6) * 0.25);
      helper.rotation.set(0, time * 0.7, sin(time * 1.1) * 0.2);
      // It gets there and away again
      helper.scale.setScalar(size * Math.min(1, part * 8) * Math.min(1, (1 - part) * 3) + 1e-4);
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

/** Small ones between the balloons of the big heart. */
const bulbs = (props: readonly Prop[]): Bulb[] =>
  props
    .filter(({ kind }) => kind === 'heart')
    .flatMap((heart) =>
      heartShape(HEART.size + 0.02)
        .getSpacedPoints(26)
        .slice(1)
        .map(({ x, y }) => ({
          at: placed(heart, at(x, y + HEART.y, HEART.thick * 1.75)),
          color: '#ffe0b0',
          size: 0.034,
          glow: 0.4,
        })),
    );

export const VALENTINES: Festivity = {
  make: { heart: makeHeart, heartPole: makePole },
  strings: { colors: ['#ff6f91', '#ffe3ea', '#ff3f5f'], from: { heart: NOTCH, heartPole: at(0, POLE - 0.04, 0) } },
  bulbs,
  moving: (props) => [
    new Hearts(),
    ...props.filter(({ kind }) => kind === 'balloons').map((prop) => new Balloons(prop, BUNCH, ROSE)),
  ],
};
