import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import {
  between,
  createRandom,
  DOCK,
  isOnPath,
  isUnderTent,
  pathDistance,
  PROPS,
  ROCKS,
  terrainHeight,
  woods,
} from '@campfire/shared';

import { SUN_ONLY } from './fire-light';
import {
  giveWay,
  isFree,
  leaves,
  makeBeds,
  patches,
  place,
  randomSpot,
  Room,
  sameFromBehind,
  scatter,
  seeThrough,
  spotIn,
  sway,
  type Air,
  type Bed,
  type Spot,
} from './scatter';
import { frosted, snowy } from './settled';
import { painted, toon } from './toon';

const grass = new THREE.Color('#7fb75c');
const meadow = new THREE.Color('#a3c962');
const shade = new THREE.Color('#69a656');

export function grassColor(x: number, z: number) {
  return new THREE.Color().lerpColors(grass, meadow, patches(x, z)).lerp(shade, woods(x, z) * 0.6);
}

/** A plant that loses petals or leaves when someone walks through it. */
export interface Loose extends Spot {
  kind: 'petal' | 'leaf';
  colors: readonly string[];
  radius: number;
}

/** Whether flowers would grow there: on grass, out of the woods. */
const isMeadow = (spot: Spot, margin: number) =>
  spot.y > 1.2 && woods(spot.x, spot.z) < 0.35 && isFree(spot, margin, 9);

/** Triangles with their light coming from straight above, for `leaves`. */
function flat(corners: number[], color: THREE.ColorRepresentation = '#fff') {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(corners, 3));
  const up = corners.map((_, i) => (i % 3 === 1 ? 1 : 0));
  geometry.setAttribute('normal', new THREE.Float32BufferAttribute(up, 3));
  return painted(geometry, color);
}

/**
 * A clump of leaves: a rough ball with leaves standing out all over it, lighter towards the top. All of it is
 * lit as if it were one ball.
 */
export function clump(random: () => number, [x, y, z]: readonly number[], size: number, colors: [string, string]) {
  const [dark, light] = colors.map((color) => new THREE.Color(color)) as [THREE.Color, THREE.Color];
  const position: number[] = [];
  const normal: number[] = [];
  const color: number[] = [];
  const corner = (point: THREE.Vector3, out: THREE.Vector3, shade: number) => {
    position.push(point.x * size + (x ?? 0), point.y * size * 0.86 + (y ?? 0), point.z * size + (z ?? 0));
    normal.push(out.x, out.y, out.z);
    const { r, g, b } = dark.clone().lerp(light, THREE.MathUtils.clamp(out.y * 0.5 + 0.5 + shade, 0, 1));
    color.push(r, g, b);
  };

  const ball = new THREE.IcosahedronGeometry(0.88, 1).getAttribute('position');
  for (let i = 0; i < ball.count; i++) {
    const point = new THREE.Vector3().fromBufferAttribute(ball, i);
    corner(point, point.clone().normalize(), -0.18);
  }
  const count = 46;
  for (let i = 0; i < count; i++) {
    // Spread evenly, along a spiral from top to bottom
    const height = 1 - ((i + 0.5) / count) * 1.75;
    const turn = i * 2.4;
    const around = Math.sqrt(1 - height * height);
    const out = new THREE.Vector3(Math.cos(turn) * around, height, Math.sin(turn) * around);
    const side = new THREE.Vector3(-Math.sin(turn), between(random, -0.5, 0.5), Math.cos(turn)).normalize();
    const along = new THREE.Vector3().crossVectors(side, out).normalize();
    const tip = out
      .clone()
      .multiplyScalar(1.1)
      .addScaledVector(along, between(random, 0.1, 0.26));
    const root = out.clone().multiplyScalar(0.84).addScaledVector(along, -0.2);
    const wide = between(random, 0.13, 0.19);
    const shade = between(random, -0.1, 0.22);
    const middle = out.clone().multiplyScalar(1.02);
    const [left, right] = [-wide, wide].map((by) => middle.clone().addScaledVector(side, by)) as [
      THREE.Vector3,
      THREE.Vector3,
    ];
    for (const point of [root, right, tip, root, tip, left]) corner(point, out, shade);
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(position, 3));
  geometry.setAttribute('normal', new THREE.Float32BufferAttribute(normal, 3));
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(color, 3));
  return geometry;
}

