import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, isUnderRoof, surfaceAt, topOf } from '@campfire/shared';

import { CHOSEN } from './chosen';
import type { Figure } from './figure';
import { Fireflies } from './fireflies';
import { land } from './here';
import { painted } from './painted';
import { changeShader, isFree, onGround, randomSpot, type Spot } from './scatter';
import { disposeTree, toon } from './toon';
import { LogTop } from './wood';

/** A player, as the animals see them. */
export interface Visitor {
  x: number;
  y: number;
  z: number;
  /** How many seconds they've been standing or sitting still. */
  still: number;
  /** The top of their head, for a butterfly to sit on. Only for those who get close, as it takes a while to find. */
  readonly head: THREE.Vector3;
  /** How far a spot is from them, for whatever has to stay out of them: see `Figure`. */
  awayFrom: Figure['awayFrom'];
}

/** One animal: where it is, where it's going and how it holds its wings. */
interface Animal {
  at: THREE.Vector3;
  speed: THREE.Vector3;
  target: THREE.Vector3;
  heading: number;
  pitch: number;
  /** Seconds until it thinks of something else to do. */
  left: number;
  /** Where it is in its wing beat. */
  beat: number;
  /** How far up its wings are, in radians. */
  wings: number;
  resting: boolean;
  home: Spot;
  scale: number;
  /** How dark it has to be for it to go to sleep, and how much of it is still there, from 0 to 1. */
  bedtime: number;
  awake: number;
}

const random = createRandom(404);
/** How many there are on an island with this much land, in square metres. Few enough ladybugs that it's nice to find one. */
const LAND = 5000;
const COUNTS = { butterflies: 26, bees: 18, ladybugs: 7, dragonflies: 12, birds: 14 };
const some = (kind: keyof typeof COUNTS) => ({ length: Math.round((COUNTS[kind] * land.area) / LAND) });
/** How far from the middle gulls circle, as shares of half the island, and how many of them. */
const GULLS = { least: 0.35, most: 0.85, count: 9 };
/** How far the small ones stay away from tents, how closely they look at the way there, in metres, and how many they try. */
const TENTS = { margin: 0.35, wings: 0.12, step: 0.3, tries: 12 };
/** How much room each kind needs between its middle and someone, for its wings not to touch them, in metres. */
const ROOM = { butterflies: 0.2, bees: 0.12, dragonflies: 0.22, birds: 0.3, fireflies: 0.12 } as const;
/**
 * How they go around someone: from how many times their room on they turn away, how hard, by the second, and how much
 * of that is up. They're never pushed out more than so many times in one picture. Where they sit down or stay for a
 * while they need more room than to get by.
 */
const AROUND = { from: 3, turns: 14, up: 0.6, tries: 8, stay: 1.5 };
/** The same for a ladybug, which walks. */
const LADYBUG = 0.03;
/** Closer to someone's head than this, in metres, a butterfly that sits down there needs no room anymore. */
const LANDS = 0.06;
/** Bees look at this many flowers for the closest one. */
const FLOWERS = 60;
/** Birds hop around above this height, where no wave gets, in metres. */
const DRY = 0.3;
/**
 * When a butterfly visits someone's head: after how long of holding still, how close to flowers in metres, how
 * long it stays and what's between visits.
 */
const GUESTS = { still: 20, near: 4, stay: [8, 25], between: [60, 180] } as const;
/** Animals go to sleep, and get up, one after the other while it's this dark, from 0 to 1. */
const BEDTIME = [0.3, 0.85] as const;
/** How long one takes to get out of sight, in seconds. */
const LEAVES = 0.8;
/** How far away the smallest ones can be seen, in metres, and how much of that they take to get out of sight. */
const SEEN = { butterflies: 24, bees: 16, ladybugs: 14, dragonflies: 24, birds: 42 } as const satisfies Record<
  keyof typeof COUNTS,
  number
>;
const FADES = 0.2;
/** Smaller than this, as a share of their size, there's nothing to see of them. */
const TINY = 0.01;
const pick = <Item>(items: readonly Item[]) => items[Math.floor(Math.random() * items.length)] as Item;

/**
 * Triangles in one color. The palest ones take on the color of the animal, the others are the same on all of them.
 * A wing turns around its `hinge`, that many metres to the left, or to the right below 0, and up.
 */
function part(geometry: THREE.BufferGeometry, color: THREE.ColorRepresentation, hinge = [0, 0]) {
  const plain = geometry.index ? geometry.toNonIndexed() : geometry;
  plain.deleteAttribute('uv');
  const { count } = plain.getAttribute('position');
  plain.setAttribute('wing', new THREE.Float32BufferAttribute(Array(count).fill(hinge).flat(), 2));
  return painted(plain, color);
}

/** One color of a wing: the corners of the left one, and how far it lies on top of the others. */
type Layer = readonly [
  corners: readonly (readonly [x: number, z: number])[],
  color: THREE.ColorRepresentation,
  lift?: number,
];

