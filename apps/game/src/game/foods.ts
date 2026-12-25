import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { STAGE_STARTS, type Food, type Snack } from '@campfire/shared';

import { lengthOf, Prize } from './catches';
import { painted } from './painted';
import { disposeTree, outlined, thinner, toon } from './toon';

/** The longest there can be on a stick, in metres. Bigger fish shrink a little. */
const LONGEST = 0.4;

/** Something round around z, from 0 on, with a radius for every step of the way. */
const turned = (length: number, radii: readonly number[], color: string, from = 0) =>
  painted(
    new THREE.LatheGeometry(
      radii.map((radius, i) => new THREE.Vector2(radius, from + (length * i) / (radii.length - 1))),
      18,
    )
      .rotateX(Math.PI / 2)
      .toNonIndexed(),
    color,
  );

/** Every point on half a circle or more, for ends that are round. */
const capsule = (length: number, radius: number, color: string, from = 0) =>
  painted(
    new THREE.CapsuleGeometry(radius, length - radius * 2, 8, 18)
      .rotateX(Math.PI / 2)
      .translate(0, 0, from + length / 2)
      .toNonIndexed(),
    color,
  );

/** Dough wound around the stick, thicker in the middle. */
function dough(length: number) {
  const winds = 4.5;
  const points = Array.from({ length: 60 }, (_, i) => {
    const part = i / 59;
    const angle = part * winds * Math.PI * 2;
    const out = 0.018 + Math.sin(part * Math.PI) * 0.014;
    return new THREE.Vector3(Math.cos(angle) * out, Math.sin(angle) * out, 0.02 + part * (length - 0.04));
  });
  const end = (at: THREE.Vector3 | undefined) =>
    new THREE.SphereGeometry(0.021, 10, 8).translate(...(at?.toArray() ?? [0, 0, 0])).toNonIndexed();
  return [
    new THREE.TubeGeometry(new THREE.CatmullRomCurve3(points), 90, 0.021, 8).toNonIndexed(),
    end(points[0]),
    end(points.at(-1)),
  ].map((part) => painted(part.deleteAttribute('uv'), '#f6e2b4'));
}

function corn(length: number) {
  const [rows, around] = [11, 11];
  const kernels = Array.from({ length: rows * around }, (_, i) => {
    const [row, turn] = [Math.floor(i / around), i % around];
    const part = (row + 0.5) / rows;
    const radius = 0.03 + Math.sin(Math.min(1, part * 1.25 + 0.12) * Math.PI) * 0.014;
    const angle = ((turn + (row % 2) / 2) / around) * Math.PI * 2;
    return painted(
      new THREE.SphereGeometry(0.0125, 6, 5)
        .scale(1, 1, 0.85)
        .translate(Math.cos(angle) * radius, Math.sin(angle) * radius, 0.02 + part * (length - 0.04))
        .toNonIndexed(),
      (row + turn) % 3 ? '#ffd23f' : '#ffc21f',
    );
  });
  const leaves = [0, 1, 2, 3].map((i) =>
    painted(
      new THREE.SphereGeometry(1, 8, 6)
        .scale(0.02, 0.008, 0.055)
        .rotateX(-0.45)
        .translate(0, 0.045, 0.02)
        .rotateZ((i * Math.PI) / 2 + 0.4)
        .toNonIndexed(),
      '#7fae4a',
    ),
  );
  return [capsule(length, 0.037, '#ffcb2e'), ...kernels, ...leaves];
}

/** One behind the other, with their caps to the tip. */
const mushrooms = () =>
  [0, 0.085].flatMap((from, i) => {
    const size = 1 - i * 0.14;
    return [
      turned(0.055 * size, [0, 0.022, 0.018, 0.02, 0], '#f7ead2', from),
      turned(
        0.045 * size,
        [0.012, 0.052, 0.05, 0.036, 0.001].map((r) => r * size),
        '#b98154',
        from + 0.035 * size,
      ),
    ];
  });

/** How long each is, and what it's made of, along z from the paw to the tip. */
const FOODS: Record<Food, { length: number; make: (length: number) => THREE.BufferGeometry[] }> = {
  marshmallow: {
    length: 0.105,
    make: (length) => [turned(length, [0, 0.044, 0.052, 0.054, 0.054, 0.052, 0.044, 0], '#fffaf5')],
  },
  bread: { length: 0.2, make: dough },
  sausage: {
    length: 0.19,
    make: (length) => [
      capsule(length, 0.034, '#eba78f'),
      // Cuts, for it not to burst
      ...[0.3, 0.5, 0.7].flatMap((part) =>
        [0, Math.PI].map((turn) =>
          painted(
            new THREE.TorusGeometry(0.0335, 0.0035, 6, 14, 1.9)
              .rotateX(0.35)
              .rotateZ(turn)
              .translate(0, 0, part * length)
              .toNonIndexed(),
            '#b85f4a',
          ),
        ),
      ),
    ],
  },
  corn: { length: 0.2, make: corn },
  mushroom: { length: 0.16, make: mushrooms },
};

/** What the fire does to its color, which is multiplied with these. */
const BROWNED = (
  [
    [0, '#ffffff'],
    [STAGE_STARTS.warm, '#fff3e0'],
    [STAGE_STARTS.golden, '#f6c684'],
    [1.1, '#e4aa6a'],
    [STAGE_STARTS.dark, '#96623f'],
    [STAGE_STARTS.burning, '#4a322b'],
    [STAGE_STARTS.burning + 0.4, '#2c2526'],
  ] as const
).map(([at, color]) => ({ at, color: new THREE.Color(color) }));

function brownedAt(done: number, color: THREE.Color) {
  const next = BROWNED.findIndex(({ at }) => at > done);
  const [to, from] = [BROWNED.at(next), BROWNED.at(next - 1)];
  if (!to || !from) return color;
  if (next < 0) return color.copy(to.color);
  return color.copy(from.color).lerp(to.color, (done - from.at) / (to.at - from.at));
}

/** Something to eat with a stick through it, along z from 0 to its length. */
export class Morsel {
  readonly root = new THREE.Group();
  readonly length: number;
  private material: THREE.MeshToonMaterial | null = null;
  private fish: Prize | null = null;
  private color = new THREE.Color();

  constructor(food: Snack['food']) {
    if (typeof food === 'string') {
      const { length, make } = FOODS[food];
      this.length = length;
      this.material = toon({ vertexColors: true });
      const parts = make(length).map((part) => part.deleteAttribute('uv'));
      this.root.add(outlined(mergeGeometries(parts), this.material, thinner(0.6), true));
      return;
    }
    const long = lengthOf(food);
    this.length = Math.min(long, LONGEST);
    this.fish = new Prize(food);
    const { mesh } = this.fish;
    // Tail first
    mesh.rotation.y = Math.PI / 2;
    mesh.position.z = this.length / 2;
    mesh.scale.setScalar(this.length / long);
    this.root.add(mesh);
  }

  /** `done` is how long it was over the fire, where 1 is just right. */
  brown(done: number) {
    brownedAt(done, this.color);
    this.material?.color.copy(this.color);
    this.fish?.tint(this.color);
  }

  dispose() {
    this.root.removeFromParent();
    this.fish?.dispose();
    disposeTree(this.root);
    this.material?.dispose();
  }
}
