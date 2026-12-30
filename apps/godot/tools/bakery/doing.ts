// bun tools/bakery/doing.ts: what characters hold, as Pawfire's own code makes it: lantern, torch, fishing rod, bobber, everything
// there is to catch, and food before and after each bite. Writes raw/doing/doing.json and doing.bin, for doing.gd to turn into
// made/doing/*.res. Styles only differ in their colors, so each kind is one shape with numbers of colors, and a list of those.
import { mkdirSync } from 'node:fs';

Reflect.set(globalThis, 'document', {
  createElement: () => ({ getContext: () => null, style: {}, append() {}, classList: { add() {}, toggle() {} } }),
});
const PAWFIRE = `${import.meta.dir}/../../../..`;
const G = `${import.meta.dir}/original/game`;
const OUT = `${import.meta.dir}/../../raw/doing`;
mkdirSync(OUT, { recursive: true });
const three = `${import.meta.dir}/../node_modules/three`;
const THREE = await import(`${three}/build/three.module.js`);
const { MeshoptSimplifier } = await import(`${three}/examples/jsm/libs/meshopt_simplifier.module.js`);
await MeshoptSimplifier.ready;
const {
  CATCHES,
  FOODS,
  STYLES = 60,
  randomLook,
  createRandom,
} = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
const { Cat } = await import(`${G}/cat.ts`);
const { Lamp } = await import(`${G}/lamp.ts`);
const { Angler } = await import(`${G}/fishing.ts`);
const { Prize } = await import(`${G}/catches.ts`);
const { Morsel } = await import(`${G}/foods.ts`);
const { makeShoe } = await import(`${G}/shoes.ts`);
const { STICK_COLOR } = await import(`${G}/wood.ts`);

/** The same numbers as in game/doing/held.gdshaderinc. */
const PLAIN = 0,
  INSIDE = 1,
  LINE = 2,
  SKIN = 3,
  LACE = 4,
  LACE_LINE = 5;
/** How far off fewer triangles may be, as a share of how long something is, and how much a normal and a color matter for that. */
const OFF = { surface: 0.0016, line: 0.003 };
const MATTERS = { normal: 0.004, color: 0.1 };
/** Less than this many triangles stay as they are. */
const FEW = 400;
const EDIBLE = ['minnow', 'perch', 'mackerel', 'tuna'];
/** Where each color of a skin can be found: how far along it, and how far up. */
const SKINS: Record<string, [number, number][]> = {
  minnow: [
    [0, 0.5],
    [0, 0.2],
    [0, -0.5],
  ],
  perch: [
    [0, 0],
    [0.3, 0],
    [0, -0.7],
  ],
  mackerel: [
    [0, 0.3],
    [0.2, 0.3],
    [0, -0.3],
  ],
  clownfish: [
    [0.1, 0],
    [0.42, 0],
    [0.53, 0],
  ],
  pufferfish: [
    [0.17, 0.17],
    [0, 0],
    [0, -0.5],
  ],
  tuna: [
    [0, 0.5],
    [0, 0.08],
    [0, -0.3],
  ],
  goldfish: [
    [0.112, 0.13],
    [0, 0],
    [0, -0.6],
  ],
};

type Color = [number, number, number];
interface Corner {
  at: number[];
  normal: number[];
  color: Color;
  kind: number;
  u: number;
  v: number;
  more?: number[];
}
type Shape = { corners: Corner[]; index: number[] };
const empty = (): Shape => ({ corners: [], index: [] });
const join = (...shapes: Shape[]) => {
  const all = empty();
  for (const { corners, index } of shapes) {
    const from = all.corners.length;
    all.corners.push(...corners);
    for (const i of index) all.index.push(from + i);
  }
  return all;
};

/** Reads a geometry, with corners that are the same as one. */
function read(geometry: any, kind: number | ((u: number, v: number) => number), move = new THREE.Matrix4()): Shape {
  const shape = empty();
  const known = new Map<string, number>();
  const { position, normal, color, uv } = geometry.attributes;
  const turn = new THREE.Matrix3().getNormalMatrix(move);
  const spot = new THREE.Vector3();
  const count = geometry.index?.count ?? position.count;
  for (let k = 0; k < count; k++) {
    const i = geometry.index?.getX(k) ?? k;
    const at = spot.fromBufferAttribute(position, i).applyMatrix4(move).toArray();
    const way = spot.fromBufferAttribute(normal, i).applyMatrix3(turn).normalize().toArray();
    const paint: Color = color ? [color.getX(i), color.getY(i), color.getZ(i)] : [0, 0, 0];
    const [u, v] = uv ? [uv.getX(i), uv.getY(i)] : [0, 0];
    const name = [
      ...at.map((n: number) => Math.round(n * 1e5)),
      ...way.map((n: number) => Math.round(n * 50)),
      ...paint.map((n: number) => Math.round(n * 1e4)),
      Math.round(u * 1e4),
      Math.round(v * 1e4),
    ].join();
    let number = known.get(name);
    if (number === undefined) {
      const own = typeof kind === 'number' ? kind : kind(u, v);
      known.set(name, (number = shape.corners.length));
      shape.corners.push({
        at,
        normal: way,
        color: paint,
        kind: own,
        u: own === SKIN ? u * 2 - 1 : 0,
        v: own === SKIN ? v * 2 - 1 : 0,
      });
    }
    shape.index.push(number);
  }
  return shape;
}

