import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

/** Two spots closer than this are the same one, in metres. */
const SAME = 1e-5;
/** How long an edge can be near a bite before it's divided, for the marks of teeth to be round, in metres. */
const FINE = 0.007;
/** How wide the mark of a tooth is and how deep, in metres, and how many there are at least and at most. */
const TOOTH = { wide: 0.055, deep: 0.013, least: 4, most: 7 };
/** How much deeper one side of a bite is than the other. */
const SLANT = 0.15;

/** Where a bite ends. */
export interface BiteEdge {
  /** How far along z something still goes, at every spot across it. */
  at: (x: number, y: number) => number;
  /** Between which of those all of the edge is. */
  from: number;
  to: number;
}

/** The edge that teeth leave in something so thick, at most `at` along z. Every bite, by its `turn`, is a bit different. */
export function toothMarks(at: number, radius: number, turn: number): BiteEdge {
  const teeth = THREE.MathUtils.clamp(Math.round((2 * Math.PI * radius) / TOOTH.wide), TOOTH.least, TOOTH.most);
  const [slantX, slantY] = [Math.cos(turn * 2.4) * SLANT, Math.sin(turn * 2.4) * SLANT];
  const most = at - SLANT * radius;
  const edge = (x: number, y: number) => {
    const mark = Math.abs(Math.sin((Math.atan2(y, x) * teeth) / 2 + turn));
    const out = Math.min(1, Math.hypot(x, y) / radius);
    return most - TOOTH.deep * mark * out * out + slantX * x + slantY * y;
  };
  return { at: edge, from: most - SLANT * radius - TOOTH.deep, to: at };
}

/** What the way that the line goes is called among everything that's known about a corner. */
const LINE = 'line';
const OWN = ['position', LINE];
const AHEAD = new THREE.Vector3(0, 0, 1);
/** A corner of a triangle: its spot first, then the way of its line, then everything else that's known about it. */
type Corner = number[];
type Triangle = [Corner, Corner, Corner];

const axis = (corner: Corner | undefined, i: number) => corner?.[i] ?? 0;
const between = (a: Corner, b: Corner, part: number): Corner =>
  a.map((value, i) => value + (axis(b, i) - value) * part);
const apart = (a: Corner, b: Corner) =>
  Math.hypot(axis(a, 0) - axis(b, 0), axis(a, 1) - axis(b, 1), axis(a, 2) - axis(b, 2));
const nameOf = (corner: Corner) => `${axis(corner, 0)},${axis(corner, 1)},${axis(corner, 2)}`;

/** Divides a triangle until none of its edges that `matter` is longer than that. Neighbors divide a shared edge alike. */
function divide(triangle: Triangle, longest: number, matters: (a: Corner, b: Corner) => boolean, into: Triangle[]) {
  let [most, at] = [longest, -1];
  for (let i = 0; i < 3; i++) {
    const [a, b] = [triangle[i], triangle[(i + 1) % 3]];
    if (!a || !b) continue;
    const long = apart(a, b);
    if (long > most && matters(a, b)) [most, at] = [long, i];
  }
  const [a, b, c] = [triangle[at], triangle[(at + 1) % 3], triangle[(at + 2) % 3]];
  if (!a || !b || !c) {
    into.push(triangle);
    return;
  }
  // The very same numbers from either side
  const middle = a.map((value, i) => (value + axis(b, i)) / 2);
  divide([a, middle, c], longest, matters, into);
  divide([middle, b, c], longest, matters, into);
}

/** Puts the edges of the cut one behind the other, all the way around each part that was cut through. */
function rings(edges: [Corner, Corner][]) {
  const next = new Map(edges.map((edge) => [nameOf(edge[0]), edge]));
  const all: Corner[][] = [];
  while (next.size) {
    const ring: Corner[] = [];
    let [name] = next.keys();
    for (let edge = next.get(name ?? ''); edge; edge = next.get(name)) {
      next.delete(name ?? '');
      ring.push(edge[0]);
      name = nameOf(edge[1]);
    }
    if (ring.length > 2) all.push(ring);
  }
  return all;
}

