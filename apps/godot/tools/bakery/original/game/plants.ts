import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import {
  beside,
  between,
  createRandom,
  FLOWERS,
  isLeafy,
  isUnderRoof,
  ROCKS,
  SEASONS,
  seenFrom,
  SPRING,
  STANDS,
  WRECK,
  type LeafyKind,
  type Nature,
  type Point,
} from '@campfire/shared';

import type { Crowd } from './crowd';
import { SUN_ONLY } from './fire-light';
import { sandLine } from './ground';
import { extras, land } from './here';
import { painted } from './painted';
import {
  giveWay,
  isFree,
  leaves,
  litFromAbove,
  makeBeds,
  onGround,
  patches,
  place,
  randomSpot,
  Room,
  sameFromBehind,
  scatter,
  seeThrough,
  spotsIn,
  sway,
  type Air,
  type Bed,
  type Spot,
} from './scatter';
import { drawn, FALL_LEAVES, GOLDEN, growing, seasonal, type Tints } from './seasons';
import { frosted, snowy } from './settled';
import { toon } from './toon';

const grass = new THREE.Color('#7fb75c');
const meadow = new THREE.Color('#a3c962');
const shade = new THREE.Color('#69a656');

export function grassColor(x: number, z: number) {
  return new THREE.Color().lerpColors(grass, meadow, patches(x, z)).lerp(shade, land.woods(x, z) * 0.6);
}

/** For the grass and the ground under it. */
export const GRASS_TINTS: Tints = {
  spring: { colors: ['#86d158'], share: 0.65, light: 1.06 },
  fall: { colors: ['#c4b04e'], share: 0.62 },
  winter: { colors: ['#b3ab72'], share: 0.6 },
};
const BUSH_TINTS: Tints = {
  spring: { colors: ['#8ed565', null], share: 0.5, light: 1.1 },
  fall: { colors: ['#d8703a', null, '#d9a53c', '#9a9a4a'], share: 0.88 },
  winter: { colors: ['#7f9a72'], share: 0.5 },
};
const FERN_TINTS: Tints = {
  spring: { colors: ['#93d95f'], share: 0.6, light: 1.1 },
  fall: { colors: ['#cf8a3e', '#c4a548'], share: 0.85 },
};
const REED_TINTS: Tints = {
  fall: { colors: ['#d8b463'], share: 0.85 },
  winter: { colors: ['#cbb684'], share: 0.9 },
};
/** How big flowers get in each season. */
const SIZES = {
  tulips: { spring: 1, summer: 0, fall: 0, winter: 0 },
  daisies: { spring: 1, summer: 1, fall: 0.85, winter: 0 },
  lavender: { spring: 0, summer: 1, fall: 0, winter: 0 },
  ferns: { spring: 0.8, summer: 1, fall: 1, winter: 0 },
  mushrooms: { spring: 0.6, summer: 1, fall: 1.35, winter: 0 },
  fallen: { spring: 0, summer: 0, fall: 1, winter: 0 },
  roses: { spring: 0, summer: 0, fall: 0, winter: 1 },
} as const satisfies Record<string, Record<Nature, number>>;

/** A plant that rustles when someone walks through it, and loses petals or leaves. Ferns and reeds lose nothing. */
export interface Loose extends Spot {
  kind: 'petal' | 'leaf' | 'fern' | 'reed';
  colors: readonly string[];
  radius: number;
}

/** Whether flowers would grow there: on grass, out of the woods. */
const isMeadow = (spot: Spot, margin: number) =>
  spot.y > 1.2 && land.woods(spot.x, spot.z) < 0.35 && isFree(spot, margin, 2.4);

/** The rows of a field of flowers: how far apart, and how far one patch in them is from the next and reaches, in metres. */
const ROWS = { apart: 1.5, every: 1.15, wide: 0.55, waves: 0.7 };
/** How many flowers grow there on a square metre, of each kind. */
const DENSE = 2.6;

/** Every other row of the fields, from the first or the second one on, for flowers that share them with others. */
class Rows {
  /** How many flowers there's room for. */
  readonly count: number;
  private next: ReturnType<typeof spotsIn>;
  private rows = new Map<Bed, number>();

  constructor(random: () => number, first: 0 | 1) {
    const { reach } = FLOWERS;
    const fields = land.spots.filter(({ kind }) => kind === 'flowers');
    for (const field of fields) {
      for (let row = first; row * ROWS.apart <= reach * 2; row += 2) {
        const across = row * ROWS.apart - reach;
        for (let along = -reach; along <= reach; along += ROWS.every) {
          if (Math.hypot(across, along) > reach * between(random, 0.86, 1.05)) continue;
          const { x, z } = beside(field, field.heading, along, across + Math.sin(along * 0.45) * ROWS.waves);
          const bed = { ...onGround(x, z), radius: ROWS.wide, heaps: [{ x, z, radius: ROWS.wide }] };
          this.rows.set(bed, Math.floor(row / 2));
        }
      }
    }
    this.count = Math.round((fields.length * FLOWERS.reach ** 2 * Math.PI * DENSE) / 2);
    this.next = spotsIn(random, [...this.rows.keys()]);
  }

  /** A spot in one of them, and which one that is. */
  spot() {
    const found = this.next();
    return found && { ...found, row: this.rows.get(found.bed) ?? 0 };
  }
}

