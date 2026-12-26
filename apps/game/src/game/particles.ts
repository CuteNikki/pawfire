import * as THREE from 'three';

import { between, isLeafy, sheds, surfaceAt, type Nature, type Pose, type SheddingKind } from '@campfire/shared';

import { isLeftOut } from './chosen';
import { Footprints } from './footprints';
import { feltAt } from './ground';
import { land } from './here';
import { grassColor, type Loose, type Plants } from './plants';
import { litFromAbove, sameFromBehind, type Spot } from './scatter';
import { BLOSSOM, drawn, FALL_LEAVES, GOLDEN, lotOf, shareOf } from './seasons';
import { SETTLED } from './settled';

const PUFFS = 260;
const FLAKES = 420;
/** Nobody sees what's under the feet of those who are further away than this, in metres. */
const NEAR = 26;

type Felt = NonNullable<ReturnType<typeof feltAt>>;
/** The dust each kind of ground gives off. Wet sand has none. */
const DUST: Record<Felt, string | null> = {
  puddle: null,
  snow: '#eef4ff',
  grass: '#c5d894',
  dirt: '#dfb98f',
  sand: '#f7e8c0',
  wetSand: null,
  wood: '#e3cba6',
  stone: '#c9ccd0',
};
/** How much dust a step makes at a run, in puffs. Whoever walks makes less. */
const STEP_DUST: Record<Felt, number> = {
  puddle: 0,
  snow: 3,
  grass: 0,
  dirt: 4,
  sand: 4,
  wetSand: 0,
  wood: 1.6,
  stone: 1.6,
};
/** Grains and blades that a step throws up at a run. */
const STEP_BITS: Partial<Record<Felt, number>> = { snow: 4, grass: 5, dirt: 1, sand: 3, wetSand: 4 };
/** Blades in the air are lighter than the grass, or nobody would see them. */
const SUNNY = new THREE.Color('#e6f5a3');
const GRAINS: Partial<Record<Felt, string>> = {
  snow: '#f7faff',
  dirt: '#a87a4c',
  sand: '#e2c583',
  wetSand: '#b89a66',
};

/** What snowballs are made of. */
const [SNOW_DUST, SNOW_GRAINS] = ['#eef4ff', '#f7faff'];

/** Between two steps there's this share of it, for every `BRUSH` metres. */
const TRAIL = 0.15;
/** How far around a foot it comes up, in metres. */
const SPREAD = 0.16;

/** Someone who comes down slower than this just steps down, and a landing is at its hardest at this, in m/s. */
const LANDING = { from: 1.6, hardest: 9 };
/** How far from their feet someone touches flowers and bushes, or fallen leaves, in metres. */
const TOUCH = 0.3;
/** They do so again every time they got this much further, in metres. */
const BRUSH = 0.35;
/** The same for footprints. */
const STRIDE = 0.42;

/** How quickly things stop in the air, how fast they fall in the end in m/s, and for how long they lie there. */
interface Flight {
  drag: number;
  falls: number;
  rests: number;
}
const FLIGHTS = {
  grain: { drag: 0.6, falls: 6, rests: 0.1 },
  blade: { drag: 3.2, falls: 1.5, rests: 1.2 },
  petal: { drag: 3.4, falls: 0.65, rests: 2.5 },
  leaf: { drag: 2.4, falls: 0.62, rests: 7 },
} as const satisfies Record<string, Flight>;
type FlakeKind = keyof typeof FLIGHTS;

/** Width, thickness and length, in metres. */
const SIZES: Record<FlakeKind, readonly [number, number, number]> = {
  grain: [0.045, 0.08, 0.045],
  blade: [0.06, 0.05, 0.24],
  petal: [0.09, 0.08, 0.12],
  leaf: [0.14, 0.13, 0.22],
};
/** How long flakes take to get smaller until they're gone, in seconds. */
const SHRINKING = 0.6;
/** Just above the ground, for flakes to lie on it. */
const LYING = 0.02;
const WIND = { x: 0.34, z: 0.2 };

