// bun tools/bakery/characters.ts: converts the shapes of Pawfire's animals, clothes and hats once, into raw/characters.
// Then characters.gd makes Godot files of them, in made/characters: characters.sh does both.
import { mkdirSync } from 'node:fs';

Reflect.set(globalThis, 'document', {
  createElement: () => ({ getContext: () => null, style: {}, append() {}, classList: { add() {}, toggle() {} } }),
});
/** How much longer legs are than in Pawfire, in metres: cloth cut through the feet of whoever sat. Everything else follows from it. */
Reflect.set(globalThis, 'longerLegs', 0.025);
/** And monkeys have a tail with a round curl at its end. */
Reflect.set(globalThis, 'curledTails', true);
const PAWFIRE = `${import.meta.dir}/../../../..`;
const GAME = `${import.meta.dir}/original/game`;
const OUT = `${import.meta.dir}/../../raw/characters`;
mkdirSync(OUT, { recursive: true });
const { BACKS, CLOTHES, FACES, GLASSES, HATS, NECKWEAR, randomLook, createRandom, SPECIES } = await import(
  `${PAWFIRE}/packages/shared/src/index.ts`
);
const { Cat } = await import(`${GAME}/cat.ts`);
const { joinParts } = await import(`${GAME}/whole-cat.ts`);
const shapes = await import(`${GAME}/cat-shapes.ts`);
const { HANGS: SKIRTS } = await import(`${GAME}/garments.ts`);
const { CAPE_HANGS } = await import(`${GAME}/backs.ts`);
const wardrobe = await import(`${GAME}/wardrobe.ts`);
const { glassesFit } = await import(`${GAME}/glasses.ts`);
const { FACES: faceShapes } = await import(`${GAME}/drafts/faces.ts`);
const THREE = await import(`${import.meta.dir}/../node_modules/three/build/three.module.js`);
const { mergeGeometries } = await import(
  `${import.meta.dir}/../node_modules/three/examples/jsm/utils/BufferGeometryUtils.js`
);
const { seenOf, slim } = await import('./slim');
const { inStrips } = await import('./order');
const { roundOf, ROUNDEST } = await import('./line');
const { tailRim } = await import('./tail_rims');
const { INK, piece: dyed, thinLine } = await import(`${GAME}/sewing.ts`);
type Field = (x: number, y: number, z: number) => number;
type Levels = Record<number, number>;
/** How far off the shapes of each level are at most, in metres: less than a pixel from where on they're shown. */
const LEVELS: Levels = Object.fromEntries(
  (process.env.LEVELS ?? '0.001,0.003,0.008').split(',').map((error, level) => [level, Number(error)]),
);
/** The same for what's made of many small things, where half a millimetre more doesn't show. */
const LEVELS_OF_SMALL: Levels = { ...LEVELS, 0: 0.0015 };
// Their arms are flat, and end in a tip that bends down
const LEVELS_OF_GLASSES: Levels = { 0: 0.0015, 1: 0.0025, 2: 0.0045 };
/** Cloth is smooth, and shows it less than a face does. */
const LEVELS_OF_CLOTHES: Levels = { 0: 0.0013, 1: 0.004, 2: 0.0095 };
/** The lines around tails have few triangles to begin with. */
const LEVELS_OF_RIMS: Levels = { 0: 0.0003, 1: 0.0006, 2: 0.001 };
/** What's thin and lies on fur, which is made for each level by itself: straps, masks and what's over a head. */
const LEVELS_OF_THIN: Levels = { 0: 0.0008, 1: 0.002, 2: 0.005 };
/** Hats that are made for each level by themselves, and how far off they are then. */
const MADE_BY_LEVEL: Record<string, Levels> = {
  bucket: LEVELS,
  headphones: LEVELS_OF_THIN,
  earmuffs: LEVELS_OF_THIN,
  chef: LEVELS_OF_THIN,
};
/** Which level those are made for: see kit.ts. */
const makeFor = (level: number) => Reflect.set(globalThis, 'draftLevel', level);
/** How many triangles something may have at each level, by a part of its name, and how much further off it is with each try until then. */
const MOST: Record<string, number[]> = {
  clothes: [7000, 2600, 1000],
  hat: [5700, 1800, 800],
  neck: [2600, 800, 300],
  glasses: [1200, 850, 300],
  face: [2000, 700, 250],
  back: [2100, 700, 250],
  head: [6600, 2300, 700],
  body: [6500, 2000, 750],
};
const COARSER = 1.04;
/** How deep what's sewn on has to be inside of the cloth to be left out, in metres. */
const SEWN_IN = 0.004;
/**
 * How deep something has to be inside of something else to be left out, in metres, and for fur under cloth at each level: rough shapes
 * would come through each other.
 */
const DEEP = 0.012;
const DEEP_AT = [DEEP, 0.006, 0.001];
/** Behind this tails come out of clothes. */
const HOLES = -0.14;
/** Around where tails come out, cloth and fur are so close to each other that both have to be this much rounder. */
const CARE = { more: 4, aside: 0.24, up: [0.05, 0.34] as const };
const aroundTail = (x: number, y: number, z: number) =>
  z < HOLES && Math.abs(x) < CARE.aside && y > CARE.up[0] && y < CARE.up[1] ? CARE.more : 1;
/**
 * Rough shapes are flat between their corners. For thin cloth that would let out what's right below, so all of it is this much further
 * out at each level, in metres. Thick cloth would cover the lines around tails instead.
 */
const LOOSER: Record<string, number[]> = {
  shirt: [0, 0.002, 0.0055],
  sweater: [0, 0, 0.0035],
  overalls: [0, 0, 0.0035],
  raincoat: [0, -0.003, -0.002],
};