/** A flat wing on both sides, `height` metres up. All its layers turn around the same hinge, so they stay together. */
function wings(height: number, ...layers: Layer[]) {
  const root = Math.max(0.001, Math.min(...layers.flatMap(([corners]) => corners.map(([x]) => x))));
  return layers.flatMap(([corners, color, lift = 0]) =>
    [1, -1].map((side) => {
      const position: number[] = [];
      for (let i = 1; i < corners.length - 1; i++) {
        for (const corner of [corners[0], corners[i], corners[i + 1]]) {
          const [x, z] = corner ?? [0, 0];
          position.push(x * side, height + lift, z);
        }
      }
      const geometry = new THREE.BufferGeometry();
      geometry.setAttribute('position', new THREE.Float32BufferAttribute(position, 3));
      geometry.setAttribute(
        'normal',
        new THREE.Float32BufferAttribute(
          position.map((_, i) => (i % 3 === 1 ? 1 : 0)),
          3,
        ),
      );
      return part(geometry, color, [side * root, height]);
    }),
  );
}

const ball = (x: number, y: number, z: number, [w, h, d]: readonly [number, number, number]) =>
  new THREE.SphereGeometry(1, 10, 7).scale(w, h, d).translate(x, y, z);

/** All animals of one kind, drawn together. */
class Flock {
  readonly mesh: THREE.InstancedMesh;
  readonly animals: Animal[];
  private colors: THREE.Color[];
  /** Which animals the last picture had, in the order they're drawn. */
  private drawn: number[] = [];
  private angles: THREE.InstancedBufferAttribute;
  private helper = new THREE.Object3D();

  /** `seen` is how far away they can be seen, in metres. */
  constructor(
    parts: THREE.BufferGeometry[],
    homes: Spot[],
    tints: string[],
    private seen = Infinity,
  ) {
    const geometry = mergeGeometries(parts);
    this.angles = new THREE.InstancedBufferAttribute(new Float32Array(homes.length), 1);
    this.angles.setUsage(THREE.DynamicDrawUsage);
    geometry.setAttribute('angle', this.angles);

    const material = toon({ vertexColors: true, side: THREE.DoubleSide });
    changeShader(material, 'animal', (shader) => {
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', '#include <common>\nattribute vec2 wing;\nattribute float angle;')
        .replace(
          '#include <begin_vertex>',
          `vec3 transformed = position;
          if (wing.x != 0.0) {
            // Folded away they take less room
            float reach = (abs(position.x) - abs(wing.x)) * (angle < -1.0 ? 0.6 : 1.0);
            float lift = position.y - wing.y;
            transformed.x = wing.x + sign(wing.x) * (cos(angle) * reach - sin(angle) * lift);
            transformed.y = wing.y + sin(angle) * reach + cos(angle) * lift;
          }`,
        )
        .replace(
          '#include <color_vertex>',
          `#include <color_vertex>
          vColor.rgb = mix(color.rgb, vColor.rgb, step(0.7, min(color.r, min(color.g, color.b))));`,
        );
      shader.fragmentShader = shader.fragmentShader.replace(
        '#include <normal_fragment_begin>',
        'vec3 normal = normalize(vNormal);\nvec3 nonPerturbedNormal = normal;',
      );
    });

    this.mesh = new THREE.InstancedMesh(geometry, material, homes.length);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    // They move, past the bounds they started with
    this.mesh.frustumCulled = false;
    this.colors = homes.map((_, i) => new THREE.Color(tints[i % tints.length] ?? '#fff'));
    this.colors.forEach((color, i) => this.mesh.setColorAt(i, color));
    this.mesh.instanceColor?.setUsage(THREE.DynamicDrawUsage);
    this.animals = homes.map((home) => {
      const at = new THREE.Vector3(home.x, home.y, home.z);
      return {
        at,
        speed: new THREE.Vector3(),
        target: at.clone(),
        heading: random() * Math.PI * 2,
        pitch: 0,
        left: random() * 3,
        beat: random() * 10,
        wings: 0,
        resting: true,
        home,
        scale: between(random, 0.85, 1.2),
        bedtime: between(random, ...BEDTIME),
        awake: 1,
      };
    });
  }

  /** Lets the animals around the camera move, and puts them where they are now. The others wait for it to come back. */
  update(eye: THREE.Vector3, move: (animal: Animal, index: number) => void) {
    const { helper, mesh, seen } = this;
    const drawn: number[] = [];
    this.animals.forEach((animal, i) => {
      const nearness = seen === Infinity ? 1 : Math.min(1, (seen - animal.at.distanceTo(eye)) / (seen * FADES));
      if (nearness <= 0) return;
      move(animal, i);
      const size = animal.scale * animal.awake * nearness;
      if (size < TINY) return;
      helper.position.copy(animal.at);
      helper.rotation.set(animal.pitch, animal.heading, 0, 'YXZ');
      helper.scale.setScalar(size);
      helper.updateMatrix();
      mesh.setMatrixAt(drawn.length, helper.matrix);
      this.angles.setX(drawn.length, animal.wings);
      drawn.push(i);
    });
    mesh.count = drawn.length;
    mesh.visible = drawn.length > 0;
    if (!mesh.visible) return;
    mesh.instanceMatrix.needsUpdate = true;
    this.angles.needsUpdate = true;
    if (drawn.length === this.drawn.length && drawn.every((animal, i) => animal === this.drawn[i])) return;
    this.drawn = drawn;
    drawn.forEach((animal, i) => mesh.setColorAt(i, this.colors[animal] as THREE.Color));
    if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
  }
}