/** Leaves come off trees that aren't further away than this in metres. */
const FALLING = 20;
/** How many a second. */
const OFTEN: Record<Nature, number> = { spring: 7, summer: 3, fall: 10, winter: 0 };
/** Blades of grass aren't green in fall. */
const DRY = new THREE.Color('#e3c368');
const LEAVES: Record<SheddingKind, readonly string[]> = {
  oak: ['#93cc6b', '#a9cf62', '#d8c755', '#e8a94e'],
  birch: ['#b9d968', '#cfdc62', '#f2cf5a'],
  oldTree: ['#93cc6b', '#a9cf62', '#a3d271'],
  pine: ['#4b8f5b', '#5ca262', '#8a7a4c'],
};
/** Where on a tree they come off: how far out, and how high up, in metres for one that isn't scaled. */
const CROWN: Record<SheddingKind, Record<'reach' | 'height', readonly [number, number]>> = {
  oak: { reach: [0.9, 1.7], height: [2.3, 3.2] },
  birch: { reach: [0.4, 0.9], height: [2.4, 4.4] },
  oldTree: { reach: [1.5, 4.2], height: [4, 5.4] },
  pine: { reach: [0.7, 1.3], height: [1.6, 3] },
};

const { random } = Math;
const any = (min: number, max: number) => between(random, min, max);
const pick = <Item>(items: readonly Item[]) => items[Math.floor(random() * items.length)];
/** How many there are if it's `amount` on average. */
const roughly = (amount: number) => Math.floor(amount + random());

/** A leaf, petal, blade or grain, by how it's scaled: pointed at both ends, and folded along its middle. */
function flakeShape() {
  const [tip, end, left, right] = [
    [0, 0, 0.5],
    [0, 0, -0.5],
    [-0.5, 0.18, 0.05],
    [0.5, 0.18, 0.05],
  ] as const;
  const corners = [end, left, tip, end, tip, right].flat();
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(corners, 3));
  // Not used, but Three.js has no light for shapes without them
  geometry.computeVertexNormals();
  return geometry;
}

interface Puff {
  at: THREE.Vector3;
  speed: THREE.Vector3;
  color: THREE.Color;
  size: number;
  age: number;
  life: number;
}

interface Flake {
  kind: FlakeKind;
  at: THREE.Vector3;
  speed: THREE.Vector3;
  color: THREE.Color;
  /** 1 is the usual one. */
  size: number;
  yaw: number;
  /** How it tumbles: how far over it is, and how fast that goes. */
  pitch: number;
  spin: number;
  age: number;
  /** Seconds it has been lying there. */
  rested: number;
}

interface Walker {
  pose: Pose;
  cat: { steps: number; feetTogether: boolean };
}

/** Hears what everyone's feet do, by their ids. */
export interface Feet {
  step: (pose: Pose, id: string) => void;
  jump: (pose: Pose, id: string) => void;
  /** Up to 1 for the hardest landing. */
  land: (pose: Pose, strength: number, id: string) => void;
  /** They get through plants, which are up to 1 loud. */
  brush: (pose: Pose, amount: number) => void;
}

/** How loud plants are when someone gets through them, and leaves on the ground. */
const RUSTLES = { leaf: 0.6, fern: 0.4, petal: 0.3, reed: 0.3 } as const satisfies Record<Loose['kind'], number>;
const LITTER = 0.45;

/** Dust and grass from under everyone's feet, what comes off plants, and leaves falling from the trees. */
export class Particles {
  readonly root = new THREE.Group();
  private puffs: Puff[] = [];
  private flakes: Flake[] = [];
  private puffMesh = new THREE.InstancedMesh(
    new THREE.IcosahedronGeometry(1, 2),
    litFromAbove({ transparent: true, opacity: 0.75, depthWrite: false }),
    PUFFS,
  );
  private flakeMesh = new THREE.InstancedMesh(
    flakeShape(),
    sameFromBehind(litFromAbove({ side: THREE.DoubleSide })),
    FLAKES,
  );
  private prints = new Footprints();
  private helper = new THREE.Object3D();
  private seen = new Map<
    string,
    {
      y: number;
      falls: number;
      grounded: boolean;
      steps: number;
      brushed: Spot;
      print: { x: number; z: number; side: number };
    }
  >();
  private toFall = 0;
  private time = 0;
  /** The season, which they get their colors from. */
  nature: Nature = 'summer';

