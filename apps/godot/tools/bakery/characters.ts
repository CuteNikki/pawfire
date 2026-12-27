// bun tools/bakery/characters.ts: converts the shapes of Pawfire's animals, clothes and hats once, into raw/characters.
// Then `godot --headless --path . --script tools/bakery/characters.gd` makes Godot files of them, in made/characters.
import { mkdirSync } from 'node:fs';

Reflect.set(globalThis, 'document', { createElement: () => ({ getContext: () => null, style: {}, append() {}, classList: { add() {}, toggle() {} } }) });
const PAWFIRE = `${import.meta.dir}/../../../pawfire`;
const GAME = `${PAWFIRE}/apps/game/src/game`;
const OUT = `${import.meta.dir}/../../raw/characters`;
mkdirSync(OUT, { recursive: true });
const { CLOTHES, HATS, NECKWEAR, randomLook, createRandom, SPECIES } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
const { Cat } = await import(`${GAME}/cat.ts`);
const { joinParts } = await import(`${GAME}/whole-cat.ts`);
const shapes = await import(`${GAME}/cat-shapes.ts`);
const wardrobe = await import(`${GAME}/wardrobe.ts`);
/** Those of Pawfire's levels of detail there are: nobody can tell the first one from all of them. */
const LEVELS = [1, 2, 3];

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

async function save(name: string, parts: unknown[]) {
  for (const [i, level] of LEVELS.entries()) {
    let shape = joinParts(parts, level);
    // Simpler ones are made next to this
    while (!shape) {
      await Bun.sleep(5);
      shape = joinParts(parts, level);
    }
    const numbers = (key: string) => shape.getAttribute(key).array;
    const count = shape.getAttribute('position').count;
    const [piece, fold, position] = [numbers('piece'), numbers('fold'), numbers('position')];
    // The last number of its own is only for fabric, from 0 to 4: which piece it is and how much of a fold it's in go along
    const own = Float32Array.from(numbers('own'));
    for (let k = 0; k < count; k++) own[k * 4 + 3]! += piece[k] * 8 + fold[k] * 0.9;
    // The front of a triangle is on the other side there
    const index = Int32Array.from(shape.index.array);
    for (let k = 0; k < index.length; k += 3) [index[k + 1], index[k + 2]] = [index[k + 2]!, index[k + 1]!];
    if (i === 0) triangles += index.length / 3;
    meshes[`${name}-${i}`] = {
      position: pack.add(position),
      normal: pack.add(numbers('normal')),
      own: pack.add(own),
      joints: pack.add(Int32Array.from(numbers('skinIndex'))),
      weights: pack.add(numbers('skinWeight')),
      index: pack.add(index),
    };
  }
}

const plain = { ...randomLook(createRandom(1)), hat: 'none', clothes: 'none', neck: 'none' };
const species: Record<string, unknown> = {};
let any: any;
for (const kind of SPECIES) {
  for (const covered of [false, true]) {
    const cat = new Cat({ ...plain, species: kind, hat: covered ? 'beanie' : 'none' });
    any = cat;
    const parts = cat.parts(cat.wears);
    await save(`${kind}-${covered ? 'covered' : 'bare'}`, parts.filter(({ piece }: any) => piece === 'head'));
    if (covered) continue;
    await save(`${kind}-body`, parts.filter(({ piece }: any) => piece === 'body' || piece === 'arm'));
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
      taller: shapes.TALLER[kind],
      tail: (({ line, end, light, kind: own }: any) => ({ short: !line, end, light: light ?? null, kind: own ?? 'plain' }))(shapes.tailOf(kind)),
    };
  }
}
for (const [part, kinds, pieces] of [
  ['clothes', CLOTHES, ['clothes', 'sleeve']],
  ['hat', HATS, ['hat']],
  ['neck', NECKWEAR, ['neckwear', 'bell']],
] as const) {
  for (const kind of kinds) {
    if (kind === 'none') continue;
    await save(`${part}-${kind}`, any.parts({ ...plain, species: 'cat', [part]: kind }).filter(({ piece }: any) => pieces.includes(piece)));
  }
}
/** The corners that can be the lowest one of a part, whichever way it's turned: enough to be right within a millimetre. */
const WAYS = Array.from({ length: 160 }, (_, i) => {
  const y = 1 - ((i + 0.5) / 160) * 2;
  const around = Math.sqrt(1 - y * y);
  return [Math.cos(i * 2.39996) * around, y, Math.sin(i * 2.39996) * around] as const;
});
const outermost = (spots: { x: number; y: number; z: number }[]) => {
  const all = new Set(WAYS.map(([x, y, z]) => {
    const far = (spot: { x: number; y: number; z: number }) => spot.x * x + spot.y * y + spot.z * z;
    return spots.reduce((best, spot) => (far(spot) > far(best) ? spot : best));
  }));
  return [...all].map(({ x, y, z }) => [x, y, z]);
};
const touching = Object.fromEntries(Object.entries(shapes.catShapes.touching).map(([name, spots]) => [name, outermost(spots as any)]));
console.log(Object.entries(touching).map(([name, spots]) => `${name} ${spots.length} of ${(shapes.catShapes.touching as any)[name].length}`).join(', '));
const hats = Object.fromEntries(HATS.map((hat: string) => [hat, { edge: wardrobe.hatEdge(hat), covers: shapes.isCovered(hat) }]));
/** How far a head reaches with each hat, in the directions of the table in game/characters/ways.gd. */
const THREE = await import(`${GAME}/../../node_modules/three/build/three.module.js`);
const CELLS = 32;
const cellWay = (i: number) => {
  let [x, y] = [((i % CELLS) / (CELLS - 1)) * 2 - 1, (Math.floor(i / CELLS) / (CELLS - 1)) * 2 - 1];
  const up = 1 - Math.abs(x) - Math.abs(y);
  if (up < 0) [x, y] = [(1 - Math.abs(y)) * (x < 0 ? -1 : 1), (1 - Math.abs(x)) * (y < 0 ? -1 : 1)];
  return new THREE.Vector3(x, up, y).normalize();
};
const crowns = Object.fromEntries(HATS.map((hat: string) => {
  const field = wardrobe.headWith(hat);
  return [hat, Array.from({ length: CELLS * CELLS }, (_, i) => shapes.onHead(cellWay(i), field).length())];
}));
await pack.save('characters.bin', { meshes, species, hats, crowns, touching, thickness: wardrobe.THICKNESS, sculpted: shapes.JOINTS, tail: shapes.TAIL });
console.log(Object.keys(meshes).length, 'meshes,', triangles, 'triangles in the finest ones');
process.exit();
