import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { FOODS as ALL_FOODS, CATCHES, isEdible, STAGE_STARTS, type Food, type Snack } from '@campfire/shared';

import { bite, toothMarks, withLine } from './bites';
import { castShadows } from './casters';
import { lengthOf, Prize } from './catches';
import { painted } from './painted';
import { once } from './shape-store';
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

interface Shape {
  length: number;
  make: (length: number) => THREE.BufferGeometry[];
  /** What color it has where it's bitten into, and how thick and in what color its core is, if it has one. */
  inside: string;
  core?: { radius: number; color: string };
}

/** How long each is, and what it's made of, along z from the paw to the tip. */
const FOODS: Record<Food, Shape> = {
  marshmallow: {
    length: 0.105,
    make: (length) => [turned(length, [0, 0.044, 0.052, 0.054, 0.054, 0.052, 0.044, 0], '#fffaf5')],
    inside: '#fffdfa',
  },
  bread: { length: 0.2, make: dough, inside: '#fff1cf' },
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
    inside: '#f7c9b4',
  },
  corn: { length: 0.2, make: corn, inside: '#ffe98a', core: { radius: 0.025, color: '#f3e6bd' } },
  mushroom: { length: 0.16, make: mushrooms, inside: '#fff6e2' },
};
const FISH_INSIDE = '#ffd8c6';
/** How long the fish is that bites are made for, in centimetres. */
const USUAL_FISH = { size: 18 };
/** How many styles there are at most of any that can be eaten. */
const FISH_STYLES = 3;
/** How much is left of the length of something, before and after each bite. */
const LEFT = [1, 0.68, 0.36, 0] as const;
export const leftAfter = (bites: number) => LEFT[bites] ?? 0;
/** How much of what the fire does to the outside can be seen inside. */
const COOKED_THROUGH = 0.25;
/** How far a core sticks out, in metres. */
const CORE_OUT = 0.0015;
const WHITE = new THREE.Color('#ffffff');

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

/** Something that was bitten into, along z as it's on the stick. */
interface Bitten {
  outside: THREE.BufferGeometry;
  inside: THREE.BufferGeometry;
  line: THREE.BufferGeometry;
}

/** Bites into something whole. */
function biteInto(food: Snack['food'], times: number): Bitten {
  const morsel = new Morsel(food);
  const { length, whole } = morsel;
  const [line] = whole.children;
  if (!(line instanceof THREE.Mesh)) throw new Error('There is no line around the food');
  whole.updateMatrix();
  const all = withLine(whole.geometry.clone(), line.geometry).applyMatrix4(whole.matrix);
  all.getAttribute('line').applyNormalMatrix(new THREE.Matrix3().getNormalMatrix(whole.matrix));
  morsel.dispose();

  // How thick it is there
  const at = length * leftAfter(times);
  const spots = all.getAttribute('position');
  let radius = 0;
  for (let i = 0; i < spots.count; i++) {
    if (Math.abs(spots.getZ(i) - at) < length / 8) radius = Math.max(radius, Math.hypot(spots.getX(i), spots.getY(i)));
  }
  const edge = toothMarks(at, radius, times);
  const { outside, inside, line: around } = bite(all, edge);
  const { inside: color, core } = typeof food === 'string' ? FOODS[food] : { inside: FISH_INSIDE, core: undefined };
  painted(inside, color);
  if (!core) return { outside, inside, line: around };
  const middle = new THREE.CircleGeometry(core.radius, 18).toNonIndexed();
  const ends = middle.deleteAttribute('uv').getAttribute('position');
  for (let i = 0; i < ends.count; i++) ends.setZ(i, edge.at(ends.getX(i), ends.getY(i)) + CORE_OUT);
  return { outside, inside: mergeGeometries([inside, painted(middle, core.color)]), line: around };
}

/** The same, but only once for everyone who eats the same. All fish of a kind have those of a usual one. */
function bittenShape(food: Snack['food'], times: number): Bitten {
  const like = typeof food === 'string' ? food : { ...food, ...USUAL_FISH, style: food.style % FISH_STYLES };
  const key = `bitten:${typeof like === 'string' ? like : `${like.kind}:${like.style}`}:${times}`;
  let made: Bitten | null = null;
  const part = (name: keyof Bitten) => once(`${key}:${name}`, () => (made ??= biteInto(like, times))[name]);
  return { outside: part('outside'), inside: part('inside'), line: part('line') };
}