/** Steers towards the target at `pace` metres a second, and returns how far away that still is. */
function fly(animal: Animal, seconds: number, pace: number, agility: number) {
  const { at, speed, target } = animal;
  const way = target.clone().sub(at);
  const distance = way.length();
  way.multiplyScalar(Math.min(pace, distance * 3) / Math.max(distance, 1e-4));
  speed.lerp(way, 1 - Math.exp(-agility * seconds));
  at.addScaledVector(speed, seconds);
  if (Math.hypot(speed.x, speed.z) > 0.08) animal.heading = turnTo(animal, Math.atan2(speed.x, speed.z), seconds * 9);
  return distance;
}

function turnTo(animal: Animal, heading: number, most: number) {
  const turn = Math.atan2(Math.sin(heading - animal.heading), Math.cos(heading - animal.heading));
  return animal.heading + THREE.MathUtils.clamp(turn, -most, most);
}

/** Whether a small one gets from one spot to another without flying through a tent. */
function isClear(from: { x: number; z: number }, to: { x: number; z: number }) {
  const steps = Math.ceil(Math.hypot(to.x - from.x, to.z - from.z) / TENTS.step);
  for (let i = 1; i <= steps; i++) {
    const [x, z] = [from.x + ((to.x - from.x) * i) / steps, from.z + ((to.z - from.z) * i) / steps];
    // It may be close to one already
    if (isUnderRoof(land, x, z, i === steps ? TENTS.margin : TENTS.wings)) return false;
  }
  return true;
}

/** Stops a small one that came from `x` and `z` at the cloth of a tent, and returns whether it had to. */
function stopAtTent({ at, speed }: Animal, x: number, z: number) {
  // One that is in there already gets out
  if (!isUnderRoof(land, at.x, at.z, TENTS.wings) || isUnderRoof(land, x, z, TENTS.wings)) return false;
  at.set(x, at.y, z);
  speed.set(0, speed.y, 0);
  return true;
}

function distanceTo({ at }: Animal, { x, z }: { x: number; z: number }) {
  // For every animal and everyone who's there, which Math.hypot is too slow for
  return Math.sqrt((at.x - x) ** 2 + (at.z - z) ** 2);
}

/** Everything on the island that has a life of its own. It only looks nice: every player sees their own. */
export class Creatures {
  readonly root = new THREE.Group();
  private butterflies: Flock;
  private bees: Flock;
  private ladybugs: Flock;
  private dragonflies: Flock;
  private birds: Flock;
  private gulls: Flock;
  private time = 0;
  /** Hears when a bird flies off. */
  onTakeOff: (at: THREE.Vector3) => void = () => {};
  /** The butterfly that is on, or on its way to, someone's head. */
  private guest: { animal: number; visitor: number; left: number } | null = null;
  private visitors: readonly Visitor[] = [];
  /** How high what each ladybug crawls over is at a spot, by where it lives. */
  private crawled = new Map<Spot, (x: number, z: number) => number | null>();
  private logTops: LogTop[] = [];
  /** Nobody comes to visit anymore. */
  private isBedtime = false;
  private fireflies: Fireflies;
  private nextGuest = between(random, ...GUESTS.between) / 2;
  private way = new THREE.Vector3();