  private trees = land.props.flatMap(({ kind, ...prop }) => (sheds(kind) ? [{ ...prop, kind }] : []));

  /** `plants` lose something when someone walks through them. */
  constructor(
    private plants: Plants,
    private feet: Feet,
  ) {
    this.root.add(this.prints.mesh);
    for (const mesh of [this.puffMesh, this.flakeMesh]) {
      mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      // There from the start, as the shaders are made for whether there are colors
      mesh.setColorAt(0, new THREE.Color());
      mesh.frustumCulled = false;
      mesh.receiveShadow = true;
      mesh.count = 0;
      this.root.add(mesh);
    }
  }

  private puff(x: number, y: number, z: number, color: string, size: number, speed: THREE.Vector3) {
    if (isLeftOut()) return;
    if (this.puffs.length >= PUFFS) this.puffs.shift();
    const shade = new THREE.Color(color).multiplyScalar(any(0.94, 1.05));
    const at = new THREE.Vector3(x, y + size * 0.4, z);
    this.puffs.push({ at, speed, color: shade, size: size * any(0.7, 1.2), age: 0, life: any(0.4, 0.65) });
  }

  private flake(kind: FlakeKind, at: THREE.Vector3, color: THREE.ColorRepresentation, speed: THREE.Vector3) {
    if (isLeftOut()) return;
    if (this.flakes.length >= FLAKES) this.flakes.shift();
    this.flakes.push({
      kind,
      at,
      speed,
      color: new THREE.Color(color).multiplyScalar(any(0.92, 1.08)),
      size: any(0.75, 1.25),
      yaw: any(0, Math.PI * 2),
      pitch: any(0, Math.PI * 2),
      spin: any(2, 6) * (random() < 0.5 ? -1 : 1),
      age: 0,
      rested: 0,
    });
  }

  /** What the ground throws up at a spot, besides dust. */
  private bits(x: number, y: number, z: number, ground: Felt, count: number, up: number, out: () => THREE.Vector3) {
    const grain = GRAINS[ground];
    if (!grain && ground !== 'grass') return;
    for (let i = 0; i < count; i++) {
      const speed = out();
      speed.y = up * any(0.5, 1);
      const at = new THREE.Vector3(x + any(-0.1, 0.1), y + 0.04, z + any(-0.1, 0.1));
      if (grain) this.flake('grain', at, grain, speed);
      else
        this.flake(
          'blade',
          at,
          grassColor(x, z)
            .lerp(SUNNY, 0.75)
            .lerp(DRY, shareOf('fall') * 0.8),
          speed,
        );
    }
  }

  /**
   * A foot comes down, pushing off against the way someone goes: the left one with `side` at 1, the right one at
   * -1, and 0 for in between. `share` is how much of the usual comes off the ground.
   */
  private step({ x, y, z, yaw, speed }: Pose, side: number, share: number) {
    const ground = feltAt(x, y, z);
    if (!ground) return;
    const effort = Math.min(1, speed / 6.4) ** 1.5;
    const [ahead, right] = [
      new THREE.Vector3(Math.sin(yaw), 0, Math.cos(yaw)),
      new THREE.Vector3(Math.cos(yaw), 0, -Math.sin(yaw)),
    ];
    const [px, pz] = [x + right.x * side * 0.09 - ahead.x * 0.08, z + right.z * side * 0.09 - ahead.z * 0.08];
    const back = (strength: number) =>
      ahead
        .clone()
        .multiplyScalar(-any(0.3, 1) * strength)
        .addScaledVector(right, any(-0.4, 0.4) * strength);
    const dust = DUST[ground];
    // There's none in the rain
    const dry = ground === 'snow' ? 1 : 1 - SETTLED.wetness.value;
    if (dust)
      for (let i = roughly(STEP_DUST[ground] * effort * share * dry); i > 0; i--)
        this.puff(
          px + any(-SPREAD, SPREAD),
          y,
          pz + any(-SPREAD, SPREAD),
          dust,
          0.05 + effort * 0.07,
          back(effort).setY(any(0.15, 0.4)),
        );
    this.bits(px, y, pz, ground, roughly((STEP_BITS[ground] ?? 0) * effort * share), 1.2 + effort * 1.4, () =>
      back(1.1 * effort),
    );
  }