/** Tells every corner of a shape which way the line around it, of the same shape with shared corners, goes from there. */
export function withLine(geometry: THREE.BufferGeometry, line: THREE.BufferGeometry) {
  const { index } = geometry;
  const normal = line.getAttribute('normal');
  const ways = new Float32Array(geometry.getAttribute('position').count * 3);
  for (let i = 0; i < (index?.count ?? ways.length / 3); i++) {
    const from = line.index?.getX(i) ?? i;
    ways.set([normal.getX(from), normal.getY(from), normal.getZ(from)], (index?.getX(i) ?? i) * 3);
  }
  return geometry.setAttribute(LINE, new THREE.BufferAttribute(ways, 3));
}

/**
 * Bites off whatever is past an edge of something `withLine`. Returns what's left of the outside, open at that end, the
 * `inside` that shows there, and what to draw the line around both with.
 */
export function bite(geometry: THREE.BufferGeometry, edge: BiteEdge) {
  const names = ['position', LINE, ...Object.keys(geometry.attributes).filter((name) => !OWN.includes(name))];
  const attributes = names.map((name) => geometry.getAttribute(name));
  const { index } = geometry;
  const corner = (from: number): Corner =>
    attributes.flatMap((attribute, which) =>
      Array.from({ length: attribute.itemSize }, (_, part) => {
        const value = attribute.getComponent(from, part);
        // The same spot in two triangles has to be the very same numbers. Adding 0 leaves no negative one.
        return which ? value : Math.round(value / SAME) * SAME + 0;
      }),
    );
  const past = (at: Corner) => axis(at, 2) - edge.at(axis(at, 0), axis(at, 1));
  // No part of an edge may be near when all of it isn't, or dividing thin triangles would never end
  const near = (a: Corner, b: Corner) =>
    Math.min(axis(a, 2), axis(b, 2)) < edge.to && Math.max(axis(a, 2), axis(b, 2)) > edge.from;
  /** Where an edge is cut, whichever way around it's asked for. */
  const cut = (a: Corner, b: Corner) => {
    const [from, to] = nameOf(a) < nameOf(b) ? [a, b] : [b, a];
    const [start, end] = [past(from), past(to)];
    return between(from, to, start / (start - end));
  };

  /** What stays the way it is, by its number, and what is made anew. */
  const whole: number[] = [];
  const kept: Corner[] = [];
  const edges: [Corner, Corner][] = [];
  const count = index ? index.count : (attributes[0]?.count ?? 0);
  const pieces: Triangle[] = [];
  const spots = geometry.getAttribute('position');
  for (let i = 0; i < count; i += 3) {
    const [a, b, c] = index ? [index.getX(i), index.getX(i + 1), index.getX(i + 2)] : [i, i + 1, i + 2];
    const [first, second, third] = [spots.getZ(a), spots.getZ(b), spots.getZ(c)];
    if (Math.max(first, second, third) < edge.from - SAME) whole.push(a, b, c);
    else if (Math.min(first, second, third) < edge.to + SAME) {
      divide([corner(a), corner(b), corner(c)], FINE, near, pieces);
    }
  }
  for (const piece of pieces) {
    const stays = piece.map((at) => past(at) < 0);
    const staying = stays.filter(Boolean).length;
    if (staying === 3) kept.push(...piece);
    if (staying === 0 || staying === 3) continue;
    // Turned so that the one that's alone on its side comes first
    const alone = stays.indexOf(staying === 1);
    const [a, b, c] = [piece[alone], piece[(alone + 1) % 3], piece[(alone + 2) % 3]];
    if (!a || !b || !c) continue;
    const [toB, toC] = [cut(a, b), cut(a, c)];
    if (staying === 1) kept.push(a, toB, toC);
    else kept.push(toB, b, c, toB, c, toC);
    // The inside goes around the other way
    if (nameOf(toB) !== nameOf(toC)) edges.push(staying === 1 ? [toB, toC] : [toC, toB]);
  }

  const outside = new THREE.BufferGeometry();
  let first = 0;
  for (const [i, name] of names.entries()) {
    const attribute = attributes[i];
    const size = attribute?.itemSize ?? 0;
    const values = new Float32Array((whole.length + kept.length) * size);
    for (let j = 0; j < size; j++) {
      for (let at = 0; at < whole.length; at++) {
        values[at * size + j] = attribute?.getComponent(whole[at] ?? 0, j) ?? 0;
      }
      for (let at = 0; at < kept.length; at++) values[(whole.length + at) * size + j] = axis(kept[at], first + j);
    }
    outside.setAttribute(name, new THREE.BufferAttribute(values, size));
    first += size;
  }
  if (outside.hasAttribute('normal')) outside.normalizeNormals();
  const inside = fill(rings(edges), edge);
  return { outside, inside, line: lineAround(outside, inside, edges, edge.from) };
}