/** The same with fewer triangles, off by a share of `long`. */
function simpler(shape: Shape, long: number, off: number): Shape {
  if (shape.index.length < FEW * 3) return shape;
  const position = Float32Array.from(shape.corners.flatMap(({ at }) => at));
  const looks = Float32Array.from(shape.corners.flatMap(({ normal, color, u, v }) => [...normal, ...color, u, v]));
  const scale = MeshoptSimplifier.getScale(position, 3);
  const weights = [
    ...Array(3).fill((MATTERS.normal * long) / scale),
    ...Array(3).fill((MATTERS.color * long) / scale),
    0.02,
    0.02,
  ];
  const isLine = shape.corners[0]!.kind === LINE;
  const [index] = isLine
    ? MeshoptSimplifier.simplify(Uint32Array.from(shape.index), position, 3, 0, off * long, ['ErrorAbsolute'])
    : MeshoptSimplifier.simplifyWithAttributes(
        Uint32Array.from(shape.index),
        position,
        3,
        looks,
        8,
        weights,
        null,
        0,
        off * long,
        ['ErrorAbsolute'],
      );
  const used = new Map<number, number>();
  const kept = empty();
  for (const i of index) {
    if (!used.has(i)) {
      used.set(i, kept.corners.length);
      kept.corners.push(shape.corners[i]!);
    }
    kept.index.push(used.get(i)!);
  }
  return kept;
}

/** A mesh and the line around it. */
const outlined = (mesh: any, long: number, kind: Parameters<typeof read>[1] = PLAIN, move?: any) =>
  join(
    simpler(read(mesh.geometry, kind, move), long, OFF.surface),
    simpler(read(mesh.children[0].geometry, LINE, move), long, OFF.line),
  );

const parts: Uint8Array[] = [];
let size = 0;
const put = (values: Float32Array | Uint32Array) => {
  const at = size;
  parts.push(new Uint8Array(values.buffer, values.byteOffset, values.byteLength));
  size += values.byteLength;
  return { at, count: values.length };
};
const files: Record<
  string,
  { shapes: Record<string, unknown>; palettes: Record<string, number[][]>; info: Record<string, unknown> }
> = {};
const slotOf = (color: Color, slots: string[]) => {
  const name = color.map((n) => n.toFixed(4)).join();
  if (!slots.includes(name)) slots.push(name);
  return slots.indexOf(name);
};

function write(file: string, name: string, { corners, index }: Shape, slots: number[]) {
  const into = (files[file] ??= { shapes: {}, palettes: {}, info: {} });
  const laces = corners.some(({ more }) => more);
  into.shapes[name] = {
    position: put(Float32Array.from(corners.flatMap(({ at }) => at))),
    normal: put(Float32Array.from(corners.flatMap(({ normal }) => normal))),
    paint: put(Float32Array.from(corners.flatMap(({ kind, u, v }, i) => [slots[i]!, kind, u, v]))),
    more: laces ? put(Float32Array.from(corners.flatMap(({ more = [0, 0, 0, 0] }) => more))) : null,
    index: put(Uint32Array.from(index)),
  };
  console.log(file, name, corners.length, 'corners', index.length / 3, 'triangles');
}
/** One that comes in one style. */
function writePlain(file: string, name: string, shape: Shape) {
  const slots: string[] = [];
  const numbers = shape.corners.map(({ color, kind }) => (kind === LINE ? 0 : slotOf(color, slots)));
  write(file, name, shape, numbers);
  files[file]!.palettes[name] = [slots.flatMap((slot) => slot.split(',').map(Number))];
}
/** One that has other colors in each style. `colors` gives those of every corner of the unchanged shape in a style. */
function writeStyles(
  file: string,
  name: string,
  shape: Shape,
  tables: Map<string, Color>[],
  skins: Color[][],
  others: Record<string, Shape> = {},
) {
  // Two corners have the same number if they have the same colors in every style
  const all: string[] = [];
  const palette = tables.map((_, style) => (skins[style] ?? []).map((color) => color));
  const reserved = skins[0]?.length ?? 0;
  const number = ({ color, kind }: Corner) => {
    if (kind === LINE || kind === SKIN || kind === LACE_LINE) return 0;
    const key = color.map((n) => n.toFixed(4)).join();
    if (!all.includes(key)) {
      all.push(key);
      tables.forEach((table, style) => palette[style]!.push(table.get(key) ?? color));
    }
    return reserved + all.indexOf(key);
  };
  write(file, name, shape, shape.corners.map(number));
  for (const [other, one] of Object.entries(others)) write(file, other, one, one.corners.map(number));
  files[file]!.palettes[name] = palette.map((colors) => colors.flat());
}