  /** A snowball breaks apart, or snow falls off something: up to 1 for the most of it, going on `way` a little. */
  burst({ x, y, z }: Spot, much: number, way = new THREE.Vector3()) {
    const out = (speed: number, up: number) =>
      new THREE.Vector3(any(-1, 1), any(0.1, 1) * up, any(-1, 1))
        .multiplyScalar(speed)
        .addScaledVector(way, any(0, 0.16));
    const spread = () => any(-0.08, 0.08);
    for (let i = roughly(7 * much); i > 0; i--)
      this.puff(x + spread(), y + spread(), z + spread(), SNOW_DUST, 0.12, out(1.3, 0.7));
    for (let i = roughly(18 * much); i > 0; i--)
      this.flake('grain', new THREE.Vector3(x + spread(), y + spread(), z + spread()), SNOW_GRAINS, out(1.7, 1.5));
  }

  /** A ring of dust around someone who jumps or lands, up to 1 for the hardest landing. */
  private thump(x: number, y: number, z: number, strength: number) {
    const ground = feltAt(x, y, z);
    if (!ground) return;
    const dust = DUST[ground];
    const count = Math.round((ground === 'grass' ? 3 : 5) + strength * 7);
    const start = any(0, Math.PI * 2);
    if (dust)
      for (let i = 0; i < count; i++) {
        const turn = start + ((i + any(-0.25, 0.25)) / count) * Math.PI * 2;
        const [dx, dz] = [Math.cos(turn), Math.sin(turn)];
        const speed = new THREE.Vector3(dx, any(0.08, 0.3), dz).multiplyScalar(0.8 + strength * 1.6);
        this.puff(x + dx * 0.15, y, z + dz * 0.15, dust, 0.08 + strength * 0.12, speed);
      }
    this.bits(x, y, z, ground, roughly(2 + strength * 9), 1 + strength * 1.5, () => {
      const turn = any(0, Math.PI * 2);
      return new THREE.Vector3(Math.cos(turn), 0, Math.sin(turn)).multiplyScalar(any(0.4, 1.2) * (0.6 + strength));
    });
  }

  /** What comes off plants, and fallen leaves, when someone moves through them. */
  private brush(pose: Pose) {
    const { x, y, z, yaw, speed } = pose;
    let amount = 0;
    const effort = Math.min(1, speed / 6.4);
    const along = () =>
      new THREE.Vector3(
        Math.sin(yaw) * speed * 0.35 + any(-0.5, 0.5),
        any(1, 2.2),
        Math.cos(yaw) * speed * 0.35 + any(-0.5, 0.5),
      );
    for (const plant of this.plants.looseNear(x, z)) {
      const distance = Math.hypot(plant.x - x, plant.z - z);
      if (distance > plant.radius + TOUCH || y > plant.y + 0.2 || y < plant.y - 1.5) continue;
      amount = Math.max(amount, RUSTLES[plant.kind]);
      if (plant.kind === 'fern' || plant.kind === 'reed') continue;
      if (random() > 0.15 + effort * 0.45) continue;
      const at = new THREE.Vector3(plant.x, plant.y, plant.z).lerp(
        new THREE.Vector3(x, y + 0.3, z),
        plant.radius ? 0.5 : 0,
      );
      for (let i = roughly(plant.radius ? 1.5 : 0.7); i > 0; i--)
        this.flake(
          plant.kind,
          at.clone(),
          pick(this.nature === 'fall' && plant.kind === 'leaf' ? FALL_LEAVES : plant.colors) ?? '#fff',
          along(),
        );
    }
    for (const flake of this.flakes) {
      if (!flake.rested || flake.kind !== 'leaf' || Math.abs(flake.at.y - y) > 0.3) continue;
      if (Math.hypot(flake.at.x - x, flake.at.z - z) > TOUCH) continue;
      flake.speed.copy(along()).multiplyScalar(0.5 + effort * 0.5);
      flake.rested = 0;
      amount = Math.max(amount, LITTER);
    }
    if (amount) this.feet.brush(pose, amount);
  }