/** The number of a piece for a hat that lies so close to the head that its line would sink into it: see outline.gdshaderinc. */
const CLOSE_HAT = 9;
const CLOSE_HATS = ['hat-ribbon', 'hat-headphones', 'hat-earmuffs'];
/** That of masks and the like. */
const FACE = 11;
/** And that of what's worn on the back. The game in the browser has none. */
const BACK = 10;
/** Numbers from 64 on are only this exact once they're packed: a fold that has no line must not become a strip of ink, which has a whole one. */
const [ROUGH_FROM, ROUGH_BY, WHOLE_FOLD] = [64, 1 / 16, 0.95];

/** One file: a list of what there is, and all numbers behind it. */
class Pack {
  private parts: Uint8Array[] = [];
  private at = 0;
  add(numbers: ArrayBufferView) {
    const bytes = new Uint8Array(numbers.buffer, numbers.byteOffset, numbers.byteLength).slice();
    const from = this.at;
    const room = new Uint8Array(Math.ceil(bytes.length / 4) * 4);
    room.set(bytes);
    this.parts.push(room);
    this.at += room.length;
    return [from, bytes.length];
  }
  async save(name: string, list: object) {
    const text = new TextEncoder().encode(JSON.stringify(list));
    const head = new Uint8Array(4);
    new DataView(head.buffer).setUint32(0, text.length, true);
    await Bun.write(`${OUT}/${name}`, new Blob([head, text, ...this.parts] as BlobPart[]));
  }
}
const pack = new Pack();
const meshes: Record<string, unknown> = {};
let triangles = 0;

/** How many rings an arm has from its shoulder to its wrist: it stretches to more than twice as long, and bends. */
const RINGS = 18;
const WRIST = -0.12;
/** This close to a ring, in metres, a corner is on it. */
const ON_RING = 0.0008;
/** The same shape with every triangle cut where a ring goes through it, for all of its numbers. */
function withRings(part: any) {
  const from = part.shape;
  const names = Object.keys(from.attributes);
  const all: Record<string, number[]> = Object.fromEntries(
    names.map((name) => [name, Array.from(from.getAttribute(name).array)]),
  );
  const sizes: Record<string, number> = Object.fromEntries(
    names.map((name) => [name, from.getAttribute(name).itemSize]),
  );
  const height = (corner: number) => all.position![corner * 3 + 1]!;
  let triangles: number[][] = [];
  for (let k = 0; k < from.index.count; k += 3) triangles.push([0, 1, 2].map((i) => from.index.getX(k + i)));
  for (let ring = 0; ring <= RINGS; ring++) {
    // Not right at the ends, where corners are already
    const y = (WRIST * ring) / RINGS;
    const made = new Map<string, number>();
    const between = (a: number, b: number) => {
      const key = a < b ? `${a} ${b}` : `${b} ${a}`;
      let corner = made.get(key);
      if (corner === undefined) {
        corner = all.position!.length / 3;
        const share = (y - height(a)) / (height(b) - height(a));
        for (const name of names)
          for (let k = 0; k < sizes[name]!; k++)
            all[name]!.push(
              all[name]![a * sizes[name]! + k]! * (1 - share) + all[name]![b * sizes[name]! + k]! * share,
            );
        made.set(key, corner);
      }
      return corner;
    };
    // Whether a corner is above it, below it or as good as on it. Edges are cut or not whichever triangle they're looked at from, or
    // there would be gaps, which can't be simplified either.
    const side = (corner: number) => (Math.abs(height(corner) - y) < ON_RING ? 0 : Math.sign(height(corner) - y));
    triangles = triangles.flatMap((three) => {
      const first = [0, 1, 2].find(
        (i) => side(three[i]!) * side(three[(i + 1) % 3]!) < 0 && side(three[(i + 2) % 3]!) * side(three[i]!) <= 0,
      );
      if (first === undefined) return [three];
      // Its edge to the next one is cut, and either the one after that lies on the ring, or the edge from there is cut too
      const [a, b, c] = [three[first]!, three[(first + 1) % 3]!, three[(first + 2) % 3]!];
      const toB = between(a, b);
      if (!side(c))
        return [
          [a, toB, c],
          [toB, b, c],
        ];
      const toC = between(a, c);
      return [
        [a, toB, toC],
        [toB, b, c],
        [toB, c, toC],
      ];
    });
  }
  const shape = new THREE.BufferGeometry();
  for (const name of names)
    shape.setAttribute(name, new THREE.BufferAttribute(new Float32Array(all[name]!), sizes[name]!));
  return { ...part, shape: shape.setIndex(triangles.flat()) };
}