  constructor(private flowers: readonly Spot[]) {
    const flower = () => flowers[Math.floor(random() * flowers.length)] ?? { x: 8, y: 2, z: 8 };

    const upper = [
      [0, 0.01],
      [0.05, 0.09],
      [0.13, 0.12],
      [0.155, 0.07],
      [0.12, 0.01],
      [0.02, -0.01],
    ] as const;
    const lower = [
      [0, -0.005],
      [0.09, 0],
      [0.12, -0.05],
      [0.08, -0.105],
      [0.03, -0.07],
    ] as const;
    const inner = [
      [0.02, 0.012],
      [0.055, 0.075],
      [0.115, 0.095],
      [0.13, 0.065],
      [0.1, 0.022],
    ] as const;
    const innerLow = [
      [0.015, -0.012],
      [0.08, -0.008],
      [0.098, -0.045],
      [0.072, -0.082],
      [0.035, -0.055],
    ] as const;
    this.butterflies = new Flock(
      [
        ...wings(
          0,
          [upper, '#5b4450'],
          [lower, '#5b4450'],
          [inner, '#ffffff', 0.003],
          [innerLow, '#fff0e6', 0.003],
          [inner, '#ffffff', -0.003],
          [innerLow, '#fff0e6', -0.003],
        ),
        part(ball(0, 0, 0, [0.011, 0.011, 0.065]), '#4a3440'),
        part(ball(0, 0.003, 0.068, [0.015, 0.014, 0.015]), '#4a3440'),
      ],
      Array.from(some('butterflies'), flower),
      ['#ffb347', '#8fc7ff', '#ff9ec4', '#fff3a8', '#c9a7ff', '#ffffff'],
      SEEN.butterflies,
    );
    this.bees = new Flock(
      [
        part(ball(0, 0, 0, [0.042, 0.04, 0.052]), '#ffc93d'),
        part(ball(0, 0, -0.014, [0.0425, 0.0405, 0.014]), '#4b3429'),
        part(ball(0, 0, -0.045, [0.026, 0.025, 0.014]), '#4b3429'),
        part(ball(0, 0.004, 0.047, [0.028, 0.027, 0.024]), '#4b3429'),
        ...wings(0.034, [
          [
            [0.008, 0.012],
            [0.05, 0.035],
            [0.078, 0.01],
            [0.05, -0.022],
          ],
          '#f4fbff',
        ]),
      ],
      Array.from(some('bees'), flower),
      ['#ffffff'],
      SEEN.bees,
    );
    const spots = [
      [0.022, 0.012],
      [-0.022, 0.012],
      [0.018, -0.022],
      [-0.018, -0.022],
    ].map(([x = 0, z = 0]) => part(ball(x, 0.03, z, [0.0085, 0.006, 0.0085]), '#3a2530'));
    const logs = land.props.filter(({ kind }) => kind === 'log');
    const lowTops = land.props.filter(({ kind }) => kind === 'log' || kind === 'rock');
    this.ladybugs = new Flock(
      [
        part(ball(0, 0.008, 0, [0.04, 0.03, 0.046]), '#ffffff'),
        part(ball(0, 0.012, 0.042, [0.021, 0.017, 0.016]), '#3a2530'),
        ...spots,
      ],
      Array.from(some('ladybugs'), () => {
        const prop = lowTops[Math.floor(random() * lowTops.length)];
        if (prop?.kind === 'log') {
          // None of them is as round as the one players climb on
          const top = new LogTop(logs.indexOf(prop), prop);
          this.logTops.push(top);
          this.crawled.set(prop, (x, z) => top.at(x, z));
        } else if (prop) {
          this.crawled.set(prop, (x, z) => topOf(prop, x, z));
        }
        return prop ?? { x: 0, y: 0, z: 0 };
      }),
      ['#e5453c', '#ef8a30', '#d63a52'],
      SEEN.ladybugs,
    );
    const shore = () => {
      for (let i = 0; i < 400; i++) {
        const spot = randomSpot(random);
        if (spot.y > -0.8 && spot.y < 0.3) return spot;
      }
      const { x, z } = land.decks[0] ?? land.spawn;
      return onGround(x, z);
    };
    this.dragonflies = new Flock(
      [
        part(new THREE.CylinderGeometry(0.009, 0.005, 0.2, 6).rotateX(Math.PI / 2).translate(0, 0, -0.1), '#ffffff'),
        part(ball(0, 0.003, 0.02, [0.018, 0.018, 0.034]), '#e8f6ff'),
        part(ball(0, 0.004, 0.056, [0.02, 0.016, 0.014]), '#3f4a63'),
        ...wings(0.012, [
          [
            [0.01, 0.03],
            [0.15, 0.052],
            [0.165, 0.036],
            [0.08, 0.012],
          ],
          '#cfe6f5',
        ]),
        ...wings(0.012, [
          [
            [0.01, 0.005],
            [0.14, -0.004],
            [0.15, -0.022],
            [0.07, -0.026],
          ],
          '#cfe6f5',
        ]),
      ],
      Array.from(some('dragonflies'), shore),
      ['#6fd3e8', '#7fa8ff', '#74dba0'],
      SEEN.dragonflies,
    );
    const meadow = () => {
      for (let i = 0; i < 400; i++) {
        const spot = randomSpot(random);
        if (spot.y > 1.1 && isFree(spot, 0.8, 2.4)) return spot;
      }
      return onGround(land.spawn.x, land.spawn.z);
    };
    this.birds = new Flock(
      [
        part(ball(0, 0.11, 0, [0.072, 0.07, 0.1]), '#ffffff'),
        part(ball(0, 0.095, 0.03, [0.06, 0.058, 0.078]), '#fff0cf'),
        part(ball(0, 0.185, 0.07, [0.055, 0.052, 0.054]), '#ffffff'),
        part(ball(0, 0.172, 0.098, [0.038, 0.032, 0.034]), '#fff0cf'),
        part(new THREE.ConeGeometry(0.014, 0.045, 5).rotateX(Math.PI / 2).translate(0, 0.182, 0.138), '#ffa632'),
        ...[-1, 1].map((side) => part(ball(side * 0.036, 0.2, 0.108, [0.009, 0.01, 0.008]), '#2f2430')),
        part(new THREE.BoxGeometry(0.05, 0.012, 0.11).rotateX(0.35).translate(0, 0.135, -0.13), '#e4e4ee'),
        ...[-1, 1].map((side) =>
          part(new THREE.CylinderGeometry(0.005, 0.005, 0.06, 4).translate(side * 0.025, 0.028, 0), '#f0a04a'),
        ),
        ...wings(0.14, [
          [
            [0.055, 0.05],
            [0.15, 0.055],
            [0.24, 0],
            [0.16, -0.06],
            [0.055, -0.07],
          ],
          '#dcdcea',
        ]),
      ],
      Array.from(some('birds'), meadow),
      ['#8fbdf0', '#f3a58f', '#f6d27a', '#c7b2ea', '#b9a18c'],
      SEEN.birds,
    );
    this.gulls = new Flock(
      [
        part(ball(0, 0, 0, [0.13, 0.12, 0.34]), '#ffffff'),
        part(ball(0, 0.05, 0.34, [0.09, 0.09, 0.11]), '#ffffff'),
        part(new THREE.ConeGeometry(0.03, 0.12, 5).rotateX(Math.PI / 2).translate(0, 0.04, 0.48), '#ffb13d'),
        part(new THREE.BoxGeometry(0.16, 0.03, 0.2).translate(0, 0.02, -0.38), '#f2f4f8'),
        ...wings(
          0.05,
          [
            [
              [0.08, 0.14],
              [0.5, 0.2],
              [0.72, 0.12],
              [0.5, -0.02],
              [0.08, -0.14],
            ],
            '#e3e8f0',
          ],
          [
            [
              [0.5, 0.2],
              [0.98, 0.02],
              [0.72, -0.02],
              [0.5, -0.02],
            ],
            '#5d6675',
            0.002,
          ],
        ),
      ],
      Array.from({ length: GULLS.count }, () => ({ x: 0, y: between(random, 12, 19), z: 0 })),
      ['#ffffff'],
    );
    for (const { mesh } of this.flocks) this.root.add(mesh);
    this.fireflies = new Fireflies(flowers);
    this.root.add(this.fireflies.points);
  }