const look = { ...randomLook(createRandom(1)), light: 'lantern', lightColor: 'chalk' };
const cat = new Cat(look);

// What everyone can hold
const lamp = new Lamp(cat, look);
writePlain('tools', 'lantern', outlined(lamp.kinds.lantern.children[0], 0.25));
writePlain('tools', 'torch', join(...lamp.kinds.torch.children.toReversed().map((mesh: any) => outlined(mesh, 0.4))));
const angler = new Angler(cat, () => {});
writePlain(
  'tools',
  'rod',
  join(
    ...angler.parts.map((part: any, i: number) => {
      const piece = outlined(part.children[0], 1);
      for (const corner of piece.corners) corner.u = i;
      return piece;
    }),
  ),
);
writePlain('tools', 'bobber', outlined(angler.bobber, 0.11));
{
  // As in skewer.ts, but it doesn't have to be wet in some of its parts
  const [length, behind, thick, thin] = [0.8, 0.13, 0.013, 0.008];
  const { painted } = await import(`${G}/painted.ts`);
  const { outlined: drawn } = await import(`${G}/toon.ts`);
  const stick = painted(
    new THREE.CylinderGeometry(thin, thick, length + behind, 7)
      .rotateX(Math.PI / 2)
      .translate(0, 0, (length - behind) / 2),
    STICK_COLOR,
  );
  writePlain('tools', 'stick', outlined(drawn(stick, null, undefined, true), 1));
}

/** The colors of a kind in all of its styles, by those of the first one. They come back after a few. */
function stylesOf(kind: string, first: number, step: number) {
  const tables: Map<string, Color>[] = [];
  const skins: Color[][] = [];
  const names = new Set<string>();
  let start: any = null;
  for (let style = first; style < STYLES; style += step) {
    const prize = new Prize({ kind, style, size: 18 });
    const { color, position } = prize.mesh.geometry.attributes;
    start ??= color.clone();
    if (start.count !== color.count) throw new Error(`Styles of ${kind} have other shapes`);
    const table = new Map<string, Color>();
    for (let i = 0; i < position.count; i++) {
      const key = [start.getX(i), start.getY(i), start.getZ(i)].map((n) => n.toFixed(4)).join();
      table.set(key, [color.getX(i), color.getY(i), color.getZ(i)]);
    }
    const skin = (SKINS[kind] ?? []).map(([along, up]): Color => {
      const { data, width } = prize.picture.image;
      const pixel = (place: number) => Math.floor(((place + 1) / 2) * width);
      const at = (pixel(up) * width + pixel(along)) * 4;
      return new THREE.Color()
        .setRGB(data[at] / 255, data[at + 1] / 255, data[at + 2] / 255, THREE.SRGBColorSpace)
        .toArray();
    });
    const lace = prize.ends[0] ? prize.materials[1].color.toArray() : null;
    if (lace) table.set('lace', lace);
    const name = JSON.stringify([[...table.values()], skin]);
    if (names.has(name)) break;
    names.add(name);
    tables.push(table);
    skins.push(skin);
  }
  return { tables, skins };
}
const isSkin = (u: number, v: number) => (u || v ? SKIN : PLAIN);

/** One end of a shoelace, straight for now: where each corner is along it and around it. Its shader has it hang down. */
function laceOf({ at, length, thickness }: any, number: number, kind: number): Shape {
  const [POINTS, SIDES] = [12, 5];
  const shape = empty();
  for (let i = 0; i < POINTS; i++) {
    for (let side = 0; side < SIDES; side++) {
      const turn = (side / SIDES) * Math.PI * 2;
      const along = (i / (POINTS - 1)) * length;
      // It ends in a point
      const thick = i === POINTS - 1 ? 0 : thickness;
      shape.corners.push({
        at: [Math.cos(turn) * thick, -along, Math.sin(turn) * thick],
        normal: [Math.cos(turn), 0, Math.sin(turn)],
        color: [-1, -1, -1],
        kind,
        u: number,
        v: along,
        more: [...at, thick],
      });
      if (i === POINTS - 1) continue;
      const [a, b] = [i * SIDES + side, i * SIDES + ((side + 1) % SIDES)];
      shape.index.push(a, b, a + SIDES, b, b + SIDES, a + SIDES);
    }
  }
  return shape;
}