/** Which corners aren't worth drawing: whether that's so by where one is, what it's a piece of, and whether it can move by itself. */
type Hides = (spot: [number, number, number], piece: number, isLoose: boolean, level: number) => boolean;
/** How cloth is dyed that has ribs, tufts or a thin edge in its shape, by what it's on. Each of them would have a line of its own. */
const KNITTED: Record<string, number[]> = {
  'hat-beanie': [5],
  'hat-santa': [2],
  'hat-frog': [5],
  'clothes-sweater': [6],
};
/** Clothes that hang down loosely around the legs. The raincoat goes along with those by itself. From how high up, down to where, in metres, and how easily it moves, from 0 to 1. See `cloth_moved` in loose_ends.gdshaderinc. */
const HANGS: Record<string, [from: number, to: number, moves: number]> = { ...SKIRTS, cape: CAPE_HANGS };
/** So far up it's surely cloth, in metres. */
const ABOVE_HEM = 0.025;
const around: Record<string, number[]> = {};
/** Whatever goes along with an arm doesn't. */
const ARMS = [2, 3, 16, 17];
/** How far strips of ink are brought forward at each level, as a share of the most: rough shapes would cut through them. */
const STRIPS_NEARER = [0, 0.4, 1];
/** Those around tails, which tilt with them: they'd sink into the cloth on one side. */
const RIMS_NEARER = 1;
/** From where on a knitted part faces down enough to be its lower edge, which does have a line, and how softly that begins. */
const [LOWER_EDGE, SOFT_EDGE] = [0.5, 0.2];
/** Shapes of clothes for below some neckwear are by what those are called: everything else about them is the same. */
const SAME_AS: Record<string, string> = Object.fromEntries(
  Object.entries(wardrobe.BELOW_NECKWEAR as Record<string, Record<string, string>>).flatMap(([kind, others]) =>
    Object.values(others).map((other) => [other, kind]),
  ),
);
const isKnitted = (name: string, own: number) => KNITTED[name]?.includes(Math.floor(own + 0.01) % 8) ?? false;
/** How much of a corner of a head is in wool, whose lumps have no lines between them: only the ends of those would be seen, as if it were dirty. */
const WOOL_ENDS = 0.03;
function inWool(name: string, position: ArrayLike<number>, corner: number) {
  const [kind, part] = name.split('-') as [string, string];
  if ((part !== 'bare' && part !== 'covered') || !shapes.hasWool(kind)) return 0;
  const far = shapes.HEADS[kind].crown.field(
    Math.abs(position[corner * 3]!),
    position[corner * 3 + 1]!,
    position[corner * 3 + 2]!,
  );
  return Math.min(1, Math.max(0, 1 - far / WOOL_ENDS));
}
/** The legs of a body: from here up, in metres, they turn into the belly, where nothing is calmed anymore. */
const LEGS_TO = [0.17, 0.25] as const;
/** How much less they face up than they do. */
const LESS_UP = 0.8;
/**
 * Which way a body faces, for its light. The tops of its feet are almost level with a sun that stands behind it: it would only just graze
 * some triangles there and not others, which are jagged spots. So its legs are lit almost as if they went straight down.
 */
function calmed(piece: ArrayLike<number>, position: ArrayLike<number>, normal: ArrayLike<number>) {
  const ways = Float32Array.from(normal);
  for (let i = 0; i < piece.length; i++) {
    const up = normal[i * 3 + 1]!;
    if (piece[i] !== 0 || up <= 0) continue;
    const share = THREE.MathUtils.smoothstep(LEGS_TO[1] - position[i * 3 + 1]!, 0, LEGS_TO[1] - LEGS_TO[0]);
    const way = new THREE.Vector3(normal[i * 3], up * (1 - LESS_UP * share), normal[i * 3 + 2]).normalize();
    way.toArray(ways, i * 3);
  }
  return ways;
}