  private get flocks() {
    return [this.butterflies, this.bees, this.ladybugs, this.dragonflies, this.birds, this.gulls];
  }

  /** Whether there are any to be seen, which is up to the player. */
  get areOut() {
    return CHOSEN.animals;
  }

  get birdsAwake() {
    return this.whereAwake(this.birds);
  }
  get gullsAwake() {
    return this.whereAwake(this.gulls);
  }
  private whereAwake({ animals }: Flock) {
    return this.areOut ? animals.filter(({ awake }) => awake > 0.5).map(({ at }) => at) : [];
  }

  /** The bee that is the closest to a spot, or null while they sleep. */
  closestBee({ x, y, z }: { x: number; y: number; z: number }) {
    if (!this.areOut) return null;
    let [closest, least]: [THREE.Vector3 | null, number] = [null, Infinity];
    for (const { at, awake } of this.bees.animals) {
      const distance = awake > 0.5 ? (at.x - x) ** 2 + (at.y - y) ** 2 + (at.z - z) ** 2 : Infinity;
      if (distance < least) [closest, least] = [at, distance];
    }
    return closest;
  }

  /**
   * `dark` goes from 0 by day to 1 at night, `wet` from 0 in nice weather to 1 in heavy rain or snow, `eye` is where
   * the camera is, and `height` how many pixels high the picture is.
   */
  update(seconds: number, visitors: readonly Visitor[], dark: number, wet: number, eye: THREE.Vector3, height: number) {
    this.root.visible = this.areOut;
    if (!this.root.visible) return;
    this.time += seconds;
    this.visitors = visitors;
    this.isBedtime = Math.max(dark, wet) >= BEDTIME[0] / 2;
    this.inviteGuest(seconds, visitors);
    this.fireflies.update(this.time, seconds, dark * (1 - wet), height, (at) => {
      // From further away nobody could tell
      if (at.distanceToSquared(eye) < SEEN.butterflies ** 2) this.goAround(at, ROOM.fireflies, seconds);
    });
    for (const flock of [this.butterflies, this.bees, this.ladybugs, this.dragonflies, this.birds, this.gulls]) {
      // Birds don't mind the weather, and ladybugs sleep where they are
      const [isBird, isLadybug] = [flock === this.birds || flock === this.gulls, flock === this.ladybugs];
      const tired = Math.max(isLadybug ? 0 : dark, isBird ? 0 : wet);
      for (const animal of flock.animals) {
        const step = (tired < animal.bedtime ? seconds : -seconds) / LEAVES;
        animal.awake = THREE.MathUtils.clamp(animal.awake + step, 0, 1);
      }
    }
    this.butterflies.update(eye, (animal, i) => this.moveButterfly(animal, i, seconds, visitors));
    this.bees.update(eye, (animal) => this.moveBee(animal, seconds));
    this.ladybugs.update(eye, (animal) => this.crawl(animal, seconds));
    this.dragonflies.update(eye, (animal) => this.moveDragonfly(animal, seconds));
    this.birds.update(eye, (animal) => this.moveBird(animal, seconds, visitors));
    this.gulls.update(eye, (animal, i) => this.glide(animal, i, seconds));
  }

  dispose() {
    disposeTree(this.root);
    this.fireflies.dispose();
    for (const top of this.logTops) top.dispose();
    for (const { mesh } of this.flocks) {
      (mesh.material as THREE.Material).dispose();
      mesh.dispose();
    }
  }

  /** Whether someone is so close to a spot that it's no place to stay for one that needs this much room. */
  private isTaken({ x, y, z }: Spot, room: number) {
    const spot = this.way.set(x, y, z);
    return this.visitors.some((visitor) => visitor.awayFrom(spot, room * AROUND.stay) < Infinity);
  }