/** Makes everything that can be bitten into, the way it is after each bite. */
export const biteTasks = () => {
  const fish = CATCHES.filter((kind) => isEdible({ kind, style: 0, ...USUAL_FISH })).flatMap((kind) =>
    Array.from({ length: FISH_STYLES }, (_, style) => ({ kind, style, ...USUAL_FISH })),
  );
  return [...ALL_FOODS, ...fish].flatMap((food) => LEFT.slice(1, -1).map((_, i) => () => bittenShape(food, i + 1)));
};

/** Something to eat with a stick through it, along z from 0 to its length. */
export class Morsel {
  readonly root = new THREE.Group();
  readonly length: number;
  /** All of it, before anyone bites into it. */
  readonly whole: THREE.Mesh;
  private rest = new THREE.Group();
  /** What's in there that nobody else uses. */
  private own: THREE.BufferGeometry[] = [];
  private bites = 0;
  private material: THREE.MeshToonMaterial | null = null;
  private fish: Prize | null = null;
  private insides = toon({ vertexColors: true });
  private color = new THREE.Color();

  constructor(private food: Snack['food']) {
    if (typeof food === 'string') {
      const { length, make } = FOODS[food];
      this.length = length;
      this.material = toon({ vertexColors: true });
      const parts = make(length).map((part) => part.deleteAttribute('uv'));
      this.whole = outlined(mergeGeometries(parts), this.material, thinner(0.6), true);
    } else {
      const long = lengthOf(food);
      this.length = Math.min(long, LONGEST);
      this.fish = new Prize(food);
      this.whole = this.fish.mesh;
      // Tail first
      this.whole.rotation.y = Math.PI / 2;
      this.whole.position.z = this.length / 2;
      this.whole.scale.setScalar(this.length / long);
    }
    this.root.add(this.whole, this.rest);
  }

  /** `done` is how long it was over the fire, where 1 is just right. */
  brown(done: number) {
    brownedAt(done, this.color);
    this.material?.color.copy(this.color);
    this.fish?.tint(this.color);
    this.insides.color.copy(WHITE).lerp(this.color, COOKED_THROUGH);
  }

  /** Has been bitten into so many `times`. */
  bitten(times: number) {
    if (times === this.bites) return;
    this.bites = times;
    this.clear();
    this.whole.visible = times === 0;
    if (leftAfter(times) === 0 || times === 0) return;

    const { food, whole, rest } = this;
    const [line] = whole.children;
    if (!(line instanceof THREE.Mesh)) return;
    const { outside, inside, line: around } = this.sized(bittenShape(food, times));
    // As with the whole one, for the line to be just as wide
    rest.scale.copy(whole.scale);
    for (const mesh of [new THREE.Mesh(outside, whole.material), new THREE.Mesh(inside, this.insides)]) {
      castShadows(mesh);
      mesh.receiveShadow = true;
      rest.add(mesh);
    }
    rest.add(new THREE.Mesh(around, line.material));
  }

  /** Fish come in many sizes, so they need shapes of their own. Everyone else shares theirs. */
  private sized(shape: Bitten): Bitten {
    if (typeof this.food === 'string') return shape;
    const size = lengthOf(this.food) / lengthOf(USUAL_FISH);
    const own = (one: THREE.BufferGeometry) => {
      const geometry = one.clone().scale(size, size, size);
      this.own.push(geometry);
      return geometry;
    };
    return { outside: own(shape.outside), inside: own(shape.inside), line: own(shape.line) };
  }

  private clear() {
    this.rest.clear();
    for (const geometry of this.own) geometry.dispose();
    this.own = [];
  }

  dispose() {
    this.root.removeFromParent();
    this.fish?.dispose();
    this.clear();
    disposeTree(this.root);
    this.material?.dispose();
    this.insides.dispose();
  }
}