/**
 * What to draw the line around both with. It goes outwards around the outside, and ahead too where that ends. All of the
 * inside is moved straight ahead: its thin triangles would turn over if some of their corners went elsewhere. A strip
 * closes the gap between the two.
 */
function lineAround(
  outside: THREE.BufferGeometry,
  inside: THREE.BufferGeometry,
  edges: [Corner, Corner][],
  from: number,
) {
  const line = new THREE.BufferGeometry()
    .setAttribute('position', outside.getAttribute('position'))
    .setAttribute('normal', outside.getAttribute(LINE));
  outside.deleteAttribute(LINE);

  const ends = new Map<string, THREE.Vector3>();
  for (const at of edges.flat()) {
    const way = new THREE.Vector3(axis(at, 3), axis(at, 4), axis(at, 5)).normalize().add(AHEAD).normalize();
    // As they are on the graphics card
    const name = nameOf(at.slice(0, 3).map(Math.fround));
    if (!ends.has(name)) ends.set(name, way);
  }
  const endAt = (at: Corner) => ends.get(nameOf(at.slice(0, 3).map(Math.fround))) ?? AHEAD;
  const [spots, ways] = [line.getAttribute('position'), line.getAttribute('normal')];
  for (let i = 0; i < spots.count; i++) {
    if (spots.getZ(i) < from - SAME * 2) continue;
    const way = ends.get(nameOf([spots.getX(i), spots.getY(i), spots.getZ(i)]));
    if (way) ways.setXYZ(i, way.x, way.y, way.z);
  }

  const strip = edges.flatMap(([a, b]) => {
    const [fromA, fromB] = [endAt(a), endAt(b)];
    return [
      { at: a, way: AHEAD },
      { at: b, way: fromB },
      { at: a, way: fromA },
      { at: a, way: AHEAD },
      { at: b, way: AHEAD },
      { at: b, way: fromB },
    ];
  });
  const closed = new THREE.BufferGeometry()
    .setAttribute(
      'position',
      new THREE.Float32BufferAttribute(
        strip.flatMap(({ at }) => at.slice(0, 3)),
        3,
      ),
    )
    .setAttribute(
      'normal',
      new THREE.Float32BufferAttribute(
        strip.flatMap(({ way }) => way.toArray()),
        3,
      ),
    );
  const ahead = inside.clone();
  const { array } = ahead.getAttribute('normal');
  for (let i = 0; i < array.length; i++) array[i] = i % 3 === 2 ? 1 : 0;
  return mergeGeometries([line, closed, ahead]);
}

/** What shows where something was bitten through, which faces along z. */
function fill(around: Corner[][], edge: BiteEdge) {
  const flat: Triangle[] = [];
  for (const ring of around) {
    const outline = ring.map((at) => new THREE.Vector2(axis(at, 0), axis(at, 1)));
    for (const face of THREE.ShapeUtils.triangulateShape(outline, [])) {
      const [a, b, c] = face.map((i) => ring[i]?.slice(0, 3));
      if (!a || !b || !c) continue;
      const turn =
        (axis(b, 0) - axis(a, 0)) * (axis(c, 1) - axis(a, 1)) - (axis(c, 0) - axis(a, 0)) * (axis(b, 1) - axis(a, 1));
      divide(turn < 0 ? [a, c, b] : [a, b, c], FINE * 1.5, () => true, flat);
    }
  }
  const onRing = new Set(around.flat().map(nameOf));
  const positions: number[] = [];
  const normals: number[] = [];
  const normal = new THREE.Vector3();
  const step = FINE / 4;
  for (const spot of flat.flat()) {
    const [x, y] = [axis(spot, 0), axis(spot, 1)];
    positions.push(x, y, onRing.has(nameOf(spot)) ? axis(spot, 2) : edge.at(x, y));
    normal
      .set(edge.at(x - step, y) - edge.at(x + step, y), edge.at(x, y - step) - edge.at(x, y + step), step * 2)
      .normalize();
    normals.push(normal.x, normal.y, normal.z);
  }
  return new THREE.BufferGeometry()
    .setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
    .setAttribute('normal', new THREE.Float32BufferAttribute(normals, 3));
}