  /**
   * Keeps what's at a spot out of everyone, so many metres away from them. Whatever has a speed turns away before it
   * gets there. `roomAt` is for those who go to someone.
   */
  private goAround(
    at: THREE.Vector3,
    room: number,
    seconds: number,
    speed?: THREE.Vector3,
    roomAt: (visitor: Visitor) => number = () => room,
  ) {
    const { way, visitors } = this;
    for (const visitor of visitors) {
      const wants = roomAt(visitor);
      for (let i = 0; i < AROUND.tries; i++) {
        const near = Math.max(0, wants) * AROUND.from;
        const distance = visitor.awayFrom(at, near, way);
        if (distance >= near) break;
        // Not into the ground, which they lie on
        if (way.y < 0 && at.y - land.floorHeight(at.x, at.z) < room) way.y = 0;
        if (way.lengthSq() < 1e-4) way.set(at.x - visitor.x, 0, at.z - visitor.z);
        if (way.lengthSq() < 1e-4) way.set(0, 1, 0);
        way.normalize();
        const towards = speed ? -speed.dot(way) : 0;
        if (speed && towards > 0 && i === 0) {
          const share = Math.min(1, (near - distance) / (near - wants));
          const turned = distance < wants ? towards : towards * (1 - Math.exp(-AROUND.turns * share * seconds));
          speed.addScaledVector(way, turned);
          speed.y += turned * AROUND.up;
        }
        if (distance >= wants) break;
        at.addScaledVector(way, wants - distance);
      }
    }
  }

  /** Every now and then a butterfly comes to sit on the head of someone who has been still for a while. */
  private inviteGuest(seconds: number, visitors: readonly Visitor[]) {
    if (this.guest) {
      this.guest.left -= seconds;
      if (!this.isBedtime && this.guest.left > 0 && (visitors[this.guest.visitor]?.still ?? 0) > 0.3) return;
      // Off it goes
      const animal = this.butterflies.animals[this.guest.animal];
      if (animal) {
        animal.resting = false;
        animal.target
          .copy(animal.at)
          .add(new THREE.Vector3(between(Math.random, -3, 3), 1.2, between(Math.random, -3, 3)));
        animal.left = 2;
        // With a start, faster than whoever jumps up under it
        animal.speed.set(0, 2.5, 0);
      }
      this.guest = null;
      this.nextGuest = between(Math.random, ...GUESTS.between);
      return;
    }
    this.nextGuest -= seconds;
    if (this.nextGuest > 0 || this.isBedtime) return;
    this.nextGuest = 2;
    // None of them leave their flowers for the beach, or the dock
    const visitor = visitors.findIndex(
      ({ still, x, z }) =>
        still > GUESTS.still &&
        !isUnderRoof(land, x, z, TENTS.margin) &&
        this.flowers.some((flower) => Math.hypot(flower.x - x, flower.z - z) < GUESTS.near),
    );
    const someone = visitors[visitor];
    if (!someone) return;
    let nearest = 0;
    this.butterflies.animals.forEach((animal, i, all) => {
      if (distanceTo(animal, someone) < distanceTo(all[nearest] ?? animal, someone)) nearest = i;
    });
    this.guest = { animal: nearest, visitor, left: between(Math.random, ...GUESTS.stay) };
  }

  /** Whether a butterfly sits on this visitor's head right now. */
  sitsOn(visitor: Visitor) {
    const { guest } = this;
    return (
      this.root.visible &&
      guest !== null &&
      this.visitors[guest.visitor] === visitor &&
      !!this.butterflies.animals[guest.animal]?.resting
    );
  }

  private moveButterfly(animal: Animal, index: number, seconds: number, visitors: readonly Visitor[]) {
    const visitor = this.guest?.animal === index ? visitors[this.guest.visitor] : undefined;
    if (visitor) {
      animal.target.copy(visitor.head);
      animal.resting = animal.at.distanceTo(animal.target) < LANDS;
      if (animal.resting) animal.at.copy(animal.target);
    } else {
      const scared = visitors.some((person) => person.still < 0.5 && distanceTo(animal, person) < 1.3);
      animal.left -= seconds;
      if (animal.resting && (scared || this.isTaken(animal.at, ROOM.butterflies))) animal.left = 0;
      if (animal.left <= 0) {
        const rests = !animal.resting && Math.random() < 0.45;
        for (let i = 0; i < TENTS.tries; i++) {
          const flower = pick(this.flowers);
          const near = Math.hypot(flower.x - animal.home.x, flower.z - animal.home.z) < 9;
          const spot = near || Math.random() < 0.1 ? flower : animal.home;
          animal.target.set(spot.x, spot.y + 0.02, spot.z);
          if (!rests) {
            animal.target.x += between(Math.random, -2.5, 2.5);
            animal.target.z += between(Math.random, -2.5, 2.5);
            animal.target.y = land.floorHeight(animal.target.x, animal.target.z) + between(Math.random, 0.6, 1.9);
          }
          if (!isClear(animal.at, animal.target) || this.isTaken(animal.target, ROOM.butterflies)) continue;
          animal.home = spot;
          break;
        }
        animal.resting = false;
        animal.left = rests ? between(Math.random, 5, 9) : between(Math.random, 1.5, 4);
      }
      if (animal.at.distanceTo(animal.target) < 0.05) animal.resting = true;
    }

    if (animal.resting) {
      animal.speed.set(0, 0, 0);
      // Slowly opening and closing
      animal.beat += seconds * 2.4;
      animal.wings = 0.75 + Math.sin(animal.beat) * 0.55;
      return;
    }
    const { x, z } = animal.at;
    const distance = fly(animal, seconds, visitor ? 2.4 : 1.5, 2.6);
    animal.beat += seconds * 24;
    animal.wings = 0.3 + Math.sin(animal.beat) * 0.95;
    // Up with every beat, and never quite straight, until it's about to land
    const loose = Math.min(1, distance);
    animal.at.y += Math.cos(animal.beat * 0.5) * 0.5 * loose * seconds;
    animal.at.x += Math.sin(this.time * 3.1 + index) * 0.5 * loose * seconds;
    animal.at.z += Math.cos(this.time * 2.7 + index * 2) * 0.5 * loose * seconds;
    if (stopAtTent(animal, x, z)) {
      animal.left = 0;
      if (visitor && this.guest) this.guest.left = 0;
    }
    // The closer it is to the head it sits down on, the less room it needs there
    const least = visitor ? (animal.at.distanceTo(animal.target) - LANDS) / 2 : 0;
    this.goAround(animal.at, ROOM.butterflies, seconds, animal.speed, (person) =>
      person === visitor ? Math.min(ROOM.butterflies, least) : ROOM.butterflies,
    );
  }