  /** What everyone's feet do to the ground. `eyes` is where the player looks at. */
  private follow(walkers: ReadonlyMap<string, Walker>, eyes: THREE.Vector3, seconds: number) {
    for (const id of this.seen.keys()) if (!walkers.has(id)) this.seen.delete(id);
    if (seconds <= 0) return;
    for (const [id, { pose, cat }] of walkers) {
      const { x, y, z, grounded } = pose;
      const last = this.seen.get(id);
      const falls = last ? (last.y - y) / seconds : 0;
      const brushed = last?.brushed ?? { x, y, z };
      const print = last?.print ?? { x, z, side: 1 };
      this.seen.set(id, { y, falls, grounded, steps: cat.steps, brushed, print });
      if (!last || Math.hypot(x - eyes.x, z - eyes.z) > NEAR) continue;
      if (grounded && !last.grounded) {
        // The frame it lands in is shorter than the others
        const hard = (Math.max(last.falls, falls) - LANDING.from) / (LANDING.hardest - LANDING.from);
        if (hard > 0) {
          this.thump(x, y, z, Math.min(1, hard));
          this.feet.land(pose, Math.min(1, hard), id);
          this.print(pose, 0);
        }
      } else if (!grounded && last.grounded && falls < 0) {
        this.thump(x, last.y, z, 0);
        this.feet.jump(pose, id);
      }
      if (Math.hypot(x - brushed.x, z - brushed.z) > BRUSH) {
        this.brush(pose);
        if (grounded) this.step(pose, 0, TRAIL);
        Object.assign(brushed, { x, y, z });
      }
      const steps = grounded && cat.steps !== last.steps;
      if (steps) {
        this.step(pose, cat.steps % 2 ? 1 : -1, 1);
        this.feet.step(pose, id);
      }
      // Hopping along, both feet leave one where they land
      if (cat.feetTogether) {
        if (steps) this.print(pose, 0);
      } else if (grounded && Math.hypot(x - print.x, z - print.z) > STRIDE) {
        this.print(pose, print.side);
        Object.assign(print, { x, z, side: -print.side });
      }
    }
  }

  private print(pose: Pose, side: number) {
    const ground = feltAt(pose.x, pose.y, pose.z);
    if (ground) this.prints.leave(pose, ground, side);
  }

  /** Lets a leaf go now and then. */
  private shed({ x, z }: THREE.Vector3, seconds: number) {
    this.toFall += seconds * OFTEN[this.nature];
    for (; this.toFall >= 1; this.toFall--) {
      const near = this.trees.filter((tree) => Math.hypot(tree.x - x, tree.z - z) < FALLING);
      const oaks = near.filter(({ kind }) => isLeafy(kind));
      const tree = pick(oaks.length && random() < (this.nature === 'summer' ? 0.6 : 0.9) ? oaks : near);
      if (!tree) continue;
      const { reach, height } = CROWN[tree.kind];
      const [turn, out] = [any(0, Math.PI * 2), any(...reach) * tree.scale];
      const at = new THREE.Vector3(
        tree.x + Math.cos(turn) * out,
        tree.y + any(...height) * tree.scale,
        tree.z + Math.sin(turn) * out,
      );
      const isRound = isLeafy(tree.kind);
      // The same half of them as in their shader
      const blossoms =
        this.nature === 'spring' && (tree.kind === 'oldTree' || (tree.kind === 'oak' && lotOf(tree) < 0.5));
      const color = blossoms
        ? BLOSSOM
        : isRound && this.nature === 'fall'
          ? drawn(tree.kind === 'birch' ? GOLDEN : FALL_LEAVES, tree)
          : pick(LEAVES[tree.kind]);
      this.flake(blossoms ? 'petal' : 'leaf', at, color ?? '#fff', new THREE.Vector3());
    }
  }