/** Fewer triangles for something at a level, that's off by up to so many metres. */
interface Ready {
  made(off: number): Uint32Array;
  write(level: number, index: Uint32Array): void;
}
/** `hides` says what's never seen, and `under` what isn't with each of the things worn over it. Of all pieces, only `kept` corners count. */
function ready(
  name: string,
  parts: any[],
  hides: Hides,
  under: Record<string, Hides> = {},
  kept?: Set<number>,
  covers: Field[] = [],
): Ready {
  const shape = joinParts(parts, 0);
  const numbers = (key: string) => shape.getAttribute(key).array;
  const [piece, fold, position, joints, weights] = ['piece', 'fold', 'position', 'skinIndex', 'skinWeight'].map(
    numbers,
  );
  const all = position.length / 3;
  const hidden = (by: Hides, level = 0) =>
    Array.from({ length: all }, (_, i) =>
      by(
        [position[i * 3], position[i * 3 + 1], position[i * 3 + 2]],
        piece[i],
        joints[i * 4] !== joints[0] || weights[i * 4] < 0.99,
        level,
      ),
    );
  const never = hidden(hides);
  const facing = name.endsWith('-body') ? calmed(piece, position, numbers('normal')) : numbers('normal');
  const seen = seenOf(shape.index.array, (i: number) => never[i]!).filter(
    (corner: number) => !kept || kept.has(corner),
  );
  // One after the other: both arms are in the same place before they're bound to their joints
  let from = 0;
  /** How round it is at each corner, for those that are drawn. */
  const rounds = new Map<number, number>();
  const roundThere = (corner: number) => {
    let known = rounds.get(corner);
    if (known === undefined) {
      const part = each.findLast(({ first }) => first <= corner)!;
      known = part.roundAt(corner - part.first);
      rounds.set(corner, known);
    }
    return known;
  };
  const each = parts.map((part) => {
    const alone = joinParts([part], 0);
    const first = from;
    from += alone.getAttribute('position').count;
    const [spots, ways] = [alone.getAttribute('position').array, alone.getAttribute('normal').array];
    const roundAt = roundOf(spots, ways);
    return {
      alone,
      first,
      roundAt,
      seen: seen.filter((corner: number) => corner >= first && corner < from).map((corner: number) => corner - first),
    };
  });
  // The last number of its own is only for fabric, from 0 to 4: which piece it is and how much of a fold it's in go along
  const own = Float32Array.from(numbers('own'));
  const close = CLOSE_HATS.includes(name.split('-').slice(0, 2).join('-'));
  const isBack = name.startsWith('back-');
  const called = isBack || /^(clothes|tail)-/.test(name) ? name.split('-')[1]! : '';
  const cloth = SAME_AS[called] ?? called;
  const isAround = name.startsWith('clothes-') || name.endsWith('-body');
  const looser = name.startsWith('clothes-') ? LOOSER[cloth] : undefined;
  const hanging = cloth ? HANGS[cloth] : undefined;
  const downThere = (corner: number) => {
    if (!hanging || ARMS.includes(joints[corner * 4])) return 0;
    const [from, to] = hanging;
    return Math.min(1, Math.max(0, (from - position[corner * 3 + 1]!) / (from - to)));
  };
  for (let k = 0; k < all; k++) {
    const number = (isBack ? BACK : name.startsWith('face-') ? FACE : close ? CLOSE_HAT : piece[k]) * 8;
    const folded = fold[k] * 0.9;
    own[k * 4 + 3]! +=
      number + (number >= ROUGH_FROM && fold[k] < WHOLE_FOLD ? Math.floor(folded / ROUGH_BY) * ROUGH_BY : folded);
  }
  if (hanging && name.startsWith('clothes-') && called === cloth) {
    // How far ahead its front is at both ends, and how far out its sides are: further out than most corners there, which are
    // also of what's inside of it, but not as far as buttons
    const [from, to] = hanging;
    around[name.split('-')[1]!] = [
      [2, 0],
      [0, 2],
    ].flatMap(([out, aside]) =>
      [from, to + ABOVE_HEM].map((y) => {
        const there = Array.from({ length: all }, (_, k) => k)
          .filter(
            (k) =>
              !ARMS.includes(joints[k * 4]) &&
              Math.abs(position[k * 3 + aside!]!) < 0.04 &&
              position[k * 3 + out!]! > 0.05 &&
              Math.abs(position[k * 3 + 1]! - y) < 0.02,
          )
          .map((k) => position[k * 3 + out!]!)
          .sort((a, b) => a - b);
        return there[Math.floor(there.length * 0.8)] ?? 0;
      }),
    );
  }
  const made = (off: number) =>
    Uint32Array.from(
      each.flatMap(({ alone, first, seen }) =>
        Array.from(
          slim(
            alone,
            seen,
            off,
            hanging && ((corner) => downThere(corner + first)),
            alone.getAttribute('piece').array[0] === 0 ? covers : [],
            isAround && off >= LEVELS[1]! ? aroundTail : undefined,
          ),
          (corner) => corner + first,
        ),
      ),
    );
  const write = (i: number, few: Uint32Array) => {
    const index = inStrips(few);
    // The front of a triangle is on the other side there
    for (let k = 0; k < index.length; k += 3) [index[k + 1], index[k + 2]] = [index[k + 2]!, index[k + 1]!];
    if (i === 0) triangles += index.length / 3;
    const covered = Object.entries(under).map(([by, hide]) => [by, hidden(hide, i)] as const);
    // Corners are in groups by what they're covered by, for each look to get only those it needs
    const versions = covered.map(([, hides]) => seenOf(index, (corner: number) => hides[corner]!));
    const groups = new Uint32Array(all);
    versions.forEach((version, bit) => {
      for (const corner of version) groups[corner]! |= 1 << bit;
    });
    const used = [...new Set(index)].sort((a, b) => groups[a]! - groups[b]!);
    const place = (version: ArrayLike<number>, corners: number[]) => {
      const at = new Int32Array(all);
      corners.forEach((corner, k) => (at[corner] = k));
      return Int32Array.from(version, (corner) => at[corner]!);
    };
    const pick = (from: ArrayLike<number>, size: number) =>
      Float32Array.from(
        { length: used.length * size },
        (_, k) => from[used[Math.floor(k / size)]! * size + (k % size)]!,
      );
    meshes[`${name}-${i}`] = {
      position: pack.add(
        pick(
          looser?.[i]
            ? Float32Array.from(position, (at: number, k: number) => at + numbers('normal')[k] * looser[i]!)
            : position,
          3,
        ),
      ),
      normal: pack.add(pick(facing, 3)),
      own: pack.add(pick(own, 4)),
      round: pack.add(
        Uint8Array.from(
          used.flatMap((corner) => [
            (roundThere(corner) / ROUNDEST) * 255,
            isKnitted(name, own[corner * 4 + 3]!)
              ? Math.min(1, Math.max(0, 1 + (numbers('normal')[corner * 3 + 1]! + LOWER_EDGE) / SOFT_EDGE)) * 255
              : inWool(name, position, corner) * 255,
            (name.startsWith('tail-') ? RIMS_NEARER : STRIPS_NEARER[i]!) * 255,
            downThere(corner) * 255,
          ]),
          Math.round,
        ),
      ),
      joints: pack.add(Int32Array.from(pick(joints, 4))),
      weights: pack.add(pick(weights, 4)),
      index: pack.add(place(index, used)),
      under: Object.fromEntries(
        versions.map((version, bit) => {
          const corners = used.filter((corner) => groups[corner]! & (1 << bit));
          // From where to where they are, as pairs
          const runs: number[] = [];
          used.forEach((corner, k) => {
            if (!(groups[corner]! & (1 << bit))) return;
            if (runs.at(-1) === k) runs[runs.length - 1] = k + 1;
            else runs.push(k, k + 1);
          });
          return [covered[bit]![0], { index: pack.add(place(version, corners)), corners: runs }];
        }),
      ),
    };
  };
  return { made, write };
}

const mostOf = (name: string, level: number) =>
  name
    .split('-')
    .map((part) => MOST[part])
    .find((one) => one)?.[level] ?? Infinity;
const perLevel = (levels: Levels) => Object.entries(levels).map(([level, error]) => [Number(level), error] as const);
async function save(
  name: string,
  parts: any[],
  hides: Hides = () => false,
  under: Record<string, Hides> = {},
  levels = LEVELS,
  covers: Field[] = [],
) {
  const { made, write } = ready(name, parts, hides, under, undefined, covers);
  for (const [level, error] of perLevel(levels)) {
    let off = error;
    let index = made(off);
    while (index.length / 3 > mostOf(name, level)) index = made((off *= COARSER));
    if (off > error)
      console.log(
        `${name}-${level} is off by up to ${(off * 1000).toFixed(1)} mm instead of ${error * 1000} to have ${index.length / 3} triangles`,
      );
    write(level, index);
  }
}