  private moveBee(animal: Animal, seconds: number) {
    animal.left -= seconds;
    if (animal.left <= 0 || this.isTaken(animal.home, ROOM.bees)) {
      // On to the next flower nearby that nobody lies on
      const isGood = (flower: Spot) => isClear(animal.at, flower) && !this.isTaken(flower, ROOM.bees);
      let next = pick(this.flowers);
      for (let i = 0; i < FLOWERS; i++) {
        const other = pick(this.flowers);
        const isCloser = distanceTo(animal, other) < distanceTo(animal, next) && distanceTo(animal, other) > 0.3;
        if (isCloser && isGood(other)) next = other;
      }
      if (isGood(next)) animal.home = next;
      animal.left = between(Math.random, 2, 5);
    }
    const { x, y, z } = animal.home;
    const hover = this.time * 2 + animal.scale * 40;
    animal.target.set(
      x + Math.sin(hover) * 0.09,
      y + 0.09 + Math.sin(hover * 1.7) * 0.05,
      z + Math.cos(hover * 0.8) * 0.09,
    );
    const { x: beforeX, z: beforeZ } = animal.at;
    fly(animal, seconds, 2.2, 5);
    if (stopAtTent(animal, beforeX, beforeZ)) animal.left = 0;
    this.goAround(animal.at, ROOM.bees, seconds, animal.speed);
    animal.beat += seconds * 70;
    animal.wings = 0.35 + Math.sin(animal.beat) * 0.6;
  }

  /** Walks a little over its log or rock, and stops to think, for as long as it likes. */
  private crawl(animal: Animal, seconds: number) {
    const { at, home, target } = animal;
    const topAt = this.crawled.get(home);
    if (!topAt) return;
    const [dx, dz] = [target.x - at.x, target.z - at.z];
    const distance = Math.hypot(dx, dz);
    animal.left -= seconds;
    if (animal.left <= 0) {
      const turn = Math.random() * Math.PI * 2;
      const far = between(Math.random, 0.05, 0.3);
      const [x, z] = [at.x + Math.sin(turn) * far, at.z + Math.cos(turn) * far];
      // Not where it gets steep, or where someone sits
      const [here, there] = [topAt(at.x, at.z), topAt(x, z)];
      if (here === null || there === null || Math.abs(there - here) > far) return;
      if (this.isTaken({ x, y: there, z }, LADYBUG)) return;
      target.set(x, there, z);
      animal.left = far / 0.07 + (Math.random() < 0.5 ? between(Math.random, 1, 9) : 0);
    } else if (distance > 0.01) {
      const heading = Math.atan2(dx, dz);
      animal.heading = turnTo(animal, heading, seconds * 4);
      const pace = Math.min(distance, seconds * 0.07) * Math.max(0, Math.cos(heading - animal.heading));
      at.x += Math.sin(heading) * pace;
      at.z += Math.cos(heading) * pace;
    }
    at.y = topAt(at.x, at.z) ?? at.y;
    const [aheadX, aheadZ] = [at.x + Math.sin(animal.heading) * 0.03, at.z + Math.cos(animal.heading) * 0.03];
    animal.pitch = -Math.atan2((topAt(aheadX, aheadZ) ?? at.y) - at.y, 0.03);
  }

  private moveDragonfly(animal: Animal, seconds: number) {
    animal.left -= seconds;
    if (animal.left <= 0) {
      // A quick dash, and then it hangs still
      animal.left = between(Math.random, 0.8, 3);
      const x = animal.home.x + between(Math.random, -4, 4);
      const z = animal.home.z + between(Math.random, -4, 4);
      const y = Math.max(0, land.floorHeight(x, z)) + between(Math.random, 0.45, 1.3);
      if (isClear(animal.at, { x, z }) && !this.isTaken({ x, y, z }, ROOM.dragonflies)) animal.target.set(x, y, z);
    }
    const { x: beforeX, z: beforeZ } = animal.at;
    fly(animal, seconds, 6, 7);
    if (stopAtTent(animal, beforeX, beforeZ)) animal.left = 0;
    this.goAround(animal.at, ROOM.dragonflies, seconds, animal.speed);
    animal.beat += seconds * 60;
    animal.wings = Math.sin(animal.beat) * 0.35;
  }