function makeGrass(room: Room, air: Air) {
  const random = createRandom(77);
  const blades = [0, 1, 2, 3, 4].map((i) => {
    const height = 0.2 + (i % 3) * 0.07;
    return flat([-0.035, 0, 0, 0.035, 0, 0, 0.02, height, height * 0.35])
      .rotateY(i * 1.26)
      .translate(Math.cos(i * 2.1) * 0.07, 0, Math.sin(i * 2.1) * 0.07);
  });
  return scatter(mergeGeometries(blades), frosted(leaves(air, 0.9, [0.24, 0.35]), 0.72), 26000, (matrix, color) => {
    const spot = randomSpot(random);
    if (spot.y < 1.05 || Math.hypot(spot.x, spot.z) < 7.5 || isOnPath(spot.x, spot.z, 0.2)) return false;
    if (isUnderTent(spot.x, spot.z, 0.08)) return false;
    // Tall and thick in some places, short and thin in others
    const lush = THREE.MathUtils.smoothstep(patches(spot.x * 2.3 + 9, spot.z * 2.3), 0.35, 0.8);
    if (random() > 0.25 + lush * 0.75 || !room.isFree(spot, 0.02)) return false;
    place(matrix, spot, random() * Math.PI * 2, between(random, 0.65, 0.95) + lush * 0.75);
    color.copy(grassColor(spot.x, spot.z)).multiplyScalar(between(random, 0.9, 1.12));
    return true;
  });
}