/** Which pieces something is made of that aren't joined to each other, by all of its numbers, and the corners of each. */
function loosePieces(parts: any[]) {
  const shape = joinParts(parts, 0);
  const all = ['position', 'normal', 'own', 'piece', 'fold'].map((name) => shape.getAttribute(name));
  const [{ array: spots, count }] = all as [{ array: Float32Array; count: number }];
  const up = Int32Array.from({ length: count }, (_, i) => i);
  const top = (i: number): number => {
    while (up[i] !== i) i = up[i] = up[up[i]!]!;
    return i;
  };
  // Corners in the same place are the same one, whatever color they have
  const places = new Map<string, number>();
  for (let i = 0; i < count; i++) {
    const place = `${spots[i * 3]} ${spots[i * 3 + 1]} ${spots[i * 3 + 2]}`;
    const known = places.get(place);
    if (known === undefined) places.set(place, i);
    else up[top(i)] = top(known);
  }
  const { array: index } = shape.index;
  for (let k = 0; k < index.length; k += 3) for (const by of [1, 2]) up[top(index[k + by]!)] = top(index[k]!);
  const pieces = new Map<number, number[]>();
  for (let i = 0; i < count; i++) pieces.set(top(i), [...(pieces.get(top(i)) ?? []), i]);
  return new Map(
    [...pieces.values()].map((corners) => {
      const hash = new Bun.CryptoHasher('md5');
      for (const { array, itemSize } of all as any[])
        hash.update(
          Float32Array.from(
            corners.flatMap((corner) =>
              Array.from({ length: itemSize }, (_, k) => array[corner * itemSize + k] as number),
            ),
          ),
        );
      return [hash.digest('hex'), corners] as const;
    }),
  );
}

/** One of several shapes of the same thing. */
interface Version {
  parts: any[];
  hides: Hides;
}
/**
 * Saves shapes that have a lot in common, each piece only once: which files each of them is made of. `named` says what those files are
 * called that some of them share, by their names.
 */
function saveShared(
  versions: Record<string, Version>,
  levels: Levels,
  named: (sharedBy: string[]) => string | undefined,
) {
  const pieces = Object.entries(versions).map(([name, { parts }]) => [name, loosePieces(parts)] as const);
  const sharedBy = new Map<string, string[]>();
  for (const [name, own] of pieces)
    for (const piece of own.keys()) sharedBy.set(piece, [...(sharedBy.get(piece) ?? []), name]);
  const files = new Map<string, { names: string[]; kept: Set<number> }>();
  for (const [piece, names] of sharedBy) {
    const key = names.join();
    if (!files.has(key)) files.set(key, { names, kept: new Set() });
    for (const corner of pieces.find(([name]) => name === names[0])![1].get(piece)!) files.get(key)!.kept.add(corner);
  }
  const [first] = Object.keys(versions) as [string];
  const all = [...files.values()].map(({ names, kept }, i) => {
    const name = named(names) ?? `${first}-with-${i}`;
    // What only some of them hide is seen on the others
    const hides: Hides = (...of) => names.every((one) => versions[one]!.hides(...of));
    return { name, names, ...ready(name, versions[names[0]!]!.parts, hides, {}, kept) };
  });
  const made: Record<string, Record<number, string[]>> = Object.fromEntries(
    Object.keys(versions).map((name) => [name, {}]),
  );
  for (const [level, error] of perLevel(levels)) {
    const each = all.map((file) => ({ ...file, off: error, index: file.made(error) }));
    for (const name of Object.keys(versions)) {
      const own = each.filter(({ names }) => names.includes(name));
      while (own.reduce((sum, { index }) => sum + index.length / 3, 0) > mostOf(name, level)) {
        const largest = own.reduce((a, b) => (b.index.length > a.index.length ? b : a));
        largest.index = largest.made((largest.off *= COARSER));
      }
      made[name]![level] = own.filter(({ index }) => index.length).map((file) => file.name);
    }
    for (const { name, off, index, write } of each) {
      if (off > error)
        console.log(
          `${name}-${level} is off by up to ${(off * 1000).toFixed(1)} mm instead of ${error * 1000} to have ${index.length / 3} triangles`,
        );
      if (index.length) write(level, index);
    }
  }
  return made;
}

const plain = { ...randomLook(createRandom(1)), hat: 'none', glasses: 'none', clothes: 'none', neck: 'none' };
const species: Record<string, unknown> = {};
let any: any;
const deep =
  (field: Field, by = DEEP): Hides =>
  (spot) =>
    field(...spot) < -by;
/** What no cloth lets out: fur has to be almost as deep in there as cloth is thick. */
const underClothes = Object.fromEntries(
  CLOTHES.filter((kind: string) => kind !== 'none').map((kind: string) => {
    const { body, arm } = wardrobe.coveredBy(kind) as { body: Field; arm?: Field };
    return [
      kind,
      (([x, y, z], piece, isLoose, level) => {
        if (piece === 1) return arm !== undefined && arm(x, y, z) < -DEEP_AT[level]!;
        // A tail comes out of it, and moves there
        return body(x, y, z) < -DEEP_AT[level]! && (z > HOLES || !isLoose);
      }) satisfies Hides,
    ];
  }),
);
/** How far outside of each of the clothes something is, but only where tails come out: rough shapes would come out next to them, too. */
const tailHoles = CLOTHES.filter((kind: string) => kind !== 'none').map((kind: string): Field => {
  const { body } = wardrobe.coveredBy(kind) as { body: Field };
  return (x, y, z) => (z > HOLES ? 0 : body(x, y, z));
});
/** The skull under a hat, but not the ears, which move. */
const underHats = Object.fromEntries(
  HATS.filter((hat: string) => shapes.isCovered(hat)).map((hat: string) => {
    const field = wardrobe.headWith(hat, 'cat') as Field;
    return [hat, ((spot, _, isLoose) => !isLoose && field(...spot) < -DEEP) satisfies Hides];
  }),
);
/**
 * The colored parts of ears have edges that go around them, and few triangles would make corners of those. So they're a picture for
 * each species, of how far each spot is from them as seen from the front. Corners only know the rest: how far they are from where
 * it starts, going back, or from the head for ears on its side. For those that's all there is to the color of an ear itself.
 */