  private movePuffs(seconds: number) {
    this.puffs = this.puffs.filter((puff) => (puff.age += seconds) < puff.life);
    this.puffs.forEach(({ at, speed, color, size, age, life }, i) => {
      speed.multiplyScalar(Math.exp(-4.5 * seconds));
      at.addScaledVector(speed, seconds);
      const part = age / life;
      this.helper.position.copy(at);
      this.helper.rotation.set(0, 0, 0);
      // Out quickly, and then slowly less and less
      this.helper.scale.setScalar(size * Math.min(1, 0.4 + part * 4) * (1 - part ** 2));
      this.helper.updateMatrix();
      this.puffMesh.setMatrixAt(i, this.helper.matrix);
      this.puffMesh.setColorAt(i, color);
    });
    show(this.puffMesh, this.puffs.length);
  }

  private moveFlakes(seconds: number) {
    this.flakes = this.flakes.filter(({ kind, rested }) => rested < FLIGHTS[kind].rests + SHRINKING);
    const gust = 1 + 0.6 * Math.sin(this.time * 0.7);
    this.flakes.forEach((flake, i) => {
      const { kind, at, speed, color, size } = flake;
      const { drag, falls, rests } = FLIGHTS[kind];
      const floats = kind === 'leaf' || kind === 'petal';
      flake.age += seconds;
      if (flake.rested) {
        flake.rested += seconds;
        // Down flat, on whichever side is closer
        flake.pitch += (Math.round(flake.pitch / Math.PI) * Math.PI - flake.pitch) * (1 - Math.exp(-10 * seconds));
      } else {
        const slows = 1 - Math.exp(-drag * seconds);
        // From side to side on the way down
        const swings = floats ? Math.sin(flake.age * 2.6 + flake.yaw) * 0.9 : 0;
        const wind = floats ? gust : 0;
        speed.x += (WIND.x * wind + Math.cos(flake.yaw) * swings - speed.x) * slows;
        speed.z += (WIND.z * wind + Math.sin(flake.yaw) * swings - speed.z) * slows;
        speed.y += (-falls * (1 - Math.abs(swings) * 0.4) - speed.y) * slows;
        at.addScaledVector(speed, seconds);
        flake.pitch = floats ? Math.cos(flake.age * 2.6 + flake.yaw) * 0.9 : flake.pitch + flake.spin * seconds;
        flake.yaw += floats ? flake.spin * 0.12 * seconds : 0;
        // On the ground, on what stands there, or on the water
        const ground = kind === 'leaf' ? surfaceAt(land, at.x, at.z, at.y, LYING).height : land.floorHeight(at.x, at.z);
        const lowest = Math.max(0, ground) + LYING;
        if (speed.y < 0 && at.y <= lowest) {
          at.y = lowest;
          flake.rested = seconds;
        }
      }
      const grown = Math.min(1, flake.age / 0.25);
      const left = Math.min(1, 1 - (flake.rested - rests) / SHRINKING);
      const [width, thickness, length] = SIZES[kind];
      this.helper.position.copy(at);
      this.helper.rotation.set(flake.pitch, flake.yaw, 0, 'YXZ');
      this.helper.scale.set(width, thickness, length).multiplyScalar(size * (floats ? grown : 1) * left);
      this.helper.updateMatrix();
      this.flakeMesh.setMatrixAt(i, this.helper.matrix);
      this.flakeMesh.setColorAt(i, color);
    });
    show(this.flakeMesh, this.flakes.length);
  }

  update(seconds: number, walkers: ReadonlyMap<string, Walker>, eyes: THREE.Vector3) {
    this.time += seconds;
    this.prints.update(seconds);
    this.follow(walkers, eyes, seconds);
    this.shed(eyes, seconds);
    this.movePuffs(seconds);
    this.moveFlakes(seconds);
  }

  dispose() {
    this.prints.dispose();
    for (const mesh of [this.puffMesh, this.flakeMesh]) {
      mesh.geometry.dispose();
      (mesh.material as THREE.Material).dispose();
      mesh.dispose();
    }
  }
}

/** Draws the first `count` copies of a mesh, after they were moved. */
function show(mesh: THREE.InstancedMesh, count: number) {
  mesh.count = count;
  mesh.visible = count > 0;
  mesh.instanceMatrix.needsUpdate = true;
  if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
}
