import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, isUnderRoof, surfaceAt, topOf, type Point } from '@campfire/shared';

import { CHOSEN } from './chosen';
import type { Figure } from './figure';
import { Fireflies } from './fireflies';
import { FlowerMap } from './flower-map';
import { land } from './here';
import { painted } from './painted';
import { seedOf } from './rounds';
import { Route, type Stop } from './route';
import { changeShader, isFree, onGround, randomSpot, type Spot } from './scatter';
import { sharedTime } from './shared-time';
import { disposeTree, toon } from './toon';
import { LogTop } from './wood';

/** A player, as the animals see them. */
export interface Visitor {
  /** Who they are, the same on every screen. */
  readonly id: string;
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
  /** Where it is in its wing beat. */
  beat: number;
  /** How far up its wings are, in radians. */
  wings: number;
  resting: boolean;
  /** Where it goes when, and where it lives. */
  route: Route;
  home: Spot;
  scale: number;
  /** How dark it has to be for it to go to sleep, and how much of it is still there, from 0 to 1. */
  bedtime: number;
  awake: number;
}

/** How many there are on an island with this much land, in square metres. Few enough ladybugs that it's nice to find one. */
const LAND = 5000;
const COUNTS = { butterflies: 26, bees: 18, ladybugs: 7, dragonflies: 12, birds: 14 };
type Kind = keyof typeof COUNTS;
const some = (kind: Kind) => ({ length: Math.round((COUNTS[kind] * land.area) / LAND) });
/** Everything about one animal is up to these, so it's the same on every screen, whatever else there is. */
const chancesOf = (...about: readonly (string | number)[]) => createRandom(seedOf(...about));
/** How far from the middle gulls circle, as shares of half the island, and how many of them. */
const GULLS = { least: 0.35, most: 0.85, count: 9 };
/**
 * How far the small ones stay away from tents, how closely they look at the way there, how many they try, and
 * how far from its middle no tent gets, in metres.
 */
const TENTS = { margin: 0.35, wings: 0.12, step: 0.3, tries: 12, reach: 6 };
/** How much room each kind needs between its middle and someone, for its wings not to touch them, in metres. */
const ROOM = { butterflies: 0.2, bees: 0.12, dragonflies: 0.22, birds: 0.3, fireflies: 0.12 } as const;
/**
 * How they go around someone: from how many times their room on they turn away, how hard, by the second, and how much
 * of that is up. They're never pushed out more than so many times in one picture. Where they sit down or stay for a
 * while they need more room than to get by.
 */
const AROUND = { from: 3, turns: 14, up: 0.6, tries: 8, stay: 1.5 };
/** Closer to someone's head than this, in metres, a butterfly that sits down there needs no room anymore. */
const LANDS = 0.06;
/**
 * Where each kind goes: to how many places, how far from where it lives, in metres, and for how long it stays, in seconds.
 * It gets to a place at `pace` metres a second, which is slower than it can fly, as it never flies quite straight.
 */
const BUTTERFLY = {
  stops: 16,
  far: 8,
  pace: 1.1,
  sits: 0.45,
  sitsFor: [4, 8],
  fliesFor: [0.3, 2],
  aside: 2.5,
  high: [0.6, 1.9],
} as const;
/** Bees go to the closest of so many flowers, but not to the one they're at, and hover so high above it. */
const BEE = { stops: 18, far: 5, pace: 1.7, stays: [1.5, 4], looks: 3, same: 0.3, above: 0.09 } as const;
const DRAGONFLY = { stops: 16, far: 4, pace: 4, stays: [0.6, 2.6], high: [0.45, 1.3] } as const;
const LADYBUG = { stops: 14, far: [0.05, 0.3], pace: 0.07, thinks: 0.5, thinksFor: [1, 9], room: 0.03 } as const;
/** Birds stay for a while, hop around there, and fly on. */
const BIRD = { stops: 7, far: [8, 26], pace: 4.6, stays: [45, 130] } as const;
const HOP = {
  stops: 12,
  likely: 0.6,
  far: [0.15, 0.4],
  turn: 1.4,
  stays: [0.7, 2.6],
  takes: 0.22,
  high: 0.07,
  pecks: 0.5,
} as const;
/** Whoever was still for less than `calm` seconds scares a butterfly that sits this close, in metres. */
const SCARED = { near: 1.3, calm: 0.5 };
/** Flowers this close to a spot count as being there, in metres. */
const NEAR = { home: 1.5, stop: 2.5 };
/** Birds hop around above this height, where no wave gets, in metres. */
const DRY = 0.3;
/**
 * When a butterfly visits someone's head: after how long of holding still, how close to flowers in metres, how long it
 * stays, and how often one of everyone gets a visit, in seconds.
 */