const EARS = { width: 96, height: 160, across: 0.6, low: -0.3, high: 0.7, far: 0.04 };
/** Out there, only the depth is left to matter. */
const FAR_OUT = 2;
const earMap = new Uint8Array(EARS.width * EARS.height * 2 * SPECIES.length);
SPECIES.forEach((kind: string, layer: number) => {
  const { inside, colored, aside } = shapes.HEADS[kind];
  for (let row = 0; row < EARS.height; row++) {
    for (let column = 0; column < EARS.width; column++) {
      const x = ((column + 0.5) / EARS.width) * EARS.across;
      const y = EARS.high - ((row + 0.5) / EARS.height) * (EARS.high - EARS.low);
      const at = ((layer * EARS.height + row) * EARS.width + column) * 2;
      [inside(x, y, 0), aside ? -1 : colored(x, y, 0)].forEach((far, i) => {
        earMap[at + i] = Math.round((Math.min(1, Math.max(-1, far / EARS.far)) * 0.5 + 0.5) * 255);
      });
    }
  }
});
/** A head whose corners know what the picture doesn't. */
function withoutMap(part: any, kind: string) {
  const { front, colored, aside } = shapes.HEADS[kind];
  const shape = part.shape.clone();
  const [position, zones] = [shape.getAttribute('position'), shape.getAttribute('zones')];
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    const off = aside ? 0.026 - shapes.SKULL(x, y, z) : -1;
    zones.setX(i, Math.max(front - z, off));
    if (!aside) zones.setY(i, colored(FAR_OUT, FAR_OUT, z));
  }
  return { ...part, shape };
}
for (const kind of SPECIES) {
  for (const covered of [false, true]) {
    const cat = new Cat({ ...plain, species: kind, hat: covered ? 'beanie' : 'none' });
    any = cat;
    const parts = cat.parts(cat.wears);
    await save(
      `${kind}-${covered ? 'covered' : 'bare'}`,
      parts.filter(({ piece }: any) => piece === 'head').map((part: any) => withoutMap(part, kind)),
      undefined,
      covered ? underHats : {},
    );
    if (covered) continue;
    await save(
      `${kind}-body`,
      parts
        .filter(({ piece }: any) => piece === 'body' || piece === 'arm')
        .map((part: any) => (part.piece === 'arm' ? withRings(part) : part)),
      undefined,
      underClothes,
      LEVELS,
      tailHoles,
    );
    const { skeleton } = cat.whole;
    const { bones } = skeleton;
    species[kind] = {
      parents: bones.map((bone: any) => {
        for (let up = bone.parent; up; up = up.parent) if (bones.includes(up)) return bones.indexOf(up);
        return -1;
      }),
      rests: skeleton.boneInverses.map((rest: any) => rest.toArray()),
      ears: shapes.earsOf(kind),
      aside: shapes.earsAside(kind),
      tail: (({ line, end, light, kind: own }: any) => ({
        short: !line,
        end,
        light: light ?? null,
        kind: own ?? 'plain',
      }))(shapes.tailOf(kind)),
    };
  }
}
const dressed = (look: object, ...pieces: string[]) =>
  any.parts({ ...plain, species: 'cat', ...look }).filter(({ piece }: any) => pieces.includes(piece));
/** How far down the line around a tail goes at most, in metres: not onto cuffs, nor over a hem. And which clothes go down to where legs move them. */
const CUFFS: Record<string, number> = {
  overalls: 0.14,
  raincoat: 0.127,
  pyjamas: 0.14,
  dragon: 0.1,
  robe: 0.105,
  coat: 0.155,
  pinafore: 0.225,
};
const LONG = Object.keys(CUFFS);
/** A skirt or a loose shirt lies on a big tail, which has only a bit of a line above it then: none is better, up to so many metres. */
const SHORTEST_RIMS: Record<string, number> = { pinafore: 0.3, pyjamas: 0.14 };
/** Straps and sashes have fewer corners from further away, and are thicker for rough cloth not to come through them. */
const BY_LEVEL = ['robe', 'coat', 'pinafore'];
async function saveEach(name: string, parts: () => any[], hides: Hides, levels: Levels) {
  for (const [level, error] of perLevel(levels)) {
    Reflect.set(globalThis, 'draftLevel', level);
    await save(name, parts(), hides, {}, { [level]: error });
  }
  Reflect.set(globalThis, 'draftLevel', 0);
}
/** Which animal has a line around its tail in which clothes. */
const rims: string[] = [];
const fur = Object.fromEntries(
  SPECIES.map((kind: string) => [
    kind,
    new Cat({ ...plain, species: kind }).parts({ ...plain, species: kind }).find(({ piece }: any) => piece === 'body')
      .shape,
  ]),
);
for (const kind of CLOTHES) {
  if (kind === 'none') continue;
  // Clothes are solid shapes, with a body and arms in them, and what's sewn on goes on below them
  const { body, arm } = wardrobe.coveredBy(kind) as { body: Field; arm?: Field };
  const hides: Hides = (spot, piece) =>
    (piece === 7 ? shapes.ARM : shapes.BODY)(...spot) < -DEEP || (piece === 7 ? arm! : body)(...spot) < -SEWN_IN;
  const worn = () =>
    dressed({ clothes: kind }, 'clothes', 'sleeve').map((part: any) =>
      part.piece === 'sleeve' ? withRings(part) : part,
    );
  if (BY_LEVEL.includes(kind)) await saveEach(`clothes-${kind}`, worn, hides, LEVELS_OF_CLOTHES);
  else await save(`clothes-${kind}`, worn(), hides, {}, LEVELS_OF_CLOTHES);
  const tied = () =>
    worn().map((part: any) =>
      part.piece === 'clothes' ? { ...part, shape: wardrobe.garmentShape(kind, true) } : part,
    );
  for (const other of new Set<string>(Object.values(wardrobe.BELOW_NECKWEAR[kind] ?? {})))
    await saveEach(`clothes-${other}`, tied, hides, LEVELS_OF_CLOTHES);
  const [cloth] = dressed({ clothes: kind }, 'clothes');
  for (const animal of SPECIES) {
    const shape = tailRim(
      THREE,
      cloth.shape,
      fur[animal],
      wardrobe.TAIL_OUT[kind],
      CUFFS[kind] ?? 0,
      LONG.includes(kind),
      shapes.tailOf(animal).line ? SHORTEST_RIMS[kind] : undefined,
    );
    if (!shape) continue;
    rims.push(`${kind}-${animal}`);
    await save(
      `tail-${kind}-${animal}`,
      [{ ...cloth, shape: dyed(thinLine(shape, 1), 'own', INK) }],
      undefined,
      {},
      LEVELS_OF_RIMS,
    );
  }
}
/** What's worn on the back is on the same joints as clothes. */
const [clothed] = dressed({ clothes: 'shirt' }, 'clothes');
for (const kind of BACKS)
  if (kind !== 'none')
    await saveEach(
      `back-${kind}`,
      () => [{ ...clothed, shape: wardrobe.backShape(kind) }],
      () => false,
      LEVELS_OF_CLOTHES,
    );