  /** Hops and pecks, and flies off when someone comes too close. */
  private moveBird(animal: Animal, seconds: number, visitors: readonly Visitor[]) {
    const { at, target } = animal;
    if (!animal.resting) {
      const distance = Math.hypot(target.x - at.x, target.z - at.z);
      const whole = Math.max(1, Math.hypot(target.x - animal.home.x, target.z - animal.home.z));
      const done = THREE.MathUtils.clamp(1 - distance / whole, 0, 1);
      const pace = 6.5 * Math.min(1, 0.35 + done * 4, 0.12 + distance * 0.35);
      const [dx, dz] = [(target.x - at.x) / Math.max(distance, 0.01), (target.z - at.z) / Math.max(distance, 0.01)];
      at.x += dx * pace * seconds;
      at.z += dz * pace * seconds;
      // Over the treetops, if it goes far
      const height = Math.sin(Math.PI * Math.sqrt(done)) * Math.min(7.5, whole * 0.35);
      const floor = THREE.MathUtils.lerp(animal.home.y, target.y, done);
      at.y += (Math.max(floor + height, land.terrainHeight(at.x, at.z)) - at.y) * (1 - Math.exp(-6 * seconds));
      animal.heading = turnTo(animal, Math.atan2(dx, dz), seconds * 7);
      animal.beat += seconds * 26;
      animal.wings = 0.15 + Math.sin(animal.beat) * 0.9;
      animal.pitch = 0;
      this.goAround(at, ROOM.birds, seconds);
      // Someone got to where it was going to land
      if (distance < 8 && this.isTaken(target, ROOM.birds)) {
        this.sendAway(animal, visitors);
        return;
      }
      if (distance > 0.12) return;
      at.copy(target);
      animal.home = { x: at.x, y: at.y, z: at.z };
      animal.resting = true;
      animal.left = 1;
      return;
    }

    // Folded against its sides
    animal.wings = -1.25;
    if (visitors.some((person) => distanceTo(animal, person) < (person.still > 3 ? 1.3 : 3.2))) {
      this.sendAway(animal, visitors);
      return;
    }
    animal.left -= seconds;
    animal.beat += seconds;
    const hop = animal.home;
    if (animal.left <= 0) {
      animal.left = between(Math.random, 0.7, 2.6);
      animal.beat = 0;
      const turn = animal.heading + between(Math.random, -1.4, 1.4);
      const far = Math.random() < 0.6 ? between(Math.random, 0.15, 0.4) : 0;
      const [x, z] = [at.x + Math.sin(turn) * far, at.z + Math.cos(turn) * far];
      const y = land.terrainHeight(x, z);
      if (y > DRY && isFree({ x, y: 0, z }, 0.4, 2.4)) animal.home = { x, y, z };
      if (far) animal.heading = turn;
    }
    // A hop, and then a few pecks
    const jump = Math.min(1, animal.beat / 0.22);
    at.x += (hop.x - at.x) * Math.min(1, seconds * 14);
    at.z += (hop.z - at.z) * Math.min(1, seconds * 14);
    at.y = surfaceAt(land, at.x, at.z, at.y, 0.5).height + Math.sin(jump * Math.PI) * 0.07;
    animal.pitch = animal.beat > 0.5 ? Math.max(0, Math.sin(animal.beat * 9)) * 0.55 : 0;
  }

  private sendAway(animal: Animal, visitors: readonly Visitor[]) {
    for (let i = 0; i < 40; i++) {
      const spot = randomSpot(Math.random);
      const distance = distanceTo(animal, spot);
      if (spot.y < 1.1 || distance < 8 || distance > 26 || !isFree(spot, 0.8, 2.4)) continue;
      if (visitors.some(({ x, z }) => Math.hypot(spot.x - x, spot.z - z) < 7) || !isClear(animal.at, spot)) continue;
      animal.home = { x: animal.at.x, y: animal.at.y, z: animal.at.z };
      animal.target.set(spot.x, spot.y, spot.z);
      animal.resting = false;
      if (this.root.visible) this.onTakeOff(animal.at);
      return;
    }
  }

  /** Wide circles over the sea, with a few beats now and then. */
  private glide(animal: Animal, index: number, seconds: number) {
    const { least, most, count } = GULLS;
    const reach = land.half * (least + ((most - least) * index) / (count - 1));
    const turn = this.time * (4.2 / reach) * (index % 2 ? 1 : -1) + index * 1.9;
    const way = index % 2 ? 1 : -1;
    animal.at.set(
      Math.cos(turn) * reach,
      animal.home.y + Math.sin(this.time * 0.35 + index) * 1.4,
      Math.sin(turn) * reach + 8,
    );
    animal.heading = Math.atan2(-Math.sin(turn) * way, Math.cos(turn) * way);
    const beats = Math.max(0, Math.sin(this.time * 0.5 + index * 2.3)) ** 2;
    animal.beat += seconds * 8;
    animal.wings = 0.14 + Math.sin(animal.beat) * 0.55 * beats;
  }
}