const GUESTS = { still: 20, near: 4, stay: [8, 25], every: 100, moves: 0.3 } as const;
/** Animals go to sleep, and get up, one after the other while it's this dark, from 0 to 1. */
const BEDTIME = [0.3, 0.85] as const;
/** How many spots are looked at for a home, and how high up those of dragonflies and birds are, in metres. */
const HOMES = 400;
const SHORE = { low: -0.8, high: 0.3 };
const MEADOW = 1.1;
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
/** When the time is suddenly another one by more than this, in seconds, all animals are put where they should be. */
const JUMPS = 1;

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

  /** `routes` is where each of them goes, and `seen` how far away they can be seen, in metres. */
  constructor(
    kind: string,
    parts: THREE.BufferGeometry[],
    routes: Route[],
    tints: string[],
    private seen = Infinity,
  ) {
    const geometry = mergeGeometries(parts);
    this.angles = new THREE.InstancedBufferAttribute(new Float32Array(routes.length), 1);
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

    this.mesh = new THREE.InstancedMesh(geometry, material, routes.length);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    // They move, past the bounds they started with
    this.mesh.frustumCulled = false;
    this.colors = routes.map((_, i) => new THREE.Color(tints[i % tints.length] ?? '#fff'));
    this.colors.forEach((color, i) => this.mesh.setColorAt(i, color));
    this.mesh.instanceColor?.setUsage(THREE.DynamicDrawUsage);
    this.animals = routes.map((route, i) => {
      const random = chancesOf(kind, i, 'looks');
      const { x, y, z } = route.stop;
      const at = new THREE.Vector3(x, y, z);
      return {
        at,
        speed: new THREE.Vector3(),
        target: at.clone(),
        scale: between(random, 0.85, 1.2),
        bedtime: between(random, ...BEDTIME),
        heading: random() * Math.PI * 2,
        beat: random() * Math.PI * 2,
        pitch: 0,
        wings: 0,
        resting: false,
        route,
        home: { x, y, z },
        awake: 1,
      };
    });
  }

  /**
   * Lets the animals around the camera move, and puts them where they are now. The others, or all of them if it's `anew`, are
   * put where they should be at this time by `place`.
   */
  update(
    eye: THREE.Vector3,
    time: number,
    anew: boolean,
    place: (animal: Animal, index: number) => void,
    move: (animal: Animal, index: number) => void,
  ) {
    const { helper, mesh, seen } = this;
    const nearnessOf = ({ at }: Animal) =>
      seen === Infinity ? 1 : Math.min(1, (seen - at.distanceTo(eye)) / (seen * FADES));
    const drawn: number[] = [];
    this.animals.forEach((animal, i) => {
      animal.route.follow(time);
      if (anew || nearnessOf(animal) <= 0) place(animal, i);
      const nearness = nearnessOf(animal);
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

/** Whatever has a roof, on the island that is there now. */
let known: { land: typeof land; roofs: readonly Point[] } | null = null;
function roofs() {
  if (known?.land !== land)
    known = { land, roofs: land.props.filter(({ kind }) => kind === 'tent' || kind === 'shelter') };
  return known.roofs;
}

/** Whether a small one gets from one spot to another without flying through a tent. */
function isClear(from: Point, to: Point) {
  const { x, z } = to;
  const reach = TENTS.reach + Math.hypot(x - from.x, z - from.z);
  if (!roofs().some((roof) => (roof.x - x) ** 2 + (roof.z - z) ** 2 < reach ** 2)) return true;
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

/** Stays where it is. */
const standing = (spot: Spot) => new Route([{ ...spot, stays: 60 }], 1);

/** Looks for a spot that's good enough, so many times, and takes `otherwise` if there's none. */
function look<Found>(tries: number, find: () => Found | null, otherwise: Found) {
  for (let i = 0; i < tries; i++) {
    const found = find();
    if (found) return found;
  }
  return otherwise;
}

/** Along the shore: a quick dash, and then one hangs still in the air. */
function dragonflyRoute(index: number) {
  const random = chancesOf('dragonflies', index);
  const { x, z } = land.decks[0] ?? land.spawn;
  const home = look(
    HOMES,
    () => {
      const spot = randomSpot(random);
      return spot.y > SHORE.low && spot.y < SHORE.high ? spot : null;
    },
    onGround(x, z),
  );
  const { stops, far, pace, stays, high } = DRAGONFLY;
  const there: Stop[] = [];
  let from: Spot = home;
  for (let i = 0; i < stops; i++) {
    from = look(
      TENTS.tries,
      () => {
        const [dx, dz, up] = [between(random, -far, far), between(random, -far, far), between(random, ...high)];
        const spot = { x: home.x + dx, y: 0, z: home.z + dz };
        spot.y = Math.max(0, land.floorHeight(spot.x, spot.z)) + up;
        return isClear(from, spot) ? spot : null;
      },
      from,
    );
    there.push({ ...from, stays: between(random, ...stays) });
  }
  return new Route(there, pace, random());
}

/** Walks a little over its log or rock, and stops to think, for as long as it likes. */
function ladybugRoute(random: () => number, prop: Spot, topAt: (x: number, z: number) => number | null) {
  const { stops, far, pace, thinks, thinksFor } = LADYBUG;
  const there: Stop[] = [];
  let from: Spot = { x: prop.x, y: topAt(prop.x, prop.z) ?? prop.y, z: prop.z };
  for (let i = 0; i < stops; i++) {
    from = look(
      TENTS.tries,
      () => {
        const [turn, long] = [random() * Math.PI * 2, between(random, ...far)];
        const [x, z] = [from.x + Math.sin(turn) * long, from.z + Math.cos(turn) * long];
        // Not where it gets steep
        const y = topAt(x, z);
        return y === null || Math.abs(y - from.y) > long ? null : { x, y, z };
      },
      from,
    );
    const [isThinking, long] = [random() < thinks, between(random, ...thinksFor)];
    there.push({ ...from, stays: isThinking ? long : 0 });
  }
  return new Route(there, pace, random());
}

/** From one spot in the meadows to the next. */
function birdRoute(index: number) {
  const random = chancesOf('birds', index);
  const isGood = (spot: Spot) => spot.y > MEADOW && isFree(spot, 0.8, 2.4);
  let from = look(
    HOMES,
    () => {
      const spot = randomSpot(random);
      return isGood(spot) ? spot : null;
    },
    onGround(land.spawn.x, land.spawn.z),
  );
  const { stops, far, pace, stays } = BIRD;
  const there: Stop[] = [{ ...from, stays: between(random, ...stays) }];
  for (let i = 1; i < stops; i++) {
    const next = look(
      TENTS.tries * 2,
      () => {
        const [turn, long] = [random() * Math.PI * 2, between(random, ...far)];
        const spot = onGround(from.x + Math.sin(turn) * long, from.z + Math.cos(turn) * long);
        return isGood(spot) ? spot : null;
      },
      null,
    );
    if (!next) break;
    from = next;
    there.push({ ...from, stays: between(random, ...stays) });
  }
  return new Route(there, pace, random());
}

/** The hops of a bird around a spot: some on the spot, for it to look around. */
function hopsAround(spot: Spot, ...about: readonly (string | number)[]) {
  const random = chancesOf(...about);
  const { stops, likely, far, turn, stays } = HOP;
  const there: Stop[] = [];
  let [from, heading] = [spot, random() * Math.PI * 2];
  for (let i = 0; i < stops; i++) {
    const [hops, turns, long] = [random() < likely, between(random, -turn, turn), between(random, ...far)];
    const next = onGround(from.x + Math.sin(heading + turns) * long, from.z + Math.cos(heading + turns) * long);
    if (i && hops && next.y > DRY && isFree(next, 0.4, 2.4)) [from, heading] = [next, heading + turns];
    there.push({ ...from, stays: between(random, ...stays) });
  }
  return new Route(there, Infinity, random());
}

/** How high up a bird is on its way, in metres: over the treetops, if it goes far. */
const heightOf = (done: number, whole: number) => Math.sin(Math.PI * Math.sqrt(done)) * Math.min(7.5, whole * 0.35);

/** Puts one where it would be by now if nobody was in its way. */
function putOnItsWay(animal: Animal) {
  const { at, route, speed, target } = animal;
  target.copy(route.stop);
  at.copy(route.from).lerp(target, route.done);
  speed.set(0, 0, 0);
  animal.resting = false;
  animal.heading = route.heading;
}

/**
 * Everything on the island that has a life of its own. It only looks nice, but everyone sees the same: where an animal goes
 * is up to its route and the time, and it only makes way for people.
 */
export class Creatures {
  readonly root = new THREE.Group();
  private butterflies: Flock;
  private bees: Flock;
  private ladybugs: Flock;
  private dragonflies: Flock;
  private birds: Flock;
  private gulls: Flock;
  /** The time everyone shares, in seconds, and the same for waves. */
  private time = -Infinity;
  private waves = 0;
  /** Hears when a bird flies off. */
  onTakeOff: (at: THREE.Vector3) => void = () => {};
  /** The butterfly that is on, or on its way to, someone's head. */
  private guest: { animal: number; id: string } | null = null;
  /** The last visit that is over, as there's only one each time. */
  private visited = -1;
  private visitors: readonly Visitor[] = [];
  /** How high what each ladybug crawls over is at a spot, by where it lives. */
  private crawled = new Map<Route, (x: number, z: number) => number | null>();
  private unplanned = new Map<Route, () => Route>();
  /** Where birds hop around at each of their stops, and where those go who were scared, until it's time for the next stop. */
  private hops = new Map<Stop, Route>();
  private scared = new Map<Animal, { count: number; to: Stop }>();
  private logTops: LogTop[] = [];
  /** Nobody comes to visit anymore. */
  private isBedtime = false;
  private fireflies: Fireflies;
  private map = new FlowerMap([]);
  private lastFlower: Spot | undefined;
  private way = new THREE.Vector3();

  constructor(private flowers: readonly Spot[]) {
    this.lookForFlowers();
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
      'butterflies',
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
      Array.from(some('butterflies'), (_, i) => this.butterflyRoute(i)),
      ['#ffb347', '#8fc7ff', '#ff9ec4', '#fff3a8', '#c9a7ff', '#ffffff'],
      SEEN.butterflies,
    );
    this.bees = new Flock(
      'bees',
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
      Array.from(some('bees'), (_, i) => this.beeRoute(i)),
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
      'ladybugs',
      [
        part(ball(0, 0.008, 0, [0.04, 0.03, 0.046]), '#ffffff'),
        part(ball(0, 0.012, 0.042, [0.021, 0.017, 0.016]), '#3a2530'),
        ...spots,
      ],
      Array.from(some('ladybugs'), (_, i) => {
        const random = chancesOf('ladybugs', i);
        const prop = lowTops[Math.floor(random() * lowTops.length)];
        if (!prop) return standing({ x: 0, y: 0, z: 0 });
        let topAt = (x: number, z: number) => topOf(prop, x, z);
        if (prop.kind === 'log') {
          // None of them is as round as the one players climb on
          const top = new LogTop(logs.indexOf(prop), prop);
          this.logTops.push(top);
          topAt = (x, z) => top.at(x, z);
        }
        // Finding out how high things are takes a while, so its way is only made up once someone gets there
        const here = standing(prop);
        this.unplanned.set(here, () => {
          const route = ladybugRoute(random, prop, topAt);
          this.crawled.set(route, topAt);
          return route;
        });
        return here;
      }),
      ['#e5453c', '#ef8a30', '#d63a52'],
      SEEN.ladybugs,
    );
    this.dragonflies = new Flock(
      'dragonflies',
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
      Array.from(some('dragonflies'), (_, i) => dragonflyRoute(i)),
      ['#6fd3e8', '#7fa8ff', '#74dba0'],
      SEEN.dragonflies,
    );
    this.birds = new Flock(
      'birds',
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
      Array.from(some('birds'), (_, i) => birdRoute(i)),
      ['#8fbdf0', '#f3a58f', '#f6d27a', '#c7b2ea', '#b9a18c'],
      SEEN.birds,
    );
    this.gulls = new Flock(
      'gulls',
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
      Array.from({ length: GULLS.count }, (_, i) =>
        standing({ x: 0, y: between(chancesOf('gulls', i), 12, 19), z: 0 }),
      ),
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
    // Whoever just came, or was away for a while, finds all of them where they are by now
    const anew = Math.abs(sharedTime.exact - this.time) > JUMPS;
    this.time = sharedTime.exact;
    this.waves = sharedTime.short;
    this.visitors = visitors;
    if (this.flowers.at(-1) !== this.lastFlower) {
      this.lookForFlowers();
      this.butterflies.animals.forEach((animal, i) => (animal.route = this.butterflyRoute(i)));
      this.bees.animals.forEach((animal, i) => (animal.route = this.beeRoute(i)));
    }
    this.isBedtime = Math.max(dark, wet) >= BEDTIME[0] / 2;
    this.inviteGuest(visitors);
    this.fireflies.update(this.waves, seconds, dark * (1 - wet), height, (at) => {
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
    const { time } = this;
    const onItsWay = (animal: Animal) => putOnItsWay(animal);
    this.butterflies.update(eye, time, anew, onItsWay, (animal, i) => this.moveButterfly(animal, i, seconds));
    this.bees.update(eye, time, anew, onItsWay, (animal) => this.moveBee(animal, seconds));
    this.ladybugs.update(eye, time, anew, onItsWay, (animal) => this.crawl(animal, seconds));
    this.dragonflies.update(eye, time, anew, onItsWay, (animal) => this.moveDragonfly(animal, seconds));
    this.birds.update(
      eye,
      time,
      anew,
      (animal, i) => this.placeBird(animal, i),
      (animal, i) => this.moveBird(animal, i, seconds),
    );
    this.gulls.update(eye, time, false, onItsWay, (animal, i) => this.glide(animal, i, seconds));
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

  private lookForFlowers() {
    this.map = new FlowerMap(this.flowers);
    this.lastFlower = this.flowers.at(-1);
  }

  /** Lives by some flower. Wherever there are many of them, there are many of those who live there. */
  private homeAt(random: () => number): Spot {
    const spot = randomSpot(random);
    if (!this.flowers.length) return spot;
    const find = () => {
      Object.assign(spot, land.anywhere(random));
      return this.map.closest(spot, NEAR.home);
    };
    return look(HOMES, find, this.flowers[0] ?? spot);
  }

  /** Flutters around its flowers, and sits down on some. */
  private butterflyRoute(index: number) {
    const random = chancesOf('butterflies', index);
    const home = this.homeAt(random);
    const { stops, far, pace, sits, sitsFor, fliesFor, aside, high } = BUTTERFLY;
    const there: Stop[] = [];
    let from: Stop = { ...home, stays: 0, rests: true };
    for (let i = 0; i < stops; i++) {
      const rests = !from.rests && random() < sits;
      const spot = look<Spot>(
        TENTS.tries,
        () => {
          const [x, z] = [home.x + between(random, -far, far), home.z + between(random, -far, far)];
          const [dx, dz, up] = [
            between(random, -aside, aside),
            between(random, -aside, aside),
            between(random, ...high),
          ];
          const flower = this.map.closest({ x, z }, NEAR.stop);
          if (!flower) return null;
          const next = { x: flower.x, y: flower.y + 0.02, z: flower.z };
          if (!rests) {
            next.x += dx;
            next.z += dz;
            next.y = land.floorHeight(next.x, next.z) + up;
          }
          return isClear(from, next) ? next : null;
        },
        from,
      );
      from = {
        x: spot.x,
        y: spot.y,
        z: spot.z,
        rests,
        stays: rests ? between(random, ...sitsFor) : between(random, ...fliesFor),
      };
      there.push(from);
    }
    return new Route(there, pace, random());
  }

  /** From one flower to the next. */
  private beeRoute(index: number) {
    const random = chancesOf('bees', index);
    const home = this.homeAt(random);
    const { stops, far, pace, stays, looks, same, above } = BEE;
    const there: Stop[] = [];
    let from = home;
    for (let i = 0; i < stops; i++) {
      let [next, least]: [Spot, number] = [from, Infinity];
      for (let seen = 0, tries = 0; seen < looks && tries < TENTS.tries; tries++) {
        const [x, z] = [home.x + between(random, -far, far), home.z + between(random, -far, far)];
        const flower = this.map.closest({ x, z }, NEAR.home);
        if (!flower) continue;
        const away = Math.hypot(flower.x - from.x, flower.z - from.z);
        if (away < same || !isClear(from, flower)) continue;
        seen++;
        if (away < least) [next, least] = [flower, away];
      }
      from = next;
      there.push({ x: from.x, y: from.y + above, z: from.z, stays: between(random, ...stays) });
    }
    return new Route(there, pace, random());
  }

  /**
   * Every now and then a butterfly comes to sit on the head of someone who has been still for a while. When, and on whose, is
   * up to the time, so everyone sees the same one there.
   */
  private inviteGuest(visitors: readonly Visitor[]) {
    const visit = Math.floor(this.time / GUESTS.every);
    const random = chancesOf('guest', visit);
    const starts = random() * (GUESTS.every - GUESTS.stay[1]);
    const since = this.time - visit * GUESTS.every - starts;
    const isTime = since > 0 && since < between(random, ...GUESTS.stay) && !this.isBedtime;
    if (this.guest) {
      const { id, animal: index } = this.guest;
      if (isTime && (visitors.find((visitor) => visitor.id === id)?.still ?? 0) > GUESTS.moves) return;
      // Off it goes, with a start, faster than whoever jumps up under it
      this.butterflies.animals[index]?.speed.set(0, 2.5, 0);
      this.guest = null;
      this.visited = visit;
      return;
    }
    if (!isTime || this.visited === visit) return;
    // None of them leave their flowers for the beach, or the dock
    const [someone] = visitors
      .filter(
        ({ still, x, z }) =>
          still > GUESTS.still && !isUnderRoof(land, x, z, TENTS.margin) && this.map.closest({ x, z }, GUESTS.near),
      )
      .map((visitor) => ({ visitor, chance: chancesOf('guest', visit, visitor.id)() }))
      .toSorted((a, b) => a.chance - b.chance);
    if (!someone) return;
    // The one that lives the closest
    const { x, z, id } = someone.visitor;
    const away = ({ home }: Animal) => (home.x - x) ** 2 + (home.z - z) ** 2;
    const { animals } = this.butterflies;
    const animal = animals.reduce((best, one, i) => (away(one) < away(animals[best] ?? one) ? i : best), 0);
    this.guest = { animal, id };
  }

  /** Whether a butterfly sits on this visitor's head right now. */
  sitsOn(visitor: Visitor) {
    const { guest } = this;
    return (
      this.root.visible &&
      guest !== null &&
      guest.id === visitor.id &&
      !!this.butterflies.animals[guest.animal]?.resting
    );
  }

  /** Has it go where it should be at this time, or wait where it comes from while someone is there. Returns whether it does. */
  private head({ route, target }: Animal, room: number, isScared = false) {
    const { stop, from } = route;
    const waits = isScared || this.isTaken(stop, room);
    target.copy(waits ? from : stop);
    // Above them, if they're there as well
    if (waits && (from === stop || this.isTaken(from, room)))
      target.y = Math.max(target.y, land.floorHeight(target.x, target.z)) + 2;
    return waits;
  }

  private moveButterfly(animal: Animal, index: number, seconds: number) {
    const { at, target, route } = animal;
    const { guest, visitors, waves } = this;
    const host = guest?.animal === index ? visitors.find(({ id }) => id === guest.id) : undefined;
    if (host) {
      target.copy(host.head);
      animal.resting = at.distanceTo(target) < LANDS;
      if (animal.resting) at.copy(target);
    } else {
      const isScared =
        !!route.stop.rests &&
        visitors.some(
          ({ still, x, z }) => still < SCARED.calm && Math.hypot(route.stop.x - x, route.stop.z - z) < SCARED.near,
        );
      const waits = this.head(animal, ROOM.butterflies, isScared);
      animal.resting = !waits && !!route.stop.rests && at.distanceTo(target) < LANDS;
    }

    if (animal.resting) {
      animal.speed.set(0, 0, 0);
      // Slowly opening and closing
      animal.wings = 0.75 + Math.sin(waves * 2.4 + animal.beat) * 0.55;
      return;
    }
    const { x, z } = at;
    const distance = fly(animal, seconds, host ? 2.4 : 1.5, 2.6);
    animal.wings = 0.3 + Math.sin(waves * 24 + animal.beat) * 0.95;
    // Up with every beat, and never quite straight, until it's about to land
    const loose = Math.min(1, distance) * 0.5 * seconds;
    at.y += Math.cos(waves * 12) * loose;
    at.x += Math.sin(waves * 3.1 + index) * loose;
    at.z += Math.cos(waves * 2.7 + index * 2) * loose;
    stopAtTent(animal, x, z);
    // The closer it is to the head it sits down on, the less room it needs there
    const least = host ? (at.distanceTo(target) - LANDS) / 2 : 0;
    this.goAround(at, ROOM.butterflies, seconds, animal.speed, (person) =>
      person === host ? Math.min(ROOM.butterflies, least) : ROOM.butterflies,
    );
  }

  private moveBee(animal: Animal, seconds: number) {
    const { at, target, scale, beat } = animal;
    this.head(animal, ROOM.bees);
    const hover = this.waves * 2 + scale * 40;
    target.x += Math.sin(hover) * 0.09;
    target.y += Math.sin(hover * 1.7) * 0.05;
    target.z += Math.cos(hover * 0.8) * 0.09;
    const { x, z } = at;
    fly(animal, seconds, 2.2, 5);
    stopAtTent(animal, x, z);
    this.goAround(at, ROOM.bees, seconds, animal.speed);
    animal.wings = 0.35 + Math.sin(this.waves * 70 + beat) * 0.6;
  }

  private crawl(animal: Animal, seconds: number) {
    const plan = this.unplanned.get(animal.route);
    if (plan) {
      this.unplanned.delete(animal.route);
      animal.route = plan();
      animal.route.follow(this.time);
      putOnItsWay(animal);
    }
    const { at, route, target } = animal;
    const topAt = this.crawled.get(route);
    if (!topAt) return;
    target.copy(route.from).lerp(route.stop as unknown as THREE.Vector3, route.done);
    const distance = Math.hypot(target.x - at.x, target.z - at.z);
    if (route.done < 1 || distance > 0.01) animal.heading = turnTo(animal, route.heading, seconds * 4);
    // Not where someone sits. After that it catches up.
    if (!this.isTaken(target, LADYBUG.room))
      at.lerp(target, Math.min(1, (seconds * LADYBUG.pace * 2) / Math.max(distance, 1e-4)));
    at.y = topAt(at.x, at.z) ?? at.y;
    const [aheadX, aheadZ] = [at.x + Math.sin(animal.heading) * 0.03, at.z + Math.cos(animal.heading) * 0.03];
    animal.pitch = -Math.atan2((topAt(aheadX, aheadZ) ?? at.y) - at.y, 0.03);
  }

  private moveDragonfly(animal: Animal, seconds: number) {
    const { at, beat } = animal;
    this.head(animal, ROOM.dragonflies);
    const { x, z } = at;
    fly(animal, seconds, 6, 7);
    stopAtTent(animal, x, z);
    this.goAround(at, ROOM.dragonflies, seconds, animal.speed);
    animal.wings = Math.sin(this.waves * 60 + beat) * 0.35;
  }

  /** Where a bird wants to be: at its stop, or where it went when someone scared it, until it's time for the next one. */
  private goalOf(animal: Animal) {
    const { route } = animal;
    const scared = this.scared.get(animal);
    if (scared?.count === route.count) return scared.to;
    if (scared) this.scared.delete(animal);
    return route.stop;
  }

  /** How it hops around at a stop, by now. */
  private hopsAt(stop: Stop, index: number) {
    let hops = this.hops.get(stop);
    if (!hops)
      this.hops.set(stop, (hops = hopsAround(stop, 'birds', index, Math.round(stop.x * 10), Math.round(stop.z * 10))));
    hops.follow(this.time);
    return hops;
  }

  private placeBird(animal: Animal, index: number) {
    const { at, target, route } = animal;
    const { stop } = this.hopsAt(this.goalOf(animal), index);
    putOnItsWay(animal);
    target.copy(stop);
    animal.home = route.from;
    animal.resting = route.done === 1;
    if (animal.resting) at.copy(target);
    else at.y += heightOf(route.done, route.way * BIRD.pace);
  }

  /** Hops and pecks, and flies off when it's time to, or when someone comes too close. */
  private moveBird(animal: Animal, index: number, seconds: number) {
    const { at, target } = animal;
    const { visitors, waves } = this;
    const hops = this.hopsAt(this.goalOf(animal), index);
    if (!animal.resting) {
      target.copy(hops.stop);
      const distance = Math.hypot(target.x - at.x, target.z - at.z);
      const whole = Math.max(1, Math.hypot(target.x - animal.home.x, target.z - animal.home.z));
      const done = THREE.MathUtils.clamp(1 - distance / whole, 0, 1);
      const pace = 6.5 * Math.min(1, 0.35 + done * 4, 0.12 + distance * 0.35);
      const [dx, dz] = [(target.x - at.x) / Math.max(distance, 0.01), (target.z - at.z) / Math.max(distance, 0.01)];
      at.x += dx * pace * seconds;
      at.z += dz * pace * seconds;
      const height = THREE.MathUtils.lerp(animal.home.y, target.y, done) + heightOf(done, whole);
      at.y += (Math.max(height, land.terrainHeight(at.x, at.z)) - at.y) * (1 - Math.exp(-6 * seconds));
      animal.heading = turnTo(animal, Math.atan2(dx, dz), seconds * 7);
      animal.wings = 0.15 + Math.sin(waves * 26 + animal.beat) * 0.9;
      animal.pitch = 0;
      this.goAround(at, ROOM.birds, seconds);
      // Someone got to where it was going to land
      if (distance < 8 && this.isTaken(target, ROOM.birds)) this.sendAway(animal);
      else if (distance < 0.12) {
        at.copy(target);
        animal.resting = true;
      }
      return;
    }

    const isNear = visitors.some((person) => distanceTo(animal, person) < (person.still > 3 ? 1.3 : 3.2));
    // On to the next stop, which is further away than any hop
    if ((isNear && this.sendAway(animal)) || distanceTo(animal, hops.stop) > 1) {
      animal.home = { x: at.x, y: at.y, z: at.z };
      animal.resting = false;
      if (this.root.visible) this.onTakeOff(at);
      return;
    }
    // Folded against its sides
    animal.wings = -1.25;
    // A hop, and then a few pecks
    const { from, stop, since } = hops;
    const jump = Math.min(1, since / HOP.takes);
    at.copy(from).lerp(stop as unknown as THREE.Vector3, jump);
    at.y = surfaceAt(land, at.x, at.z, at.y, 0.5).height + Math.sin(jump * Math.PI) * HOP.high;
    animal.heading = turnTo(animal, hops.heading, seconds * 14);
    animal.pitch = since > HOP.pecks ? Math.max(0, Math.sin(since * 9)) * 0.55 : 0;
  }

  /** Has a bird go to the first of its next stops where nobody is. Returns whether there is one. */
  private sendAway(animal: Animal) {
    const { route } = animal;
    const now = this.goalOf(animal);
    for (let i = 0; i < route.length; i++) {
      const to = route.next(i);
      if (to === now || distanceTo(animal, to) < BIRD.far[0] / 2) continue;
      if (this.visitors.some(({ x, z }) => Math.hypot(to.x - x, to.z - z) < 7)) continue;
      this.scared.set(animal, { count: route.count, to });
      return true;
    }
    return false;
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