/** Remembers where its flowers are, for the bees. */
function makeDaisies(room: Room, air: Air, found: Loose[], taken: Bed[]) {
  const random = createRandom(31);
  const petals = [0, 1, 2, 3, 4].map((i) =>
    new THREE.SphereGeometry(0.05, 6, 4)
      .scale(1, 0.4, 0.7)
      .translate(0.055, 0.24, 0)
      .rotateY((i / 5) * Math.PI * 2),
  );
  const bloom = mergeGeometries(petals.map((petal) => painted(petal, '#fff')));
  const heart = painted(new THREE.SphereGeometry(0.035, 6, 5).translate(0, 0.255, 0), '#ffd766');
  const stem = painted(new THREE.CylinderGeometry(0.012, 0.012, 0.24, 5).translate(0, 0.12, 0), '#6aa84f');
  const colors = ['#ffffff', '#ffc4d0', '#ffd98a', '#c9c2ff'];
  const beds = makeBeds(random, 22, [1, 3.6], (spot) => isMeadow(spot, 1), taken);
  const material = frosted(giveWay(sway(toon({ vertexColors: true }), air, 0.3), air, 0.25, 0.35), 0.4);
  return scatter(mergeGeometries([bloom, heart, stem]), material, 900, (matrix, color) => {
    // A few grow on their own, anywhere in the grass
    const { bed, ...spot } = random() < 0.12 ? { ...randomSpot(random), bed: null } : spotIn(random, beds);
    if (spot.y < 1.1 || !isFree(spot, 0.2, 7.5) || (!bed && woods(spot.x, spot.z) > 0.4)) return false;
    const scale = between(random, 0.8, 1.35);
    if (!room.take(spot, 0.085 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    // Every bed has its own color, with a few others in between
    const kind = bed && random() < 0.8 ? beds.indexOf(bed) : Math.floor(random() * colors.length);
    const petals = colors[kind % colors.length] ?? '#fff';
    color.set(petals);
    found.push({ ...spot, y: spot.y + 0.27 * scale, kind: 'petal', colors: [petals], radius: 0 });
    return true;
  });
}

const LAVENDER = ['#9a80e0', '#b79cf2'];

function makeLavender(room: Room, air: Air, found: Loose[], taken: Bed[]) {
  const random = createRandom(58);
  const stalks = [0, 1, 2, 3, 4].flatMap((i) => {
    const height = 0.34 + (i % 3) * 0.07;
    const lean = (part: THREE.BufferGeometry) =>
      part
        .rotateX(0.16)
        .rotateY(i * 1.26)
        .translate(Math.cos(i * 1.9) * 0.05, 0, Math.sin(i * 1.9) * 0.05);
    const blossoms = [0, 1, 2, 3].map((level) =>
      lean(
        painted(
          new THREE.SphereGeometry(0.03 - level * 0.004, 6, 4).translate(0, height + level * 0.036, 0),
          LAVENDER[level % 2] ?? '',
        ),
      ),
    );
    return [
      lean(painted(new THREE.CylinderGeometry(0.008, 0.01, height, 4).translate(0, height / 2, 0), '#7aa765')),
      ...blossoms,
    ];
  });
  const colors = ['#ffffff', '#e2ecff', '#ffe4fb'];
  const material = frosted(giveWay(sway(toon({ vertexColors: true }), air, 0.25), air, 0.3, 0.45), 0.4);
  const beds = makeBeds(random, 8, [1.2, 2.4], (spot) => isMeadow(spot, 1.2), taken);
  return scatter(mergeGeometries(stalks), material, 520, (matrix, color) => {
    const { bed: _, ...spot } = spotIn(random, beds);
    if (spot.y < 1.1 || !isFree(spot, 0.3)) return false;
    const scale = between(random, 0.85, 1.35);
    if (!room.take(spot, 0.11 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    found.push({ ...spot, y: spot.y + 0.44 * scale, kind: 'petal', colors: LAVENDER, radius: 0 });
    return true;
  });
}

function makeBushes(room: Room, air: Air, berries: boolean, found: Loose[], taken: Bed[]) {
  const random = createRandom(berries ? 91 : 90);
  const colors: [string, string] = berries ? ['#2f7350', '#6bb36a'] : ['#3c8752', '#86c96c'];
  const balls = [
    [0, 0.34, 0, 0.46],
    [0.38, 0.24, 0.1, 0.33],
    [-0.36, 0.26, 0.14, 0.35],
    [0.06, 0.22, 0.36, 0.31],
    [-0.08, 0.25, -0.34, 0.34],
  ] as const;
  const parts = balls.map(([x, y, z, size]) => clump(random, [x, y, z], size, colors));
  if (berries) {
    for (let i = 0; i < 22; i++) {
      const [x, y, z, size] = balls[i % balls.length] ?? balls[0];
      const turn = random() * Math.PI * 2;
      const height = between(random, 0.05, 0.85);
      const around = Math.sqrt(1 - height * height) * size * 1.03;
      const berry = new THREE.IcosahedronGeometry(0.038, 1).translate(
        x + Math.cos(turn) * around,
        y + height * size * 0.9,
        z + Math.sin(turn) * around,
      );
      berry.deleteAttribute('uv');
      parts.push(painted(berry, i % 5 ? '#e2475b' : '#f58a7c'));
    }
  }
  const leafy = giveWay(sway(toon({ vertexColors: true, side: THREE.DoubleSide }), air, 0.02), air, 0.17, 0.8);
  const material = snowy(sameFromBehind(seeThrough(leafy, air)), 0.3);
  // Thickets along the edge of the woods
  const isEdge = (spot: Spot) => {
    const depth = woods(spot.x, spot.z);
    return spot.y > 1.1 && depth > 0.1 && depth < 0.75 && isFree(spot, 0.8, 11);
  };
  const beds = makeBeds(random, berries ? 7 : 17, [1.1, 2.2], isEdge, taken);
  const mesh = scatter(mergeGeometries(parts), material, berries ? 30 : 90, (matrix, color) => {
    const { bed, ...spot } = spotIn(random, beds);
    // Big in the middle, small around it, and grown into each other
    const middle = 1 - Math.hypot(bed.x - spot.x, bed.z - spot.z) / bed.radius;
    const scale = between(random, 0.55, 0.85) + Math.max(0, middle) * 0.75;
    if (spot.y < 1 || !isFree(spot, 0.6, 10)) return false;
    if (!room.take(spot, 0.6 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    color.set('#fff').multiplyScalar(between(random, 0.9, 1.06));
    found.push({ ...spot, y: spot.y + 0.4 * scale, kind: 'leaf', colors, radius: 0.5 * scale });
    return true;
  });
  mesh.castShadow = true;
  mesh.layers.set(SUN_ONLY);
  return mesh;
}

function makeFerns(room: Room, air: Air) {
  const random = createRandom(64);
  const fronds = Array.from({ length: 8 }, (_, frond) => {
    const corners: number[] = [];
    const length = 0.5 + (frond % 3) * 0.09;
    // Up and over, thinner towards the tip
    const rib = (t: number) => [0, Math.sin(t * 2.1) * 0.34 * length * 1.5, t * length] as const;
    const steps = 9;
    for (let i = 0; i < steps; i++) {
      const [from, to] = [rib(i / steps), rib((i + 0.75) / steps)];
      const wide = 0.15 * Math.sin(((i + 1.2) / (steps + 1.2)) * Math.PI) ** 0.8 * length * 1.6;
      for (const side of [-1, 1]) {
        corners.push(...from, ...to, side * wide, to[1] - 0.025, to[2] + 0.035);
      }
    }
    return flat(corners, frond % 2 ? '#ffffff' : '#dfeccb').rotateY((frond / 8) * Math.PI * 2 + (frond % 2) * 0.2);
  });
  // In the shade of the trees
  const beds = makeBeds(
    random,
    26,
    [0.9, 2],
    (spot) => spot.y > 1.1 && woods(spot.x, spot.z) > 0.6 && isFree(spot, 0.3),
  );
  return scatter(
    mergeGeometries(fronds),
    frosted(leaves(air, 0.12, [0.24, 0.45], { vertexColors: true }), 0.5),
    280,
    (matrix, color) => {
      const { bed: _, ...spot } = spotIn(random, beds);
      if (spot.y < 1 || !isFree(spot, 0.2)) return false;
      const scale = between(random, 0.7, 1.35);
      if (!room.take(spot, 0.27 * scale)) return false;
      place(matrix, spot, random() * Math.PI * 2, scale);
      color.set('#5d9f58').lerp(new THREE.Color('#86b957'), random());
      return true;
    },
  );
}

function makeMushrooms(room: Room, red: boolean) {
  const random = createRandom(red ? 12 : 13);
  const profile = [
    [0, 0.2],
    [0.07, 0.185],
    [0.115, 0.14],
    [0.12, 0.105],
    [0.09, 0.1],
    [0, 0.11],
  ].map(([x = 0, y = 0]) => new THREE.Vector2(x, y));
  const cap = new THREE.LatheGeometry(profile.toReversed(), 12);
  const stem = new THREE.CylinderGeometry(0.03, 0.042, 0.13, 8).translate(0, 0.06, 0);
  const parts = [painted(cap, red ? '#e04f46' : '#c48a55'), painted(stem, '#fbf0dc')];
  if (red) {
    for (let i = 0; i < 7; i++) {
      const [turn, out] = i ? [i * 1.05, 0.078] : [0, 0];
      parts.push(
        painted(
          new THREE.SphereGeometry(0.016, 6, 4).translate(
            Math.cos(turn) * out,
            i ? 0.172 : 0.198,
            Math.sin(turn) * out,
          ),
          '#fff6e6',
        ),
      );
    }
  }
  const trees = PROPS.filter(({ kind }) => kind === 'pine' || kind === 'oak');
  let tree = trees[0];
  let left = 0;
  const mesh = scatter(mergeGeometries(parts), snowy(toon({ vertexColors: true })), 80, (matrix, color) => {
    // A few together at the foot of a tree
    if (left-- <= 0) {
      tree = trees[Math.floor(random() * trees.length)];
      left = Math.floor(between(random, 2, 6));
    }
    if (!tree) return false;
    const [turn, away] = [between(random, 0, 1.6) + tree.rotation, tree.radius + between(random, 0.1, 0.7)];
    const [x, z] = [tree.x + Math.cos(turn) * away, tree.z + Math.sin(turn) * away];
    const spot = { x, y: terrainHeight(x, z) - 0.01, z };
    const scale = between(random, 0.7, 1.8);
    if (!room.take(spot, 0.13 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    color.set('#fff').multiplyScalar(between(random, 0.92, 1.05));
    return true;
  });
  mesh.castShadow = true;
  mesh.layers.set(SUN_ONLY);
  return mesh;
}

function makeReeds(room: Room, air: Air) {
  const random = createRandom(45);
  const parts = Array.from({ length: 9 }, (_, i) => {
    const height = 0.6 + (i % 4) * 0.13;
    return flat([-0.022, 0, 0, 0.022, 0, 0, 0.03, height, height * 0.18], i % 2 ? '#8fae5a' : '#a9bd68')
      .rotateY(i * 2.2)
      .translate(Math.cos(i * 2.4) * 0.11, 0, Math.sin(i * 2.4) * 0.11);
  });
  for (const [x, z, height] of [
    [0.05, 0.02, 0.86],
    [-0.07, 0.06, 0.72],
  ] as const) {
    const stalk = new THREE.CylinderGeometry(0.008, 0.01, height, 4).translate(x, height / 2, z).toNonIndexed();
    const tail = new THREE.CapsuleGeometry(0.026, 0.11, 3, 7).translate(x, height, z).toNonIndexed();
    for (const part of [stalk, tail]) part.deleteAttribute('uv');
    parts.push(painted(stalk, '#97a860'), painted(tail, '#7d5236'));
  }
  const isAwayFromDock = ({ x, z }: Spot) => z < 0 || Math.abs(x) > DOCK.maxX + 2;
  const fits = (spot: Spot) => spot.y > 0.1 && spot.y < 0.4 && isAwayFromDock(spot);
  const beds = makeBeds(random, 11, [1, 2.2], fits);
  return scatter(
    mergeGeometries(parts),
    frosted(leaves(air, 0.09, [0.36, 0.95], { vertexColors: true }), 0.45),
    150,
    (matrix, color) => {
      const { bed: _, ...spot } = spotIn(random, beds);
      if (spot.y < 0.02 || spot.y > 0.5 || !isAwayFromDock(spot)) return false;
      if (!room.take(spot, 0.15)) return false;
      place(matrix, spot, random() * Math.PI * 2, between(random, 0.8, 1.3));
      color.set('#fff').multiplyScalar(between(random, 0.92, 1.08));
      return true;
    },
  );
}

/** How far the bare ground around the campfire reaches. */
const CAMP_REACH = 6.8;

function makePebbles(room: Room) {
  const random = createRandom(23);
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(ROCKS[0] ?? [], 3));
  geometry.computeVertexNormals();
  const colors = ['#a9adb2', '#c5b8a4', '#8e9299', '#d8cbb4'];
  const isClear = ({ x, z }: Spot) => PROPS.every((prop) => Math.hypot(prop.x - x, prop.z - z) > prop.radius + 0.25);
  const isOnBeach = ({ y }: Spot) => y > 0.05 && y < 0.95;
  const beach = makeBeds(random, 34, [0.4, 1.3], isOnBeach);
  const at = (x: number, z: number) => ({ x, y: terrainHeight(x, z), z });
  // All along the path, more of them at its sides, where nobody walks
  const alongThePath = () => {
    const spot = at(between(random, -4.5, 4.5), between(random, CAMP_REACH, DOCK.minZ));
    const edge = pathDistance(spot.x, spot.z);
    return edge < 0.1 && random() < (edge > -0.6 ? 1 : 0.3) ? spot : null;
  };
  // And a few in the camp, towards its edge
  const inTheCamp = () => {
    const [turn, away] = [random() * Math.PI * 2, CAMP_REACH * random() ** 0.35];
    return at(Math.cos(turn) * away, Math.sin(turn) * away);
  };
  const onTheBeach = () => {
    const spot = spotIn(random, beach);
    return isOnBeach(spot) ? spot : null;
  };
  const kinds = [
    { find: alongThePath, left: 60 },
    { find: inTheCamp, left: 26 },
    { find: onTheBeach, left: 170 },
  ];
  const count = kinds.reduce((sum, { left }) => sum + left, 0);
  return scatter(geometry, snowy(toon({})), count, (matrix, color) => {
    const kind = kinds[Math.floor(random() * kinds.length)];
    const spot = kind?.left ? kind.find() : null;
    if (!kind || !spot || !isClear(spot)) return false;
    const size = between(random, 0.035, 0.12);
    if (!room.take(spot, size)) return false;
    place(matrix, { ...spot, y: spot.y - 0.01 }, random() * Math.PI * 2, size);
    kind.left--;
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    return true;
  });
}

function makeShells(room: Room, stars: boolean) {
  const random = createRandom(stars ? 17 : 16);
  const corners: number[] = [];
  if (stars) {
    for (let i = 0; i < 10; i++) {
      const at = (corner: number) => {
        const [turn, reach] = [(corner / 10) * Math.PI * 2, corner % 2 ? 0.045 : 0.13];
        return [Math.cos(turn) * reach, 0.008, Math.sin(turn) * reach];
      };
      corners.push(0, 0.045, 0, ...at(i + 1), ...at(i));
    }
  } else {
    // A fan with ridges
    const ribs = 8;
    const at = (rib: number) => {
      const turn = (rib / ribs - 0.5) * 2.3;
      return [Math.sin(turn) * 0.1, rib % 2 ? 0.045 : 0.022, Math.cos(turn) * 0.1];
    };
    for (let i = 0; i < ribs; i++) corners.push(0, 0.02, -0.02, ...at(i), ...at(i + 1));
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(corners, 3));
  geometry.computeVertexNormals();
  const colors = stars ? ['#f28a5c', '#ec6f73', '#f2b45c'] : ['#ffe3d3', '#fbc9c4', '#fff6ea', '#e8d3ec'];
  return scatter(geometry, toon({ side: THREE.DoubleSide }), stars ? 22 : 70, (matrix, color) => {
    const spot = randomSpot(random);
    if (spot.y < 0.06 || spot.y > 0.75 || !room.take(spot, 0.15)) return false;
    place(matrix, spot, random() * Math.PI * 2, between(random, 0.8, 1.5));
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    return true;
  });
}

/** Everything that grows on the island or lies around on it, apart from the trees. */
export class Plants {
  readonly root = new THREE.Group();
  /** The tops of all flowers that are shown. */
  readonly flowers: Spot[] = [];
  /** Everything that loses something when it's touched, of what is shown. */
  readonly loose: Loose[] = [];
  private all: { mesh: THREE.InstancedMesh; most: number; loose: Loose[] }[];

  constructor(air: Air) {
    // So that no two kinds share a bed
    const taken: Bed[] = [];
    const room = new Room();
    const [bushes, berries, daisies, lavender]: [Loose[], Loose[], Loose[], Loose[]] = [[], [], [], []];
    const meshes = [
      makeBushes(room, air, false, bushes, taken),
      makeBushes(room, air, true, berries, taken),
      makeMushrooms(room, true),
      makeMushrooms(room, false),
      makeDaisies(room, air, daisies, taken),
      makeLavender(room, air, lavender, taken),
      makeFerns(room, air),
      makeReeds(room, air),
      makePebbles(room),
      makeShells(room, false),
      makeShells(room, true),
      // Around all of the others
      makeGrass(room, air),
    ];
    // In the order they're in above
    const loose = [bushes, berries, [], [], daisies, lavender];
    this.all = meshes.map((mesh, i) => ({ mesh, most: mesh.count, loose: loose[i] ?? [] }));
    this.setAmount(1);
    this.root.add(...meshes);
  }

  /** Shows only this share of them, from 0 to 1. */
  setAmount(amount: number) {
    this.loose.length = 0;
    for (const { mesh, most, loose } of this.all) {
      mesh.count = Math.round(most * amount);
      mesh.visible = mesh.count > 0;
      this.loose.push(...loose.slice(0, mesh.count));
    }
    // The same list again, as the bees hold on to it
    this.flowers.splice(0, Infinity, ...this.loose.filter(({ kind }) => kind === 'petal'));
  }
}