/** What the shape of a hat is called that fits an animal. */
const hatFile = (hat: string, kind: string) => {
  const fit = shapes.fitOf(hat, kind);
  return fit === 'usual' ? hat : `${hat}-${fit}`;
};
/** All of them, each with an animal that it fits. */
const hatFiles = HATS.flatMap((hat: string) =>
  [...new Map(SPECIES.map((kind: string) => [hatFile(hat, kind), kind]).reverse())].map(([name, kind]) => [
    hat,
    kind,
    name,
  ]),
);
/** Which files hats are made of, by what their shape is called and by level. */
const hatPieces: Record<string, Record<number, string[]>> = {};
for (const hat of HATS) {
  if (hat === 'none') continue;
  const own = hatFiles.filter(([kind]: string[]) => kind === hat) as [string, string, string][];
  const versions = own.map(([, on, name]) => ({
    on,
    name: `hat-${name}`,
    parts: dressed({ hat, species: on }, 'hat'),
    // Many small things can't be joined with fewer triangles, so there are others for further away
    simpler: wardrobe.simplerHat(hat, on),
    hides: deep(
      shapes.isOpen(hat) ? (shapes.hasWool(on) ? shapes.WOOLLY_SKULL : shapes.SKULL) : wardrobe.headWith(hat, on),
    ),
  }));
  const some = (levels: Levels, shapeOf?: (version: (typeof versions)[number]) => unknown) => {
    const named = (names: string[]) =>
      names.length === versions.length
        ? `hat-${hat}`
        : names.length > 1
          ? undefined
          : names[0] === `hat-${hat}`
            ? `hat-${hat}-usual`
            : names[0];
    const made = saveShared(
      Object.fromEntries(
        versions.map((version) => [
          version.name,
          {
            hides: version.hides,
            parts: shapeOf ? version.parts.map((part: any) => ({ ...part, shape: shapeOf(version) })) : version.parts,
          },
        ]),
      ),
      levels,
      named,
    );
    for (const { name } of versions) hatPieces[name] = { ...hatPieces[name], ...made[name] };
  };
  const { 0: near, ...further } = LEVELS_OF_SMALL;
  if (hat in MADE_BY_LEVEL) {
    for (const [level, error] of perLevel(MADE_BY_LEVEL[hat]!)) {
      makeFor(level);
      some({ [level]: error }, ({ on }) => wardrobe.freshHat(hat, on));
    }
    makeFor(0);
  } else if (versions[0]!.simpler) {
    some({ 0: near! });
    some(further, ({ simpler }) => simpler);
  } else some(LEVELS);
}
for (const kind of NECKWEAR)
  if (kind !== 'none')
    await save(
      `neck-${kind}`,
      dressed({ neck: kind }, 'neckwear', 'bell'),
      (spot, piece) => piece === 3 && shapes.BODY(...spot) < -DEEP,
    );
/** What glasses are called that fit an animal. */
const glassesFile = (kind: string, species: string) => `glasses-${kind}-${glassesFit(species)}`;
const worn = GLASSES.filter((kind: string) => kind !== 'none') as string[];
const glassesPieces = saveShared(
  Object.fromEntries(
    worn.flatMap((kind) =>
      SPECIES.map((species: string) => [glassesFile(kind, species), species] as const).map(
        ([name, species]: readonly [string, string]) => [
          name,
          { parts: dressed({ glasses: kind, species }, 'glasses'), hides: deep(shapes.SKULL, 0.004) },
        ],
      ),
    ),
  ),
  LEVELS_OF_GLASSES,
  // Lenses are the same on everyone, and arms on all glasses
  (names) => {
    const [kinds, fits] = [1, 2].map((part) => new Set(names.map((name) => name.split('-')[part]!))) as [
      Set<string>,
      Set<string>,
    ];
    if (kinds.size === 1 && fits.size > 1) return `glasses-${[...kinds][0]}`;
    return kinds.size === worn.length && fits.size === 1 ? `glasses-arms-${[...fits][0]}` : undefined;
  },
);
const glasses = Object.fromEntries(
  worn.map((kind) => [
    kind,
    Object.fromEntries(SPECIES.map((species: string) => [species, glassesPieces[glassesFile(kind, species)]])),
  ]),
);

// ---- What's worn on faces: made for each animal, on its real head
/** Which files each of them is made of, by the animal and the level. */
const faces: Record<string, Record<string, Record<number, string[]>>> = {};
for (const [kind, make] of Object.entries(faceShapes) as [string, (species: string) => unknown[]][]) {
  if (!FACES.includes(kind)) throw new Error(`Nobody can wear ${kind}`);
  // It goes along with a head as glasses do
  const [part] = dressed({ glasses: worn[0] }, 'glasses');
  faces[kind] = Object.fromEntries(SPECIES.map((animal: string) => [animal, {}]));
  for (const [level, error] of perLevel(LEVELS_OF_THIN)) {
    makeFor(level);
    const versions = SPECIES.map((animal: string) => [
      `face-${kind}-${animal}`,
      { parts: [{ ...part, shape: mergeGeometries(make(animal)) }], hides: () => false },
    ]);
    const files = saveShared(Object.fromEntries(versions), { [level]: error }, (names) =>
      names.length === 1 ? names[0] : undefined,
    );
    for (const animal of SPECIES) Object.assign(faces[kind]![animal]!, files[`face-${kind}-${animal}`]);
  }
  makeFor(0);
}
// ----

