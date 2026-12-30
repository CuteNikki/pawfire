// bun tools/bakery/creatures.ts: the animals of an island, as Pawfire's own code makes them, with as many triangles as anyone can
// tell. Writes raw/creatures.json and raw/creatures.bin, for creatures.gd to turn into made/creatures/creatures.res.
import { mkdirSync } from 'node:fs';

Reflect.set(globalThis, 'document', {
  createElement: () => ({ getContext: () => null, style: {}, append() {}, classList: { add() {}, toggle() {} } }),
});
const PAWFIRE = `${import.meta.dir}/../../../..`;
const G = `${import.meta.dir}/original/game`;
const { MeshoptSimplifier } = await import(
  `${import.meta.dir}/../node_modules/three/examples/jsm/libs/meshopt_simplifier.module.js`
);
const { landOf, EVERYONES_CAMP } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
const { moveTo } = await import(`${G}/here.ts`);
const { Creatures } = await import(`${G}/creatures.ts`);
const { joinCorners } = await import(`${G}/join-corners.ts`);
await MeshoptSimplifier.ready;

const KINDS = ['butterflies', 'bees', 'ladybugs', 'dragonflies', 'birds', 'gulls'];
/** How far off a shape may be, as a share of its size, and how far off normals, colors and what a wing turns around count as. */
const ERROR = 0.006;
const LOOKS: [name: string, size: number, weight: number][] = [
  ['normal', 3, 0.02],
  ['color', 3, 1],
  ['wing', 2, 10],
];

moveTo(landOf(EVERYONES_CAMP));
const creatures = new Creatures([{ x: 8, y: 2, z: 8 }]) as any;
const parts: Uint8Array[] = [];
let size = 0;
const put = (values: Float32Array | Uint32Array) => {
  const at = size;
  parts.push(new Uint8Array(values.buffer, values.byteOffset, values.byteLength));
  size += values.byteLength;
  return { at, count: values.length };
};
const header: Record<string, any> = {};
for (const kind of KINDS) {
  const made = creatures[kind].mesh.geometry;
  made.deleteAttribute('angle');
  const shape = joinCorners(made) ?? made;
  const position = Float32Array.from(shape.getAttribute('position').array);
  const all = Uint32Array.from(shape.index.array);
  const corners = position.length / 3;
  const each = LOOKS.reduce((sum, [, width]) => sum + width, 0);
  const values = new Float32Array(corners * each);
  let start = 0;
  for (const [name, width] of LOOKS) {
    const { array } = shape.getAttribute(name);
    for (let i = 0; i < corners; i++)
      for (let k = 0; k < width; k++) values[i * each + start + k] = array[i * width + k];
    start += width;
  }
  const weights = LOOKS.flatMap(([, width, weight]) => Array(width).fill(weight));
  const [index] = MeshoptSimplifier.simplifyWithAttributes(all, position, 3, values, each, weights, null, 0, ERROR, [
    'LockBorder',
  ]);
  // Only the corners that are left
  const kept = [...new Set(index as Uint32Array)];
  const places = new Map(kept.map((corner, i) => [corner, i]));
  const take = (name: string, width: number) => {
    const { array } = shape.getAttribute(name);
    return put(
      Float32Array.from(kept.flatMap((corner) => Array.from({ length: width }, (_, k) => array[corner * width + k]))),
    );
  };
  header[kind] = {
    position: take('position', 3),
    normal: take('normal', 3),
    color: take('color', 3),
    wing: take('wing', 2),
    index: put(Uint32Array.from(index as Uint32Array, (corner) => places.get(corner)!)),
  };
  console.log(kind, all.length / 3, 'triangles, now', index.length / 3, 'with', kept.length, 'corners');
}
const RAW = `${import.meta.dir}/../../raw`;
mkdirSync(RAW, { recursive: true });
await Bun.write(`${RAW}/creatures.json`, JSON.stringify(header));
await Bun.write(`${RAW}/creatures.bin`, new Blob(parts as BlobPart[]));
process.exit();