/** Everything below is counted for an island with this much land, in square metres. */
const LAND = 5000;
const many = (count: number) => Math.round((count * land.area) / LAND);

/** Triangles with their light coming from straight above, for `leaves`. */
function flat(corners: number[], color: THREE.ColorRepresentation = '#fff') {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(corners, 3));
  const up = corners.map((_, i) => (i % 3 === 1 ? 1 : 0));
  geometry.setAttribute('normal', new THREE.Float32BufferAttribute(up, 3));
  return painted(geometry, color);
}

/** How many leaves a clump has, how wide they are, and how round what's under them is: from close by and from far away. */
const CLOSE = { count: 46, wider: 1, detail: 1 };
export const FAR_OFF = { count: 16, wider: 1.7, detail: 0 };

/**
 * A clump of leaves: a rough ball with leaves standing out all over it, lighter towards the top. All of it is
 * lit as if it were one ball.
 */
export function clump(
  random: () => number,
  [x, y, z]: readonly number[],
  size: number,
  colors: [string, string],
  { count, wider, detail }: { count: number; wider: number; detail: number } = CLOSE,
) {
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

  const ball = new THREE.IcosahedronGeometry(0.88, detail).getAttribute('position');
  for (let i = 0; i < ball.count; i++) {
    const point = new THREE.Vector3().fromBufferAttribute(ball, i);
    corner(point, point.clone().normalize(), -0.18);
  }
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
    const wide = between(random, 0.13, 0.19) * wider;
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

/** From how many metres away on plants are only simple shapes. */
const SIMPLE = { flowers: 14, bushes: 24, pebbles: 10 };
/** How wide the squares are that flowers are sorted into, in metres: for not all of a field to be close by at once. */
const FIELD_SQUARE = 14;
/** At which share of how far it can be seen the first grass is gone. */
const GRASS_THINS = 0.42;
/** Something small from far away: eight triangles. */
const speck = (color: THREE.ColorRepresentation, [w, h, d]: readonly [number, number, number]) => {
  const geometry = new THREE.OctahedronGeometry(1).scale(w, h, d);
  geometry.deleteAttribute('uv');
  return painted(geometry, color);
};
/** A stem from far away, up from the ground. */
const stick = (color: THREE.ColorRepresentation, thick: number, height: number) =>
  speck(color, [thick, height / 2, thick]).translate(0, height / 2, 0);

/** How far away the small ones can be seen, in metres. */
const FAR = {
  grass: 46,
  flowers: 52,
  bushes: 130,
  ferns: 52,
  mushrooms: 36,
  reeds: 70,
  pebbles: 40,
  shells: 34,
  fallen: 44,
};

/** How far into a camp it grows where the ground isn't bare, in metres. */
const GRASS_FROM = -2;
/** What logs take up: circles along them, and how wide those are, in metres. */
const LOGS = { along: [-0.75, -0.375, 0, 0.375, 0.75], wide: 0.36 };

function makeGrass(room: Room, air: Air) {
  const random = createRandom(77);
  const blades = [0, 1, 2, 3, 4].map((i) => {
    const height = 0.2 + (i % 3) * 0.07;
    return flat([-0.035, 0, 0, 0.035, 0, 0, 0.02, height, height * 0.35])
      .rotateY(i * 1.26)
      .translate(Math.cos(i * 2.1) * 0.07, 0, Math.sin(i * 2.1) * 0.07);
  });
  return scatter(
    mergeGeometries(blades),
    frosted(seasonal(leaves(air, 0.9, [0.24, 0.35]), 'grass', GRASS_TINTS), 0.72),
    many(26_000),
    (matrix, color) => {
      const spot = randomSpot(random);
      if (spot.y < sandLine(spot.x, spot.z) + 0.13 || land.bareDistance(spot.x, spot.z) < 0.2) return false;
      if (land.campDistance(spot.x, spot.z) < GRASS_FROM || land.deckAt(spot.x, spot.z)) return false;
      if (isUnderRoof(land, spot.x, spot.z, 0.08)) return false;
      // Tall and thick in some places, short and thin in others
      const lush = THREE.MathUtils.smoothstep(patches(spot.x * 2.3 + 9, spot.z * 2.3), 0.35, 0.8);
      if (random() > 0.25 + lush * 0.75 || !room.isFree(spot, 0.02)) return false;
      place(matrix, spot, random() * Math.PI * 2, between(random, 0.65, 0.95) + lush * 0.75);
      color.copy(grassColor(spot.x, spot.z)).multiplyScalar(between(random, 0.9, 1.12));
      return true;
    },
    { far: FAR.grass, thins: GRASS_THINS },
  );
}

/** Remembers where its flowers are, for the bees. */
function makeDaisies(room: Room, air: Air, loose: Loose[], taken: Bed[]) {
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
  const beds = makeBeds(random, many(22), [1, 3.6], (spot) => isMeadow(spot, 1), taken);
  const inBeds = spotsIn(random, beds);
  const rows = new Rows(random, 0);
  const count = many(900) + rows.count;
  const blooming = growing(sway(toon({ vertexColors: true }), air, 0.3), SIZES.daisies);
  const material = frosted(giveWay(blooming, air, 0.25, 0.35), 0.4);
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    // A few grow on their own, anywhere in the grass
    const inRow = random() < rows.count / count ? rows.spot() : null;
    const found = inRow ?? (random() < 0.12 ? { ...randomSpot(random), bed: null } : inBeds());
    if (!found) return false;
    const { bed, x, y, z } = found;
    const spot = { x, y, z };
    if (spot.y < 1.1 || !isFree(spot, 0.2, 0.9) || (!bed && land.woods(spot.x, spot.z) > 0.4)) return false;
    const scale = between(random, 0.8, 1.35);
    if (!room.take(spot, 0.085 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    // Every bed has its own color, with a few others in between
    const own = inRow ? inRow.row : bed && random() < 0.8 ? beds.indexOf(bed) : null;
    const kind = own ?? Math.floor(random() * colors.length);
    const petals = colors[kind % colors.length] ?? '#fff';
    color.set(petals);
    loose.push({ ...spot, y: spot.y + 0.27 * scale, kind: 'petal', colors: [petals], radius: 0 });
    return true;
  };
  const simple = mergeGeometries([
    ...[0, 1, 2, 3, 4].map((i) =>
      speck('#fff', [0.055, 0.02, 0.036])
        .translate(0.055, 0.24, 0)
        .rotateY((i / 5) * Math.PI * 2),
    ),
    speck('#ffd766', [0.035, 0.035, 0.035]).translate(0, 0.255, 0),
    stick('#6aa84f', 0.012, 0.24),
  ]);
  return scatter(mergeGeometries([bloom, heart, stem]), material, count, put, {
    far: FAR.flowers,
    square: FIELD_SQUARE,
    simple: { geometry: simple, from: SIMPLE.flowers },
  });
}

const LAVENDER = ['#9a80e0', '#b79cf2'];

function makeLavender(room: Room, air: Air, found: Loose[], taken: Bed[]) {
  const random = createRandom(58);
  const heightOf = (i: number) => 0.34 + (i % 3) * 0.07;
  const leaning = (part: THREE.BufferGeometry, i: number) =>
    part
      .rotateX(0.16)
      .rotateY(i * 1.26)
      .translate(Math.cos(i * 1.9) * 0.05, 0, Math.sin(i * 1.9) * 0.05);
  const simple = mergeGeometries(
    [0, 1, 2, 3, 4].flatMap((i) => [
      leaning(stick('#7aa765', 0.01, heightOf(i)), i),
      leaning(speck(LAVENDER[i % 2] ?? '', [0.03, 0.08, 0.03]).translate(0, heightOf(i) + 0.05, 0), i),
    ]),
  );
  const stalks = [0, 1, 2, 3, 4].flatMap((i) => {
    const height = heightOf(i);
    const lean = (part: THREE.BufferGeometry) => leaning(part, i);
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
  const blooming = growing(sway(toon({ vertexColors: true }), air, 0.25), SIZES.lavender);
  const material = frosted(giveWay(blooming, air, 0.3, 0.45), 0.4);
  const inBeds = spotsIn(
    random,
    makeBeds(random, many(8), [1.2, 2.4], (spot) => isMeadow(spot, 1.2), taken),
  );
  const rows = new Rows(random, 1);
  const count = many(520) + rows.count;
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const spot = random() < rows.count / count ? rows.spot() : inBeds();
    if (!spot || spot.y < 1.1 || !isFree(spot, 0.3)) return false;
    const scale = between(random, 0.85, 1.35);
    if (!room.take(spot, 0.11 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    found.push({ x: spot.x, y: spot.y + 0.44 * scale, z: spot.z, kind: 'petal', colors: LAVENDER, radius: 0 });
    return true;
  };
  return scatter(mergeGeometries(stalks), material, count, put, {
    far: FAR.flowers,
    square: FIELD_SQUARE,
    simple: { geometry: simple, from: SIMPLE.flowers },
  });
}

const TULIPS = ['#f2596b', '#ffb84d', '#ff9dbb', '#fff3e2', '#b98ae0'];

/** They come up in spring, each bed in its own color. */
function makeTulips(room: Room, air: Air, found: Loose[], taken: Bed[]) {
  const random = createRandom(73);
  const petals = [0, 1, 2, 3, 4, 5].map((i) =>
    painted(
      new THREE.SphereGeometry(0.034, 6, 5)
        .scale(0.8, 1.5, 0.45)
        .rotateX(-0.12)
        .translate(0, 0.315, i % 2 ? 0.026 : 0.034)
        .rotateY((i / 6) * Math.PI * 2),
      i % 2 ? '#fff' : '#f3dfe2',
    ),
  );
  const stem = painted(new THREE.CylinderGeometry(0.009, 0.012, 0.29, 5).translate(0, 0.145, 0), '#7fc46a');
  const blades = [0, 2.6].map((turn) =>
    painted(
      new THREE.SphereGeometry(0.1, 5, 5).scale(0.2, 1, 0.06).rotateX(0.35).translate(0, 0.1, 0.045).rotateY(turn),
      '#8fd07a',
    ),
  );
  const blooming = growing(sway(toon({ vertexColors: true }), air, 0.2), SIZES.tulips);
  const material = frosted(giveWay(blooming, air, 0.25, 0.4), 0.4);
  const beds = makeBeds(random, many(14), [0.7, 1.9], (spot) => isMeadow(spot, 0.8), taken);
  const inBeds = spotsIn(random, beds);
  const rows = new Rows(random, 1);
  const count = many(460) + rows.count;
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const inRow = random() < rows.count / count ? rows.spot() : null;
    const inBed = inRow ?? inBeds();
    if (!inBed) return false;
    const { bed, x, y, z } = inBed;
    const spot = { x, y, z };
    if (spot.y < 1.1 || !isFree(spot, 0.2, 0.9)) return false;
    const scale = between(random, 0.85, 1.3);
    if (!room.take(spot, 0.07 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    const own = inRow ? inRow.row : random() < 0.85 ? beds.indexOf(bed) : null;
    const kind = own ?? Math.floor(random() * TULIPS.length);
    const petals = TULIPS[kind % TULIPS.length] ?? '#fff';
    color.set(petals);
    found.push({ ...spot, y: spot.y + 0.33 * scale, kind: 'petal', colors: [petals], radius: 0 });
    return true;
  };
  const simple = mergeGeometries([
    speck('#fff', [0.055, 0.058, 0.055]).translate(0, 0.315, 0),
    stick('#7fc46a', 0.012, 0.29),
    ...[0, 2.6].map((turn) =>
      speck('#8fd07a', [0.02, 0.1, 0.008]).rotateX(0.35).translate(0, 0.1, 0.045).rotateY(turn),
    ),
  ]);
  return scatter(mergeGeometries([...petals, stem, ...blades]), material, count, put, {
    far: FAR.flowers,
    square: FIELD_SQUARE,
    simple: { geometry: simple, from: SIMPLE.flowers },
  });
}

/** Christmas roses, the only flowers that bloom in the snow. They grow in the fields where the others are the rest of the year. */
function makeRoses(room: Room, air: Air, found: Loose[]) {
  const random = createRandom(24);
  const rows = new Rows(random, 1);
  const petals = [0, 1, 2, 3, 4].map((i) =>
    painted(
      new THREE.SphereGeometry(0.056, 7, 5)
        .scale(1, 0.32, 0.85)
        .rotateZ(0.35)
        .translate(0.056, 0.25, 0)
        .rotateY((i / 5) * Math.PI * 2),
      i % 2 ? '#ffffff' : '#fbe9ee',
    ),
  );
  const leafs = [0, 1, 2, 3, 4].map((i) =>
    painted(
      new THREE.SphereGeometry(0.1, 5, 4)
        .scale(1, 0.12, 0.34)
        .rotateZ(0.42)
        .translate(0.1, 0.09, 0)
        .rotateY((i / 5) * Math.PI * 2 + 0.3),
      '#4d8a5b',
    ),
  );
  const heart = painted(new THREE.SphereGeometry(0.03, 6, 5).translate(0, 0.262, 0), '#f3d765');
  const stem = painted(new THREE.CylinderGeometry(0.011, 0.012, 0.25, 5).translate(0, 0.125, 0), '#7fa86a');
  const colors = ['#ffffff', '#ffdbe4', '#f3c3d6'];
  const material = giveWay(growing(sway(toon({ vertexColors: true }), air, 0.2), SIZES.roses), air, 0.25, 0.35);
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const spot = rows.spot();
    if (!spot || !isFree(spot, 0.2, 0.9)) return false;
    const scale = between(random, 1, 1.5);
    if (!room.take(spot, 0.09 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    const petals = colors[spot.row % colors.length] ?? '#fff';
    color.set(petals);
    found.push({ x: spot.x, y: spot.y + 0.27 * scale, z: spot.z, kind: 'petal', colors: [petals], radius: 0 });
    return true;
  };
  const simple = mergeGeometries([
    ...[0, 1, 2, 3, 4].map((i) =>
      speck(i % 2 ? '#ffffff' : '#fbe9ee', [0.056, 0.018, 0.048])
        .rotateZ(0.35)
        .translate(0.056, 0.25, 0)
        .rotateY((i / 5) * Math.PI * 2),
    ),
    ...[0, 1, 2, 3, 4].map((i) =>
      speck('#4d8a5b', [0.1, 0.012, 0.034])
        .rotateZ(0.42)
        .translate(0.1, 0.09, 0)
        .rotateY((i / 5) * Math.PI * 2 + 0.3),
    ),
    speck('#f3d765', [0.03, 0.03, 0.03]).translate(0, 0.262, 0),
    stick('#7fa86a', 0.012, 0.25),
  ]);
  return scatter(mergeGeometries([...petals, ...leafs, heart, stem]), material, rows.count, put, {
    far: FAR.flowers,
    square: FIELD_SQUARE,
    simple: { geometry: simple, from: SIMPLE.flowers },
  });
}

/** Whether nothing stands at a spot for part of the year, which leaves and pebbles would stick out of. */
function isLeftFree() {
  const standing = SEASONS.flatMap((season) => extras.in(season));
  return ({ x, z }: Point) => standing.every((prop) => Math.hypot(prop.x - x, prop.z - z) > prop.radius + STICKS_OUT);
}
/** What stands there is up to this much wider than what players can't walk through, in metres. */
const STICKS_OUT = 0.5;

/** Leaves on the ground in fall, most of them under the trees they came from. */
function makeFallen() {
  const random = createRandom(88);
  // Pointed at both ends, and a little folded along its middle
  const side = (way: number) => {
    const [stalk, low, high, tip] = [
      [0, 0, -0.1],
      [way * 0.055, 0.012, -0.045],
      [way * 0.05, 0.012, 0.035],
      [0, 0, 0.1],
    ] as const;
    return [stalk, low, high, stalk, high, tip].flat();
  };
  const leaf = flat([...side(-1), ...side(1)]);
  const oaks = land.props.flatMap(({ kind, ...prop }) => (isLeafy(kind) ? [{ ...prop, kind }] : []));
  const material = growing(sameFromBehind(litFromAbove({ side: THREE.DoubleSide })), SIZES.fallen);
  const isUnused = isLeftFree();
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const oak = random() < 0.62 ? oaks[Math.floor(random() * oaks.length)] : undefined;
    const reach = oak ? LITTER[oak.kind] * oak.scale : 0;
    const [turn, away] = [random() * Math.PI * 2, reach * Math.sqrt(random())];
    const spot = oak
      ? { x: oak.x + Math.cos(turn) * away, y: 0, z: oak.z + Math.sin(turn) * away }
      : randomSpot(random);
    spot.y = land.terrainHeight(spot.x, spot.z);
    if (spot.y < 0.5 || Math.hypot(spot.x, spot.z) < CLEARED || land.deckAt(spot.x, spot.z)) return false;
    if (isUnderRoof(land, spot.x, spot.z, 0.05) || land.inSpring(spot) > 0 || !isUnused(spot)) return false;
    place(
      matrix,
      { ...spot, y: spot.y + between(random, 0.025, 0.05) },
      random() * Math.PI * 2,
      between(random, 0.7, 1.3),
    );
    const own = oak?.kind === 'birch' ? GOLDEN : FALL_LEAVES;
    color.set((oak ? drawn(own, oak) : FALL_LEAVES[Math.floor(random() * FALL_LEAVES.length)]) ?? '#fff');
    color.multiplyScalar(between(random, 0.82, 1.08));
    return true;
  };
  return scatter(leaf, material, many(2600), put, { far: FAR.fallen });
}
/** How far around a tree its leaves lie, in metres. */
const LITTER: Record<LeafyKind, number> = { oak: 3.4, birch: 2.2, oldTree: 7 };
/** Nothing lies this close to the fire, in metres. */
const CLEARED = 2;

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
  const any = createRandom(92);
  const simple = balls.map(([x, y, z, size]) => clump(any, [x, y, z], size, colors, FAR_OFF));
  if (berries) {
    for (let i = 0; i < 22; i++) {
      const [x, y, z, size] = balls[i % balls.length] ?? balls[0];
      const turn = random() * Math.PI * 2;
      const height = between(random, 0.05, 0.85);
      const around = Math.sqrt(1 - height * height) * size * 1.03;
      const spot = [x + Math.cos(turn) * around, y + height * size * 0.9, z + Math.sin(turn) * around] as const;
      const berry = new THREE.IcosahedronGeometry(0.038, 1).translate(...spot);
      berry.deleteAttribute('uv');
      const color = i % 5 ? '#e2475b' : '#f58a7c';
      parts.push(painted(berry, color));
      simple.push(speck(color, [0.042, 0.042, 0.042]).translate(...spot));
    }
  }
  const leafy = giveWay(sway(toon({ vertexColors: true, side: THREE.DoubleSide }), air, 0.02), air, 0.17, 0.8);
  const material = snowy(sameFromBehind(seeThrough(seasonal(leafy, 'bush', BUSH_TINTS), air)), 0.3);
  // Thickets along the edge of the woods
  const isEdge = (spot: Spot) => {
    const depth = land.woods(spot.x, spot.z);
    return spot.y > 1.1 && depth > 0.1 && depth < 0.75 && isFree(spot, 0.8, 4.4);
  };
  const inBeds = spotsIn(random, makeBeds(random, many(berries ? 7 : 17), [1.1, 2.2], isEdge, taken));
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const inBed = inBeds();
    if (!inBed) return false;
    const { bed, ...spot } = inBed;
    // Big in the middle, small around it, and grown into each other
    const middle = 1 - Math.hypot(bed.x - spot.x, bed.z - spot.z) / bed.radius;
    const scale = between(random, 0.55, 0.85) + Math.max(0, middle) * 0.75;
    if (spot.y < 1 || !isFree(spot, 0.6, 3.4)) return false;
    if (!room.take(spot, 0.6 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    color.set('#fff').multiplyScalar(between(random, 0.9, 1.06));
    found.push({ ...spot, y: spot.y + 0.4 * scale, kind: 'leaf', colors, radius: 0.5 * scale });
    return true;
  };
  const geometry = mergeGeometries(simple);
  const options = {
    far: FAR.bushes,
    castShadow: true,
    // Nobody can count the leaves in a shadow
    caster: geometry,
    layer: SUN_ONLY,
    simple: { geometry, from: SIMPLE.bushes },
  };
  return scatter(mergeGeometries(parts), material, many(berries ? 30 : 90), put, options);
}

function makeFerns(room: Room, air: Air, found: Loose[]) {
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
    many(26),
    [0.9, 2],
    (spot) => spot.y > 1.1 && land.woods(spot.x, spot.z) > 0.6 && isFree(spot, 0.3),
  );
  const inBeds = spotsIn(random, beds);
  return scatter(
    mergeGeometries(fronds),
    frosted(
      growing(seasonal(leaves(air, 0.12, [0.24, 0.45], { vertexColors: true }), 'fern', FERN_TINTS), SIZES.ferns),
      0.5,
    ),
    many(280),
    (matrix, color) => {
      const spot = inBeds();
      if (!spot || spot.y < 1 || !isFree(spot, 0.2)) return false;
      const scale = between(random, 0.7, 1.35);
      if (!room.take(spot, 0.27 * scale)) return false;
      place(matrix, spot, random() * Math.PI * 2, scale);
      color.set('#5d9f58').lerp(new THREE.Color('#86b957'), random());
      found.push({ ...spot, y: spot.y + 0.3 * scale, kind: 'fern', colors: [], radius: 0.4 * scale });
      return true;
    },
    { far: FAR.ferns },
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
  const trees = land.props.filter(({ kind }) => kind === 'pine' || kind === 'oak' || kind === 'birch');
  let tree = trees[0];
  let left = 0;
  const material = growing(snowy(toon({ vertexColors: true })), SIZES.mushrooms);
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    // A few together at the foot of a tree
    if (left-- <= 0) {
      tree = trees[Math.floor(random() * trees.length)];
      left = Math.floor(between(random, 2, 6));
    }
    if (!tree) return false;
    const [turn, away] = [between(random, 0, 1.6) + tree.rotation, tree.radius + between(random, 0.1, 0.7)];
    const [x, z] = [tree.x + Math.cos(turn) * away, tree.z + Math.sin(turn) * away];
    const spot = { x, y: land.terrainHeight(x, z) - 0.01, z };
    const scale = between(random, 0.7, 1.8);
    if (spot.y < 0.9 || !room.take(spot, 0.13 * scale)) return false;
    place(matrix, spot, random() * Math.PI * 2, scale);
    color.set('#fff').multiplyScalar(between(random, 0.92, 1.05));
    return true;
  };
  const simple = mergeGeometries([
    speck(red ? '#e04f46' : '#c48a55', [0.12, 0.055, 0.12]).translate(0, 0.145, 0),
    stick('#fbf0dc', 0.036, 0.13),
  ]);
  return scatter(mergeGeometries(parts), material, many(80), put, {
    far: FAR.mushrooms,
    castShadow: true,
    caster: simple,
    simple: { geometry: simple, from: SIMPLE.flowers },
    shadows: growing(new THREE.MeshDepthMaterial(), SIZES.mushrooms),
    layer: SUN_ONLY,
  });
}

/** Whether a spot is in the river, or close to its water. */
const isAtRiver = ({ x, z }: Spot) => land.coastDistance(x, z) < -5 && (land.river?.bank(x, z, []).away ?? 1) < 1;

/** Whether a spot is under a dock or a bridge, or within `margin` metres of one. */
const isAtDeck = (spot: Spot, margin: number) =>
  land.decks.some((deck) => {
    const { along, across } = seenFrom(deck, deck.rotation, spot);
    return along > -margin && along < deck.length + margin && Math.abs(across) < deck.half + margin;
  });

/** Where people sit on the sand and walk into the sea, `REEDS_FROM` metres around the fire on a beach too. */
const isBathed = ({ x, z }: Spot) => land.onStrand(x, z) > 0 || land.campDistance(x, z) < REEDS_FROM;
const REEDS_FROM = 6;

function makeReeds(room: Room, air: Air, found: Loose[]) {
  const random = createRandom(45);
  const parts = Array.from({ length: 9 }, (_, i) => {
    const height = 0.6 + (i % 4) * 0.13;
    return flat([-0.022, 0, 0, 0.022, 0, 0, 0.03, height, height * 0.18], i % 2 ? '#8fae5a' : '#a9bd68')
      .rotateY(i * 2.2)
      .translate(Math.cos(i * 2.4) * 0.11, 0, Math.sin(i * 2.4) * 0.11);
  });
  const simple = [...parts];
  for (const [x, z, height] of [
    [0.05, 0.02, 0.86],
    [-0.07, 0.06, 0.72],
  ] as const) {
    const stalk = new THREE.CylinderGeometry(0.008, 0.01, height, 4).translate(x, height / 2, z).toNonIndexed();
    const tail = new THREE.CapsuleGeometry(0.026, 0.11, 3, 7).translate(x, height, z).toNonIndexed();
    for (const part of [stalk, tail]) part.deleteAttribute('uv');
    parts.push(painted(stalk, '#97a860'), painted(tail, '#7d5236'));
    simple.push(
      stick('#97a860', 0.01, height).translate(x, 0, z),
      speck('#7d5236', [0.028, 0.085, 0.028]).translate(x, height, z),
    );
  }
  // At the river they stand in the water too. Docks and bridges stay free of them.
  const fits = (spot: Spot, [least, most]: readonly [number, number]) =>
    spot.y > (isAtRiver(spot) ? -0.35 : least) &&
    spot.y < most &&
    !isAtDeck(spot, 2) &&
    !land.isOnPath(spot.x, spot.z, 0.5) &&
    !isBathed(spot);
  const beds = makeBeds(random, many(13), [1, 2.2], (spot) => fits(spot, [0.1, 0.4]));
  const inBeds = spotsIn(random, beds);
  return scatter(
    mergeGeometries(parts),
    frosted(seasonal(leaves(air, 0.09, [0.36, 0.95], { vertexColors: true }), 'reeds', REED_TINTS), 0.45),
    many(180),
    (matrix, color) => {
      const spot = inBeds();
      if (!spot || !fits(spot, [0.02, 0.5])) return false;
      if (!room.take(spot, 0.15)) return false;
      const scale = between(random, 0.8, 1.3);
      place(matrix, spot, random() * Math.PI * 2, scale);
      color.set('#fff').multiplyScalar(between(random, 0.92, 1.08));
      found.push({ ...spot, y: spot.y + 0.4 * scale, kind: 'reed', colors: [], radius: 0.15 * scale });
      return true;
    },
    { far: FAR.reeds, simple: { geometry: mergeGeometries(simple), from: SIMPLE.flowers } },
  );
}

/** How many pebbles lie on a metre of a way. */
const PEBBLES = 0.5;

/** A spot for every metre of the ways, only once where several of them are the same. */
function alongWays() {
  const found: Point[] = [];
  for (const { spots } of land.ways) {
    const before = found.length;
    let left = 0;
    spots.slice(1).forEach((to, i) => {
      const from = spots[i] ?? to;
      const long = Math.hypot(to.x - from.x, to.z - from.z);
      for (; left < long; left += 1) {
        const at = { x: from.x + ((to.x - from.x) * left) / long, z: from.z + ((to.z - from.z) * left) / long };
        if (found.slice(0, before).every((other) => Math.hypot(other.x - at.x, other.z - at.z) > 1)) found.push(at);
      }
      left -= long;
    });
  }
  return found;
}

function makePebbles(room: Room) {
  const isUnused = isLeftFree();
  const random = createRandom(23);
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(ROCKS[0] ?? [], 3));
  geometry.computeVertexNormals();
  const colors = ['#a9adb2', '#c5b8a4', '#8e9299', '#d8cbb4'];
  const isClear = ({ x, z }: Spot) =>
    land.near(x, z).every((prop) => Math.hypot(prop.x - x, prop.z - z) > prop.radius + 0.25);
  const isOnBeach = ({ y }: Spot) => y > 0.05 && y < 0.95;
  const inBeds = spotsIn(random, makeBeds(random, many(34), [0.4, 1.3], isOnBeach));
  // All along the ways, more of them at their sides, where nobody walks
  const along = alongWays();
  const alongTheWays = () => {
    const middle = along[Math.floor(random() * along.length)];
    if (!middle) return null;
    const [x, z] = [middle.x + between(random, -1.6, 1.6), middle.z + between(random, -1.6, 1.6)];
    const bare = land.bareDistance(x, z);
    if (bare > -0.1 || land.campDistance(x, z) < 0 || land.deckAt(x, z)) return null;
    return random() < (bare > -0.6 ? 1 : 0.3) ? onGround(x, z) : null;
  };
  // And a few in the camp, towards its edge
  const inTheCamp = () => {
    const [turn, away] = [random() * Math.PI * 2, land.clearing * random() ** 0.35];
    return onGround(Math.cos(turn) * away, Math.sin(turn) * away);
  };
  const onTheBeach = () => {
    const spot = inBeds();
    return spot && isOnBeach(spot) ? spot : null;
  };
  // The bed of the river is full of them
  const inTheRiver = () => {
    const bend = land.river?.bends[Math.floor(random() * land.river.bends.length)];
    if (!bend) return null;
    const { x, z } = beside(bend, bend.turn, between(random, -1.5, 1.5), between(random, -1, 1) * (bend.width + 0.5));
    return land.coastDistance(x, z) < -4 ? onGround(x, z) : null;
  };
  const kinds = [
    { find: alongTheWays, left: Math.round(along.length * PEBBLES) },
    { find: inTheCamp, left: Math.round((26 * land.clearing) / 6.6) },
    { find: onTheBeach, left: many(170) },
    { find: inTheRiver, left: Math.round((land.river?.length ?? 0) * 3) },
  ];
  const count = kinds.reduce((sum, { left }) => sum + left, 0);
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const kind = kinds[Math.floor(random() * kinds.length)];
    const spot = kind?.left ? kind.find() : null;
    if (!kind || !spot || !isClear(spot)) return false;
    const size = between(random, 0.035, 0.12) * (kind.find === inTheRiver ? 1.6 : 1);
    if (!isUnused(spot) || !room.take(spot, size)) return false;
    place(matrix, { ...spot, y: spot.y - 0.01 }, random() * Math.PI * 2, size);
    kind.left--;
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    return true;
  };
  const simple = new THREE.OctahedronGeometry(1).scale(0.92, 0.72, 0.8).translate(0, 0.17, 0);
  return scatter(geometry, snowy(toon({})), count, put, {
    far: FAR.pebbles,
    simple: { geometry: simple, from: SIMPLE.pebbles },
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
  const put = (matrix: THREE.Matrix4, color: THREE.Color) => {
    const spot = randomSpot(random);
    if (spot.y < 0.06 || spot.y > 0.75 || land.coastDistance(spot.x, spot.z) < -14) return false;
    if (!room.take(spot, 0.15)) return false;
    place(matrix, spot, random() * Math.PI * 2, between(random, 0.8, 1.5));
    color.set(colors[Math.floor(random() * colors.length)] ?? '#fff');
    return true;
  };
  return scatter(geometry, toon({ side: THREE.DoubleSide }), many(stars ? 22 : 70), put, { far: FAR.shells });
}

/** Keeps a place free that's wider than what fits into the squares of a `Room`. */
function reserveRound(room: Room, { x, z }: Point, radius: number) {
  const steps = Math.ceil(radius / RESERVED);
  for (let i = -steps; i <= steps; i++) {
    for (let j = -steps; j <= steps; j++) {
      const [dx, dz] = [i * RESERVED, j * RESERVED];
      if (Math.hypot(dx, dz) < radius)
        room.reserve({ x: x + dx, z: z + dz }, Math.min(RESERVED, radius - Math.hypot(dx, dz)));
    }
  }
}
const RESERVED = 0.6;

/** Everything that grows on the island or lies around on it, apart from the trees. */
export class Plants {
  readonly root = new THREE.Group();
  /** The tops of all flowers that are shown. */
  readonly flowers: Spot[] = [];
  /** Everything that rustles when it's touched, of what is shown, by the square it's in. */
  private loose = new Map<number, Loose[]>();
  private all: { crowd: Crowd; loose: Loose[]; sizes: Record<Nature, number> | null }[];
  private amount = 1;
  private nature: Nature = 'summer';

  constructor(air: Air) {
    // So that no two kinds share a bed
    const taken: Bed[] = land.spots
      .filter(({ kind }) => kind === 'flowers')
      .map(({ x, z }) => ({ ...onGround(x, z), radius: FLOWERS.reach, heaps: [] }));
    const room = new Room();
    // Nothing grows through logs
    for (const log of land.props.filter(({ kind }) => kind === 'log'))
      for (const along of LOGS.along)
        room.reserve(beside(log, log.rotation + Math.PI / 2, along * log.scale), LOGS.wide * log.scale);
    // Nor through what else is on the ground
    for (const { x, z } of land.springs) reserveRound(room, { x, z }, SPRING.radius + SPRING.shore);
    for (const spot of land.spots) {
      const stands = STANDS[spot.kind];
      if (spot.kind === 'wreck')
        for (const along of [-0.75, -0.25, 0.25, 0.75])
          reserveRound(room, beside(spot, spot.heading, along * WRECK.half), WRECK.wide);
      else if (stands) reserveRound(room, spot, stands.radius);
    }
    for (const stone of land.props.filter(({ kind }) => kind === 'stone')) room.reserve(stone, stone.radius);
    const add = (
      make: (found: Loose[]) => Crowd,
      sizes: Record<Nature, number> | null = null,
    ): (typeof this.all)[number] => {
      const loose: Loose[] = [];
      return { crowd: make(loose), loose, sizes };
    };
    this.all = [
      add((found) => makeBushes(room, air, false, found, taken)),
      add((found) => makeBushes(room, air, true, found, taken)),
      add(() => makeMushrooms(room, true), SIZES.mushrooms),
      add(() => makeMushrooms(room, false), SIZES.mushrooms),
      add((found) => makeDaisies(room, air, found, taken), SIZES.daisies),
      add((found) => makeLavender(room, air, found, taken), SIZES.lavender),
      add((found) => makeFerns(room, air, found), SIZES.ferns),
      add((found) => makeReeds(room, air, found)),
      add(() => makePebbles(room)),
      add(() => makeShells(room, false)),
      add(() => makeShells(room, true)),
      add((found) => makeTulips(room, air, found, taken), SIZES.tulips),
      add((found) => makeRoses(room, air, found), SIZES.roses),
      add(() => makeFallen(), SIZES.fallen),
      // Around all of the others
      add(() => makeGrass(room, air)),
    ];
    this.collect();
    this.root.add(...this.all.map(({ crowd }) => crowd.root));
  }

  /** Shows only this share of them, from 0 to 1. */
  setAmount(amount: number) {
    this.amount = amount;
    this.collect();
  }

  /** Lets go of what doesn't grow in this season. How big things get is up to their shaders. */
  setNature(nature: Nature) {
    if (nature === this.nature) return;
    this.nature = nature;
    this.collect();
  }

  /** Shows those that are close enough to the camera. */
  look(camera: THREE.Vector3) {
    for (const { crowd, sizes } of this.all) {
      crowd.root.visible = sizes?.[this.nature] !== 0;
      if (crowd.root.visible) crowd.look(camera);
    }
  }

  dispose() {
    for (const { crowd } of this.all) crowd.dispose();
  }

  /** What rustles when it's touched, close to a spot. */
  looseNear(x: number, z: number) {
    return AROUND.flatMap(([dx, dz]) => this.loose.get(squareOf(x + dx, z + dz)) ?? []);
  }

  private collect() {
    this.loose.clear();
    const flowers: Spot[] = [];
    for (const { crowd, loose, sizes } of this.all) {
      crowd.setShare(this.amount);
      if (sizes?.[this.nature] === 0) continue;
      for (const plant of loose.slice(0, Math.round(loose.length * this.amount))) {
        const square = squareOf(plant.x, plant.z);
        const there = this.loose.get(square);
        if (there) there.push(plant);
        else this.loose.set(square, [plant]);
        if (plant.kind === 'petal') flowers.push(plant);
      }
    }
    // The same list again, as the bees hold on to it. Without any flowers they sleep, and need to know where.
    if (!flowers.length) return;
    this.flowers.length = 0;
    for (const flower of flowers) this.flowers.push(flower);
  }
}

/** Plants are kept in squares this wide, in metres. */
const SQUARE = 3;
const squareOf = (x: number, z: number) => Math.floor(x / SQUARE) * 4096 + Math.floor(z / SQUARE);
const AROUND = [-1, 0, 1].flatMap((x) => [-1, 0, 1].map((z) => [x * SQUARE, z * SQUARE] as const));