for (const kind of CATCHES) {
  if (kind === 'boot') {
    for (const [first, name] of ['old-boot', 'rain-boot', 'sneaker'].entries()) {
      const prize = new Prize({ kind, style: first, size: 18 });
      const { x } = new THREE.Vector3(1, 1, 1).divideScalar(prize.mesh.geometry.boundingSphere ? 1 : 0.16 + 18 / 115);
      const { tables, skins } = stylesOf(kind, first, 3);
      for (const table of tables) if (table.has('lace')) table.set('-1.0000,-1.0000,-1.0000', table.get('lace')!);
      const shoe = makeShoe(first);
      const laces = shoe.loose.flatMap((loose: any, i: number) => [
        laceOf(loose, i, LACE),
        laceOf(loose, i, LACE_LINE),
      ]);
      writeStyles(
        'boots',
        name,
        join(outlined(prize.mesh, 1, PLAIN, new THREE.Matrix4().makeScale(x, x, x)), ...laces),
        tables,
        skins,
      );
    }
    continue;
  }
  const size = 18;
  const long = 0.16 + size / 115;
  const { tables, skins } = stylesOf(kind, 0, 1);
  const prize = new Prize({ kind, style: 0, size });
  const whole = outlined(
    prize.mesh,
    1,
    prize.picture ? isSkin : PLAIN,
    new THREE.Matrix4().makeScale(1 / long, 1 / long, 1 / long),
  );
  const others: Record<string, Shape> = {};
  if (EDIBLE.includes(kind)) {
    const morsel = new Morsel({ kind, style: 0, size });
    for (const bites of [1, 2]) {
      morsel.bitten(bites);
      const [outside, inside, line] = morsel.rest.children.map((mesh: any) => mesh.geometry);
      const smaller = new THREE.Matrix4().makeScale(1 / long, 1 / long, 1 / long);
      others[`${kind}-${bites}`] = join(
        simpler(read(outside, isSkin, smaller), 1, OFF.surface),
        simpler(read(inside, INSIDE, smaller), 1, OFF.surface * 1.5),
        simpler(read(line, LINE, smaller), 1, OFF.line),
      );
    }
  }
  const file = kind === 'blahaj' ? 'blahaj' : 'fish';
  writeStyles(file, kind, whole, tables, skins, others);
  if (kind === 'blahaj') {
    // Its corners are white for all the rest, which isn't on it here
    const { data, width } = prize.picture.image;
    files[file]!.info.picture = { ...put(new Uint32Array(data.slice().buffer)), width };
  }
}

for (const food of FOODS) {
  const morsel = new Morsel(food);
  const { length } = morsel;
  // All bites have the same colors as all of it, and those of the inside
  const slots: string[] = [];
  const more = food === 'corn' ? 2.5 : 1;
  const all = [outlined(morsel.whole, length * more)];
  for (const bites of [1, 2]) {
    morsel.bitten(bites);
    const [outside, inside, line] = morsel.rest.children.map((mesh: any) => mesh.geometry);
    all.push(
      join(
        simpler(read(outside, PLAIN), length * more, OFF.surface * 2),
        simpler(read(inside, INSIDE), length, OFF.surface * 3),
        simpler(read(line, LINE), length * more, OFF.line * 1.5),
      ),
    );
  }
  all.forEach((shape, bites) =>
    write(
      'foods',
      bites ? `${food}-${bites}` : food,
      shape,
      shape.corners.map(({ color, kind }) => (kind === LINE ? 0 : slotOf(color, slots))),
    ),
  );
  files.foods!.palettes[food] = [slots.flatMap((slot) => slot.split(',').map(Number))];
  files.foods!.info[food] = length;
}
for (const { palettes } of Object.values(files))
  for (const [name, styles] of Object.entries(palettes))
    console.log(name, styles.length, 'styles of', styles[0]!.length / 3, 'colors');
await Bun.write(`${OUT}/doing.bin`, new Blob(parts as BlobPart[]));
await Bun.write(`${OUT}/doing.json`, JSON.stringify(files));
console.log((size / 1e6).toFixed(1), 'MB');
process.exit();