/** The corners that can be the lowest one of a part, whichever way it's turned: enough to be right within a millimetre. */
const WAYS = Array.from({ length: 160 }, (_, i) => {
  const y = 1 - ((i + 0.5) / 160) * 2;
  const around = Math.sqrt(1 - y * y);
  return [Math.cos(i * 2.39996) * around, y, Math.sin(i * 2.39996) * around] as const;
});
const outermost = (spots: { x: number; y: number; z: number }[]) => {
  const all = new Set(
    WAYS.map(([x, y, z]) => {
      const far = (spot: { x: number; y: number; z: number }) => spot.x * x + spot.y * y + spot.z * z;
      return spots.reduce((best, spot) => (far(spot) > far(best) ? spot : best));
    }),
  );
  return [...all].map(({ x, y, z }) => [x, y, z]);
};
const touching = Object.fromEntries(
  Object.entries(shapes.catShapes.touching).map(([name, spots]) => [name, outermost(spots as any)]),
);
console.log(
  Object.entries(touching)
    .map(([name, spots]) => `${name} ${spots.length} of ${(shapes.catShapes.touching as any)[name].length}`)
    .join(', '),
);
const hats = Object.fromEntries(
  HATS.map((hat: string) => [
    hat,
    {
      edge: wardrobe.hatEdge(hat),
      covers: shapes.isCovered(hat),
      open: shapes.isOpen(hat),
      files: Object.fromEntries(SPECIES.map((kind: string) => [kind, hatFile(hat, kind)])),
      pieces:
        hat === 'none'
          ? {}
          : Object.fromEntries(SPECIES.map((kind: string) => [kind, hatPieces[`hat-${hatFile(hat, kind)}`]])),
      taller: Object.fromEntries(SPECIES.map((kind: string) => [kind, shapes.tallerWith(kind, hat)])),
      ears: Object.fromEntries(
        SPECIES.map((kind: string) => [kind, wardrobe.earRoom(hat, kind)]).filter(
          ([, { size, down }]: any) => size !== 1 || down !== 0,
        ),
      ),
    },
  ]),
);
/** How far a head reaches with each hat, in the directions of the table in game/characters/ways.gd. */
const CELLS = 32;
const cellWay = (i: number) => {
  let [x, y] = [((i % CELLS) / (CELLS - 1)) * 2 - 1, (Math.floor(i / CELLS) / (CELLS - 1)) * 2 - 1];
  const up = 1 - Math.abs(x) - Math.abs(y);
  if (up < 0) [x, y] = [(1 - Math.abs(y)) * (x < 0 ? -1 : 1), (1 - Math.abs(x)) * (y < 0 ? -1 : 1)];
  return new THREE.Vector3(x, up, y).normalize();
};
const crowns = Object.fromEntries(
  hatFiles.map(([hat, on, name]: string[]) => {
    const field = wardrobe.headWith(hat, on);
    return [name, Array.from({ length: CELLS * CELLS }, (_, i) => shapes.onHead(cellWay(i), field).length())];
  }),
);
/** How far what's on a face goes out of a head in those directions, for paws not to go into it: the furthest around each of them, as tubes are thin. */
const BESIDE = [
  [0, 0, 0],
  [0.05, 0, 0],
  [-0.05, 0, 0],
  [0, 0.05, 0],
  [0, -0.05, 0],
  [0, 0, 0.05],
  [0, 0, -0.05],
] as const;
const FROM_OUTSIDE = 0.8;
makeFor(2);
const outOfFaces = Object.fromEntries(
  Object.entries(faceShapes).map(([kind, make]) => {
    const shape = new THREE.Mesh(mergeGeometries((make as any)('cat')), new THREE.MeshBasicMaterial());
    const head = shapes.groundOf('cat');
    return [
      kind,
      Array.from({ length: CELLS * CELLS }, (_, i) =>
        Math.max(
          0,
          ...BESIDE.map(([x, y, z]) => {
            const way = cellWay(i)
              .add(new THREE.Vector3(x, y, z))
              .normalize();
            const [hit] = new THREE.Raycaster(
              way.clone().multiplyScalar(FROM_OUTSIDE),
              way.clone().negate(),
              0,
              FROM_OUTSIDE,
            ).intersectObject(shape);
            return hit ? FROM_OUTSIDE - hit.distance - shapes.onHead(way, head).length() : 0;
          }),
        ),
      ),
    ];
  }),
);
makeFor(0);
await pack.save('characters.bin', {
  meshes,
  ears: { ...EARS, map: pack.add(earMap) },
  species,
  hats,
  glasses,
  faces,
  outOfFaces,
  crowns,
  touching,
  thickness: wardrobe.THICKNESS,
  tailOut: wardrobe.TAIL_OUT,
  hangs: Object.fromEntries(
    Object.entries(HANGS).map(([kind, [from, , moves]]) => [
      kind,
      { moves, from, around: around[kind] ?? [0, 0, 0, 0] },
    ]),
  ),
  besideArm: wardrobe.BESIDE_ARM,
  backOut: wardrobe.BACK_OUT,
  neckOut: wardrobe.NECK_OUT,
  belowNeckwear: wardrobe.BELOW_NECKWEAR,
  rims,
  soles: shapes.SOLES,
  sculpted: shapes.JOINTS,
  tail: shapes.TAIL,
});
console.log(Object.keys(meshes).length, 'meshes,', triangles, 'triangles in the finest ones');
process.exit();
