// bun tools/bakery/nature.ts: everything that grows on an island or lies around there, as Pawfire's own code makes it, and with
// fewer and fewer triangles for further away. Writes raw/nature.json and raw/nature.bin, for nature.gd to turn into made/nature.res.
import { mkdirSync } from 'node:fs';

Reflect.set(globalThis, 'document', {
  createElement: () => ({ getContext: () => null, style: {}, append() {}, classList: { add() {}, toggle() {} } }),
});
export const PAWFIRE = `${import.meta.dir}/../../../..`;
const G = `${import.meta.dir}/original/game`;
const three = `${import.meta.dir}/../node_modules/three`;
const THREE = await import(three);
const { MeshoptSimplifier } = await import(`${three}/examples/jsm/libs/meshopt_simplifier.module.js`);
const { landOf, EVERYONES_CAMP } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
const { moveTo } = await import(`${G}/here.ts`);
const { Plants } = await import(`${G}/plants.ts`);
const { makePines, makeOaks, makeBirches, makeOldTrees } = await import(`${G}/trees.ts`);
const { joinCorners } = await import(`${G}/join-corners.ts`);
const { rounded } = await import(`${G}/settled.ts`);
const { ROCKS } = await import(`${PAWFIRE}/packages/shared/src/rock.ts`);
await MeshoptSimplifier.ready;

/** How far off a shape may be with fewer triangles, in metres, and how far off normals and colors count as: as in detail.ts. */
const ERRORS = [0.005, 0.015, 0.04, 0.15];
const LOOKS = { normal: 0.1, color: 0.3 } as Record<string, number>;
const FEW = 60;

moveTo(landOf(EVERYONES_CAMP));
const air = { time: { value: 0 }, pushes: { value: [] }, sight: { value: new THREE.Vector3() } } as any;
const shapes: Record<string, any> = {};
const crowds: Record<string, any> = {};
const PLANTS = [
  'bush',
  'berries',
  'red-mushroom',
  'mushroom',
  'daisy',
  'lavender',
  'fern',
  'reeds',
  'pebble',
  'shell',
  'star',
  'tulip',
  'rose',
  'fallen',
  'grass',
];
const plants = new Plants(air) as any;
PLANTS.forEach((name, i) => (crowds[name] = plants.all[i].crowd));
Object.assign(crowds, {
  pine: makePines(air),
  oak: makeOaks(air),
  birch: makeBirches(air),
  'old-tree': makeOldTrees(air),
});
for (const [name, crowd] of Object.entries(crowds)) {
  shapes[name] = crowd.geometry;
  if (crowd.simple) shapes[`${name}-far`] = crowd.simple.geometry;
  if (crowd.caster && crowd.caster !== crowd.simple?.geometry) shapes[`${name}-shadow`] = crowd.caster;
}
ROCKS.forEach((triangles: number[], i: number) => {
  const rock = new THREE.BufferGeometry();
  rock.setAttribute('position', new THREE.Float32BufferAttribute(triangles, 3));
  rock.computeVertexNormals();
  // How much each corner would face up if it was round, for the snow on it
  shapes[`rock${i}`] = rounded(rock);
});
// What footprints, drops and rings on the water are made of is simple enough for Godot's own shapes

/** Which ones get simpler with the distance, by themselves. */
const isCoarser = (name: string) => /^(pine|oak|birch|old-tree|rock\d)$/.test(name) || name.endsWith('-shadow');

const parts: Uint8Array[] = [];
let size = 0;
const put = (values: Float32Array | Uint32Array) => {
  const at = size;
  parts.push(new Uint8Array(values.buffer, values.byteOffset, values.byteLength));
  size += values.byteLength;
  return { at, count: values.length };
};
const header: Record<string, any> = {};
for (const [name, made] of Object.entries(shapes)) {
  const shape = joinCorners(made) ?? made;
  const position = Float32Array.from(shape.getAttribute('position').array);
  const index = Uint32Array.from(shape.index.array);
  const lods: any[] = [];
  if (isCoarser(name) && index.length >= FEW * 3) {
    const seen = name.endsWith('-shadow') ? [] : Object.keys(LOOKS).filter((one) => shape.hasAttribute(one));
    const corners = position.length / 3;
    const scale = MeshoptSimplifier.getScale(position, 3);
    let last = index.length;
    for (const error of ERRORS) {
      let less: Uint32Array;
      if (!seen.length)
        [less] = MeshoptSimplifier.simplify(index, position, 3, 0, error, ['LockBorder', 'ErrorAbsolute']);
      else {
        const values = new Float32Array(corners * 3 * seen.length);
        seen.forEach((one, k) => {
          const { array } = shape.getAttribute(one);
          for (let i = 0; i < corners; i++)
            for (let j = 0; j < 3; j++) values[i * seen.length * 3 + k * 3 + j] = array[i * 3 + j];
        });
        const weights = seen.flatMap((one) => Array(3).fill(LOOKS[one]! / scale));
        [less] = MeshoptSimplifier.simplifyWithAttributes(
          index,
          position,
          3,
          values,
          seen.length * 3,
          weights,
          null,
          0,
          error,
          ['LockBorder', 'ErrorAbsolute'],
        );
      }
      // Not worth having one more of them
      if (less.length > last * 0.95 || !less.length) continue;
      last = less.length;
      lods.push({ error, index: put(less) });
    }
  }
  const attribute = (one: string) =>
    shape.hasAttribute(one) ? put(Float32Array.from(shape.getAttribute(one).array)) : null;
  header[name] = {
    position: put(position),
    normal: attribute('normal'),
    color: attribute('color'),
    root: attribute('root'),
    cap: attribute('cap'),
    index: put(index),
    lods,
  };
  console.log(
    name,
    position.length / 3,
    'corners',
    index.length / 3,
    'triangles',
    lods.map(({ error, index }) => `${error}: ${index.count / 3}`).join(' '),
  );
}
const RAW = `${import.meta.dir}/../../raw`;
mkdirSync(RAW, { recursive: true });
await Bun.write(`${RAW}/nature.json`, JSON.stringify(header));
await Bun.write(`${RAW}/nature.bin`, new Blob(parts as BlobPart[]));
console.log(Math.round(size / 1000), 'KB');

// With --check, also where all of it stands at everyone's camp, for tests/nature_places.gd
if (process.argv.includes('--check')) {
  const all: Record<string, any> = {};
  for (const [name, crowd] of Object.entries(crowds)) {
    const count = crowd.count;
    const [places, colors] = [new Float32Array(count * 5), new Float32Array(count * 3)];
    for (const { mesh, copies } of crowd.squares)
      copies.forEach((copy: number, i: number) => {
        const m = mesh.instanceMatrix.array.subarray(i * 16, i * 16 + 16);
        const scale = Math.hypot(m[4], m[5], m[6]);
        places.set([m[12], m[13], m[14], Math.atan2(m[8], m[10]), scale], copy * 5);
        colors.set(mesh.instanceColor.array.subarray(i * 3, i * 3 + 3), copy * 3);
      });
    all[name] = {
      count,
      places: Buffer.from(places.buffer).toString('base64'),
      colors: Buffer.from(colors.buffer).toString('base64'),
    };
  }
  await Bun.write(`${RAW}/nature-places.json`, JSON.stringify(all));
  console.log(
    Object.entries(all)
      .map(([name, { count }]) => `${name} ${count}`)
      .join(', '),
  );
}
process.exit();
