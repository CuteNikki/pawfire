// bun tools/bakery/things.ts: converts everything made by hand that is the same on every island, once, out of Pawfire's own code.
// Writes build/bake/things/*.bin and *.json, which tools/bakery/things.gd turns into made/things/*.res.
// Pictures are drawn by pictures.ts, from what was drawn on the canvases here.
import { mkdirSync, rmSync } from 'node:fs';

const PAWFIRE = `${import.meta.dir}/../../../..`;
const G = `${import.meta.dir}/original/game`;
const OUT = `${import.meta.dir}/../../build/bake/things`;
rmSync(OUT, { recursive: true, force: true });
mkdirSync(OUT, { recursive: true });

/** Remembers what is drawn on a canvas, to do it again in a browser. */
type Step = [kind: 'set' | 'call' | 'gradient' | 'stop', name: string, ...values: unknown[]];
function makeCanvas() {
  const steps: Step[] = [];
  let gradients = 0;
  const known = (value: any) => (value?.isGradient ? { gradient: value.id } : value);
  const canvas: any = { width: 0, height: 0, style: {}, steps };
  const context = new Proxy({ canvas } as any, {
    get(target, name: string) {
      if (name in target) return target[name];
      if (name === 'measureText') return (text: string) => ({ width: text.length * 50 });
      if (/^create.*Gradient$/.test(name))
        return (...values: number[]) => {
          const id = gradients++;
          steps.push(['gradient', name, id, ...values]);
          return {
            isGradient: true,
            id,
            addColorStop: (at: number, color: string) => steps.push(['stop', String(id), at, color]),
          };
        };
      return (...values: unknown[]) => void steps.push(['call', name, ...values.map(known)]);
    },
    set(_, name: string, value) {
      steps.push(['set', name, known(value)]);
      return true;
    },
  });
  canvas.getContext = () => context;
  return canvas;
}
Reflect.set(globalThis, 'document', {
  createElement: (kind: string) =>
    kind === 'canvas' ? makeCanvas() : { style: {}, append() {}, classList: { add() {}, toggle() {} } },
});

const THREE = await import(`${import.meta.dir}/../node_modules/three`);
const { mergeVertices } = await import(
  `${import.meta.dir}/../node_modules/three/examples/jsm/utils/BufferGeometryUtils.js`
);
const { MeshoptSimplifier } = await import(
  `${import.meta.dir}/../node_modules/three/examples/jsm/libs/meshopt_simplifier.module.js`
);
await MeshoptSimplifier.ready;
const shared = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
const { landOf, EVERYONES_CAMP, Land } = shared;
const at = (name: string) => import(`${G}/${name}.ts`);
const { moveTo } = await at('here');
moveTo(landOf(EVERYONES_CAMP));
const { joinCorners } = await at('join-corners');
const { isLineMaterial } = await at('toon');
const { outside, CLEARS } = await at('outside');

const air = { time: { value: 0 }, pushes: { value: [] }, sight: { value: new THREE.Vector3() } };

/** What the shader does with a corner: see game/island/thing.gdshaderinc, which has the same list. */
const KINDS = [
  'snowy',
  'bare',
  'snowy floor',
  'stays',
  'snowy tent',
  'shines',
  'line',
  'line floor',
  'line tent',
  'line stays',
  'glows',
  'glimmers',
  'snowy stays',
  'coals',
  'cloth',
  'back wall',
  'picture',
  'snowy glimmers',
  'capped',
  'shines stays',
  'gleams',
  'flag',
  'grin',
  'ghost',
  'writing',
  'bare floor',
];
/** The widest line there is, which 1 stands for. */
const WIDEST = 0.02;
/** How far off the finest shape and those further away may be, in metres. The last ones are the same as in Pawfire's detail.ts. */
const FINEST = 0.0015;
/** The same for what only stands there in one season, where nobody gets as close to all of it. */
const FESTIVE = { finest: 0.003 };
/** For what's made of many balloons, */
const MANY = { finest: 0.009 };
/** and for what flies. */
const FLYING = { finest: 0.006 };
const ERRORS = [0.005, 0.015, 0.04, 0.15];
const SHADOW_ERROR = 0.015;
const LOOKS = { normal: 0.1, color: 0.3, uv: 1 };

interface Part {
  places: number[];
  normals: number[];
  colors: number[];
  uvs: number[];
  /** Four more numbers for what moves by itself. */
  more: number[];
  index: number[];
  lods: number[][];
}
const empty = (): Part => ({
  places: [],
  normals: [],
  colors: [],
  uvs: [],
  more: [],
  index: [],
  lods: ERRORS.map(() => []),
});

/** The same triangles with fewer of them, off by no more than `error` metres. */
function simpler(
  index: Uint32Array,
  position: Float32Array,
  seen: { array: Float32Array; size: number; weight: number }[],
  error: number,
): Uint32Array {
  if (index.length < 60 * 3) return index;
  const flags = ['LockBorder', 'ErrorAbsolute'];
  if (!seen.length) return MeshoptSimplifier.simplify(index, position, 3, 0, error, flags)[0];
  const corners = position.length / 3;
  const each = seen.reduce((sum, { size }) => sum + size, 0);
  const values = new Float32Array(corners * each);
  let start = 0;
  for (const { array, size } of seen) {
    for (let i = 0; i < corners; i++)
      for (let k = 0; k < size; k++) values[i * each + start + k] = array[i * size + k]!;
    start += size;
  }
  const scale = MeshoptSimplifier.getScale(position, 3);
  const weights = seen.flatMap(({ size, weight }) => Array(size).fill(weight / scale));
  return MeshoptSimplifier.simplifyWithAttributes(index, position, 3, values, each, weights, null, 0, error, flags)[0];
}

/** What a material does, as the number of its kind, and the color it has all over. */
function kindOf(material: any): {
  kind: string;
  color: any;
  flip: boolean;
  double: boolean;
  isLine: boolean;
  width: number;
  same: boolean;
} {
  const key: string = Object.hasOwn(material, 'customProgramCacheKey') ? material.customProgramCacheKey() : '';
  const steep = /snowy-([\d.]+)/.exec(key)?.[1];
  const closest = /see-through-([\d.]+)/.exec(key)?.[1];
  const isLine = isLineMaterial(material) || material.defines?.LINE_WIDTH;
  const base = {
    color: material.color,
    double: material.side === THREE.DoubleSide,
    same: key.includes('both-sides'),
    flip: false,
    isLine: Boolean(isLine),
    width: Number(material.defines?.LINE_WIDTH ?? 0),
  };
  const give = (names: Record<string, string>) => {
    const name = names[closest ?? 'none'];
    if (!name) throw new Error(`A new kind: ${key} ${isLine}`);
    return { ...base, kind: name };
  };
  if (isLine) return give({ '0.15': 'line', '1': 'line floor', '0.05': 'line tent', none: 'line stays' });
  if (key.includes('snow-capped')) return { ...base, kind: 'capped' };
  if (material.type === 'MeshBasicMaterial') return give({ '0.5': 'shines', none: 'shines stays' });
  const glow = material.emissiveIntensity;
  const glows = material.emissive && material.emissive.getHex() !== 0 && !material.map;
  if (glows) return { ...base, kind: glow === 0.55 ? 'glows' : steep ? 'snowy glimmers' : 'glimmers' };
  // How steep snow lies on the cloth of a tent, and on its sticks, ropes and flaps: see KINDS in game/island/thing.gdshaderinc
  if (steep === '0') return { ...base, kind: 'cloth' };
  if (steep === '0.25') return give({ '0.12': 'snowy tent' });
  if (steep) return give({ '0.5': 'snowy', '1': 'snowy floor', none: 'snowy stays' });
  return give({ '0.5': 'bare', '1': 'bare floor', '0.12': 'snowy tent', none: 'stays' });
}

/** Which of the tents is being made. */
let style = 0;
type MoreOf = (mesh: any, spot: [number, number, number], isBehind: boolean) => [number, number, number, number];
/** Adds a mesh to a part, where it stands in its thing. */
function add(part: Part, mesh: any, kindName?: string, finest = FINEST, moreOf?: MoreOf) {
  const found = kindOf(mesh.material);
  const kind = KINDS.indexOf(kindName ?? found.kind);
  if (kind < 0) throw new Error(`No kind ${kindName}`);
  let geometry = mesh.geometry.clone();
  for (const name of Object.keys(geometry.attributes))
    if (!['position', 'normal', 'color', 'uv', 'fold', 'cap'].includes(name)) geometry.deleteAttribute(name);
  const usesUv = ['cloth', 'back wall', 'picture', 'grin'].includes(kindName ?? '');
  if (!usesUv) geometry.deleteAttribute('uv');
  if (geometry.index) geometry = geometry.toNonIndexed();
  geometry = joinCorners(geometry) ?? geometry;
  geometry.applyMatrix4(mesh.matrixWorld);
  const position = Float32Array.from(geometry.getAttribute('position').array);
  const normal = Float32Array.from(geometry.getAttribute('normal').array);
  const count = position.length / 3;
  const own = geometry.getAttribute('color');
  const fold = geometry.getAttribute('fold');
  const cap = geometry.getAttribute('cap');
  const uv = geometry.getAttribute('uv');
  const color = new Float32Array(count * 3);
  const scale = mesh.getWorldScale(new THREE.Vector3()).x;
  for (let i = 0; i < count; i++) {
    if (found.isLine) color[i * 3] = (found.width * scale * (1 - (fold?.getX(i) ?? 0))) / WIDEST;
    else if (kindName === 'picture') color[i * 3] = layerOf(mesh.material);
    else if (kindName === 'cloth' || kindName === 'back wall') color[i * 3] = style;
    else {
      const paint = found.color ?? new THREE.Color(1, 1, 1);
      const isPainted = own && mesh.material.vertexColors;
      color.set(
        [
          paint.r * (isPainted ? own.getX(i) : 1),
          paint.g * (isPainted ? own.getY(i) : 1),
          paint.b * (isPainted ? own.getZ(i) : 1),
        ],
        i * 3,
      );
    }
  }
  const uvs = new Float32Array(count * 2);
  if (usesUv && uv) uvs.set(uv.array);
  // Pictures begin at their top in Godot
  if (kindName === 'picture' || kindName === 'grin')
    for (let i = 0; i < count; i++) uvs[i * 2 + 1] = 1 - uvs[i * 2 + 1]!;
  if (cap) for (let i = 0; i < count; i++) uvs[i * 2] = cap.getX(i);
  const seen = [
    { array: normal, size: 3, weight: LOOKS.normal },
    ...(found.isLine && !fold ? [] : [{ array: color, size: 3, weight: LOOKS.color }]),
    ...(usesUv || cap ? [{ array: uvs, size: 2, weight: LOOKS.uv }] : []),
  ];
  const all = Uint32Array.from(geometry.index.array);
  const fine = simpler(all, position, seen, finest);
  const lods = ERRORS.map((error) => simpler(all, position, seen, error));
  // Only the corners that are left
  const places = new Map<number, number>();
  const put = (corner: number, isBehind: boolean) => {
    const key = corner * 2 + Number(isBehind);
    let place = places.get(key);
    if (place === undefined) {
      place = part.places.length / 3;
      places.set(key, place);
      const way = isBehind && !found.same ? -1 : 1;
      part.places.push(...position.subarray(corner * 3, corner * 3 + 3));
      part.normals.push(...normal.subarray(corner * 3, corner * 3 + 3).map((one) => one * way));
      part.colors.push(...color.subarray(corner * 3, corner * 3 + 3), kind);
      part.uvs.push(uvs[corner * 2]!, uvs[corner * 2 + 1]!);
      const spot = [...position.subarray(corner * 3, corner * 3 + 3)] as [number, number, number];
      if (moreOf) part.more.push(...moreOf(mesh, spot, isBehind));
    }
    return place;
  };
  const write = (from: Uint32Array, into: number[]) => {
    // Three.js and Godot see the front of a triangle from different sides, and lines are inside out
    for (let i = 0; i < from.length; i += 3) {
      const [a, b, c] = [from[i]!, from[i + 1]!, from[i + 2]!];
      if (found.isLine) into.push(put(a, false), put(b, false), put(c, false));
      else into.push(put(a, false), put(c, false), put(b, false));
      if (found.double && !found.isLine) into.push(put(a, true), put(b, true), put(c, true));
    }
  };
  write(fine, part.index);
  // Never more than there are closer up
  let last = fine;
  lods.forEach((less, i) => {
    if (less.length < last.length) last = less;
    write(last, part.lods[i]!);
  });
}

/** How thick the shadows of sheets are to either side, in metres. */
const SHEET = 0.04;

/** What the shadow of a thing is made of. */
function cast(shadow: { places: number[]; index: number[] }, mesh: any) {
  const line = mesh.children.find((child: any) => child.isMesh && isLineMaterial(child.material));
  const hard = !mesh.geometry.index && line;
  let shape = (hard ? line.geometry : mesh.geometry).clone();
  for (const name of Object.keys(shape.attributes)) if (name !== 'position') shape.deleteAttribute(name);
  shape = mergeVertices(shape, 1e-4).applyMatrix4(mesh.matrixWorld);
  shape.computeVertexNormals();
  const position = Float32Array.from(shape.getAttribute('position').array);
  const normal = shape.getAttribute('normal').array;
  const less = simpler(Uint32Array.from(shape.index.array), position, [], SHADOW_ERROR);
  // Only sides away from the sun cast shadows. Sheets that can be seen from both have two of them, each a little past the sheet, for
  // the side in the light to have none on it.
  const sides = mesh.material.side === THREE.DoubleSide ? [SHEET, -SHEET] : [0];
  for (const off of sides) {
    const places = new Map<number, number>();
    for (let i = 0; i < less.length; i += 3) {
      const corners = off < 0 ? [less[i]!, less[i + 1]!, less[i + 2]!] : [less[i]!, less[i + 2]!, less[i + 1]!];
      for (const corner of corners) {
        let place = places.get(corner);
        if (place === undefined) {
          place = shadow.places.length / 3;
          places.set(corner, place);
          for (let axis = 0; axis < 3; axis++)
            shadow.places.push(position[corner * 3 + axis]! + normal[corner * 3 + axis]! * off);
        }
        shadow.index.push(place);
      }
    }
  }
}

/** The pictures of a season, each a layer of one picture. */
let layers: any[] = [];
function layerOf({ map, emissiveMap }: any) {
  let layer = layers.findIndex((one) => one.map === map);
  if (layer < 0) layer = layers.push({ map, emissiveMap }) - 1;
  return layer;
}
const stepsOf = (picture: any) =>
  picture && { width: picture.image.width, height: picture.image.height, steps: picture.image.steps };
/** Writes down what's on them, for tools/bakery/pictures.ts. */
async function savePictures(name: string) {
  const all = layers.map(({ map, emissiveMap }) => ({ map: stepsOf(map), shines: stepsOf(emissiveMap) }));
  await Bun.write(`${OUT}/${name}.pictures.json`, JSON.stringify(all));
  layers = [];
}

const report: string[] = [];
type Entry = {
  name: string;
  at: number;
  corners: number;
  index: number;
  lods: number[];
  hasUv: boolean;
  hasMore: boolean;
  castCorners: number;
  castIndex: number;
};
/** One file for each set of things. */
class Shelf {
  private entries: Entry[] = [];
  private bytes: Uint8Array[] = [];
  /** What else the game needs to know about them. */
  about: Record<string, unknown> = {};
  constructor(private name: string) {}

  private get size() {
    return this.bytes.reduce((sum, { length }) => sum + length, 0);
  }
  private push(array: Float32Array | Uint32Array | Uint16Array) {
    this.bytes.push(new Uint8Array(array.buffer.slice(0)));
  }

  /** `pick` tells the kind of a mesh, or null to leave it out. */
  put(
    name: string,
    root: any,
    pick: (mesh: any) => string | null | undefined = () => undefined,
    { finest, more }: { finest?: number; more?: MoreOf } = {},
  ) {
    root.updateWorldMatrix(true, true);
    const at = this.size;
    const [part, shadow] = [empty(), { places: [] as number[], index: [] as number[] }];
    root.traverse((mesh: any) => {
      if (!mesh.isMesh) return;
      const kind = pick(mesh);
      if (kind === null) return;
      add(part, mesh, kind, finest, more);
      if (mesh.castShadow) cast(shadow, mesh);
    });
    // Close enough to the real ones, and far easier to pack
    const round = (values: number[], steps: number) =>
      Float32Array.from(values, (value) => Math.round(value * steps) / steps);
    const hasUv = part.uvs.some((one) => one !== 0);
    this.push(round(part.places, 4096));
    this.push(round(part.normals, 100));
    this.push(Uint16Array.from(part.colors, THREE.DataUtils.toHalfFloat));
    if (hasUv) this.push(round(part.uvs, 8192));
    const hasMore = part.more.length > 0;
    if (hasMore) this.push(Float32Array.from(part.more));
    this.push(Uint32Array.from(part.index));
    // Those that don't save anything are left out
    const lods: number[][] = [];
    let before = part.index.length;
    part.lods.forEach((lod) => {
      const isWorth = lod.length < before * 0.85;
      lods.push(isWorth ? lod : []);
      if (isWorth) before = lod.length;
    });
    for (const lod of lods) this.push(Uint32Array.from(lod));
    this.push(round(shadow.places, 1024));
    this.push(Uint32Array.from(shadow.index));
    this.entries.push({
      name,
      at,
      corners: part.places.length / 3,
      index: part.index.length,
      lods: lods.map(({ length }) => length),
      hasUv,
      hasMore,
      castCorners: shadow.places.length / 3,
      castIndex: shadow.index.length,
    });
    report.push(
      `${this.name}/${name}: ${part.index.length / 3} triangles, ${lods.map(({ length }) => length / 3).join(' ')}, shadow ${shadow.index.length / 3}`,
    );
  }

  async save() {
    await Bun.write(`${OUT}/${this.name}.bin`, Buffer.concat(this.bytes));
    await Bun.write(
      `${OUT}/${this.name}.json`,
      JSON.stringify({ errors: ERRORS, entries: this.entries, about: this.about }),
    );
  }
}

const group = (...parts: any[]) => new THREE.Group().add(...parts);
const usual = (root: any) => outside(root, air, CLEARS.usual);
const land = new Land(landOf(EVERYONES_CAMP));

// ---------------------------------------------------------------- What stands on every island
{
  const shelf = new Shelf('island');
  const { makeCampfire, COALS } = await at('campfire');
  const { root: fire, coals } = makeCampfire();
  // Fires don't go through `outside`: no snow, and nothing gives way
  coals.color.copy(COALS.hot);
  shelf.put('campfire', fire, (mesh) => (mesh.material === coals ? 'coals' : undefined));

  const { makeLog } = await at('wood');
  for (let i = 0; i < 36; i++) shelf.put(`log ${i}`, usual(group(makeLog(i))));

  const { makeTent } = await at('tent');
  for (let i = 0; i < 4; i++) {
    style = i;
    const tent = usual(makeTent(air, i));
    const [cloth, back] = tent.children;
    // Without it the sun would shine through onto the bed
    back.castShadow = true;
    shelf.put(`tent ${i}`, tent, (mesh) => (mesh === cloth ? 'cloth' : mesh === back ? 'back wall' : undefined));
  }

  const { makeShelter } = await at('shelter');
  // As they come on everyone's island: only the shades of their planks change with the number
  const shelters = land.props.filter(({ kind }: any) => kind === 'shelter');
  const kinds = [0, 1, 2, 3, 4];
  const { PROP_KINDS } = shared;
  for (const shape of kinds) {
    const index = Math.max(
      0,
      shelters.findIndex((prop: any) => prop.shape === shape),
    );
    shelf.put(
      `shelter ${shape}`,
      outside(makeShelter(index, { shape }), air, PROP_KINDS.shelter.floor ? CLEARS.floors : CLEARS.usual),
    );
  }

  const { makeRack } = await at('floatie');
  shelf.put('rack', usual(makeRack()));
  const { makeOldTree, makeStone, makeWreck, makeLighthouse } = await at('spots');
  shelf.put('old tree', usual(makeOldTree()));
  for (let i = 0; i < 9; i++) shelf.put(`stone ${i}`, usual(makeStone({ shape: i })));
  shelf.put('wreck', usual(makeWreck(0)));
  shelf.put('lighthouse', usual(makeLighthouse()), (mesh) => (mesh.material.transparent ? null : undefined));
  const { makeTable, makeBoard } = await at('table');
  for (let i = 0; i < 4; i++) shelf.put(`table ${i}`, usual(makeTable(i)));
  for (const game of ['ticTacToe', 'connectFour', 'checkers', 'chess']) shelf.put(`board ${game}`, makeBoard(game));
  await shelf.save();
}

// ---------------------------------------------------------------- What moves or shines on every island
{
  const shelf = new Shelf('moving');
  const { Buoys } = await at('floatie');
  const buoys = new Buoys();
  const { near, far } = (buoys as any).shapes;
  const material = buoys.mesh.material;
  shelf.put('buoy near', new THREE.Mesh(near, material));
  shelf.put('buoy far', new THREE.Mesh(far, material));
  const { makeLighthouse, Spots } = await at('spots');
  shelf.put('glass', makeLighthouse().children[1], () => 'shines stays');
  // The beams are only on an island with a lighthouse, which everyone's has
  const [beams] = (new Spots(air) as any).beams;
  shelf.put('beams', new THREE.Mesh(beams.geometry, new THREE.MeshBasicMaterial()), () => 'shines stays', {
    finest: 0,
  });
  shelf.put('bulb', new THREE.Mesh(new THREE.SphereGeometry(1, 10, 8), new THREE.MeshBasicMaterial()), () => 'shines', {
    finest: 0,
  });
  await shelf.save();
}

// ---------------------------------------------------------------- What only stands there in one season
const { FESTIVITIES } = await at('festive/index');
const { Extras } = shared;
const extras = new Extras(land);
const nowhere = (kind: string, shape = 0) => ({ kind, x: 0, y: 0, z: 0, rotation: 0, scale: 1, radius: 1, shape });
const made = (season: string, kind: string) => usual(FESTIVITIES[season].make[kind](nowhere(kind), air));
/** Those with a picture on them. */
const pictured = (mesh: any) =>
  mesh.isMesh && mesh.material.map ? (mesh.material.transparent ? null : 'picture') : undefined;
/** What moves in a season, without where it is. */
const movingOf = (season: string) => [...FESTIVITIES[season].moving(extras.in(season))];
/** The small lights on something, seen from where it stands. */
const lightsOf = (season: string, kind: string) =>
  FESTIVITIES[season].bulbs([nowhere(kind)]).map(({ at: { x, y, z }, color, size, glow, faces }: any) => ({
    at: [x, y, z],
    color,
    size: size < 0.01 ? 0 : size,
    glow,
    faces: Boolean(faces),
  }));
/** A bunch of balloons, in the middle of the world. Each corner knows which one it's of, and how far that leans. */
async function balloons(shelf: Shelf, season: string) {
  const bunch: any = [...FESTIVITIES[season].moving([nowhere('balloons')])].at(-1);
  // As it's put together, before it sways
  usual(bunch.root);
  const whose = new Map<any, [number, number, number, number]>();
  bunch.swaying.forEach(({ object, aside, ahead }: any, i: number) =>
    object.traverse((one: any) => whose.set(one, [aside, ahead, i, 1])),
  );
  const paints = new Map<any, any>();
  bunch.root.traverse((mesh: any) => {
    if (!mesh.isMesh || !mesh.material.transparent) return;
    // Where light falls on it, over the color of the balloon
    paints.set(mesh, true);
    const color = mesh.parent.children[0].material.color;
    mesh.material = new THREE.MeshBasicMaterial({ color: color.clone().multiplyScalar(0.8) });
  });
  shelf.put('balloons', bunch.root, (mesh) => (paints.has(mesh) ? 'gleams' : undefined), {
    ...FESTIVE,
    more: (mesh) => whose.get(mesh) ?? [0, 0, 0, 0],
  });
}

{
  const shelf = new Shelf('christmas');
  shelf.put('snowman', made('winter', 'snowman'), undefined, FESTIVE);
  shelf.put('snowman party', made('newyear', 'snowman'), undefined, FESTIVE);
  const tree = made('christmas', 'christmasTree');
  // The pine has snow of its own kind on it
  shelf.put('christmasTree', group(...tree.children.slice(1)), undefined, FESTIVE);
  shelf.put('christmasTree green', made('christmas', 'christmasTree').children[0], () => 'capped', { finest: 0 });
  shelf.put('cane', made('christmas', 'cane'), undefined, FESTIVE);
  shelf.about = { lights: { christmasTree: lightsOf('christmas', 'christmasTree') } };
  await shelf.save();
}
{
  const shelf = new Shelf('valentines');
  shelf.put('heart', made('valentines', 'heart'), undefined, MANY);
  shelf.put('heartPole', made('valentines', 'heartPole'), undefined, FESTIVE);
  const [hearts] = movingOf('valentines') as any[];
  shelf.put('small heart', new THREE.Mesh(hearts.root.geometry, new THREE.MeshToonMaterial()), () => 'stays', {
    finest: 0.02,
  });
  await balloons(shelf, 'valentines');
  shelf.about = { lights: { heart: lightsOf('valentines', 'heart') } };
  await shelf.save();
}
{
  const shelf = new Shelf('easter');
  const [hidden, hanging] = movingOf('easter') as any[];
  // For their pictures to be in the right order
  hanging.eggs.slice(0, 5).forEach((egg: any) => layerOf(egg.material));
  // Not where the first one hangs
  hanging.eggs[0].position.set(0, 0, 0);
  hanging.eggs[0].rotation.set(0, 0, 0);
  shelf.put('egg', usual(hanging.eggs[0]), (mesh) => (mesh.material.map ? 'picture' : undefined));
  const plain = (geometry: any) => new THREE.Mesh(geometry, hanging.eggs[0].material);
  const { SphereGeometry } = THREE;
  shelf.put('hidden egg', plain(hidden.eggs[0].geometry), () => 'picture', { finest: 0 });
  const small = new SphereGeometry(0.15, 8, 6);
  const [position, normal] = [small.getAttribute('position'), small.getAttribute('normal')];
  for (let i = 0; i < position.count; i++) {
    // As in easter.ts
    const up = position.getY(i) / 0.15;
    const slim = 1 - 0.13 * up - 0.05 * Math.max(0, up);
    position.setXYZ(i, position.getX(i) * slim, position.getY(i) * 1.3, position.getZ(i) * slim);
    const way = new THREE.Vector3().fromBufferAttribute(normal, i);
    normal.setXYZ(
      i,
      ...way
        .setY(way.y / 1.3 + 0.13)
        .normalize()
        .toArray(),
    );
  }
  shelf.put('hidden egg simple', plain(small), () => 'picture', { finest: 0 });
  shelf.put('eggBasket', made('easter', 'eggBasket'), pictured, FESTIVE);
  shelf.put('ribbonPole', made('easter', 'ribbonPole'), pictured, FESTIVE);
  shelf.put('eggTree', made('easter', 'eggTree'), undefined, FESTIVE);
  // Where the eggs hang, seen from the foot of their tree, and how far down
  const [, atHome] = [...FESTIVITIES.easter.moving([nowhere('eggTree')])] as any[];
  shelf.about = { hanging: atHome.hanging.all.map(({ from: { x, y, z }, length }: any) => [x, y, z, length]) };
  await savePictures('easter');
  await shelf.save();
}
{
  const shelf = new Shelf('pride');
  shelf.put('arch', made('pride', 'arch'), undefined, MANY);
  shelf.put('flagPole', made('pride', 'flagPole'));
  await balloons(shelf, 'pride');
  // The flags, with each stripe as rows of its own: two on each of four poles
  const flags: any = movingOf('pride')[0];
  const all = flags.root.children;
  for (let pole = 0; pole < 4; pole++) {
    const both = all.slice(pole * 2, pole * 2 + 2).map((flag: any) => {
      const stripes = flag.material.map.image.steps.reduce((found: any[], step: any) => {
        if (step[1] === 'fillStyle') found.push({ color: step[2] });
        if (step[1] === 'fillRect') Object.assign(found.at(-1), { from: step[3] / 512, to: (step[3] + step[5]) / 512 });
        return found;
      }, []);
      const [wide, high, start] = [1.2, 0.74, 0.06];
      const [columns, places, normals, colors, index]: [number, number[], number[], number[], number[]] = [
        22,
        [],
        [],
        [],
        [],
      ];
      for (const { color, from, to } of stripes) {
        const paint = new THREE.Color(color);
        const rows = Math.max(1, Math.round((to - from) * 6));
        const first = places.length / 3;
        for (let row = 0; row <= rows; row++)
          for (let column = 0; column <= columns; column++) {
            places.push(start + (column / columns) * wide, -(from + ((to - from) * row) / rows) * high, 0);
            normals.push(0, 0, 1);
            colors.push(paint.r, paint.g, paint.b);
          }
        for (let row = 0; row < rows; row++)
          for (let column = 0; column < columns; column++) {
            const a = first + row * (columns + 1) + column;
            const c = a + columns + 1;
            index.push(a, c, a + 1, c, c + 1, a + 1);
          }
      }
      const cloth = new THREE.BufferGeometry();
      for (const [name, values] of Object.entries({ position: places, normal: normals, color: colors }))
        cloth.setAttribute(name, new THREE.Float32BufferAttribute(values, 3));
      cloth.setIndex(index);
      const mesh = new THREE.Mesh(cloth, new THREE.MeshToonMaterial({ vertexColors: true, side: THREE.DoubleSide }));
      mesh.castShadow = true;
      mesh.position.y = flag.position.y - extras.in('pride').find(({ kind }: any) => kind === 'flagPole').y;
      return mesh;
    });
    const pair = group(...both);
    // Each corner knows where it is on its own flag, and on which side of it
    shelf.put(`flags ${pole}`, pair, () => 'flag', {
      finest: 0,
      more: (mesh, [px, py], isBehind) => [px, py - mesh.position.y, isBehind ? -1 : 1, 0],
    });
  }
  await shelf.save();
}
{
  const shelf = new Shelf('halloween');
  const isGrin = (mesh: any) => mesh.isMesh && mesh.material.transparent;
  const pick = (mesh: any) => (isGrin(mesh) ? null : pictured(mesh));
  shelf.put('pumpkins', made('halloween', 'pumpkins'), pick, FESTIVE);
  shelf.put('lanternPole', made('halloween', 'lanternPole'), pick, FESTIVE);
  const tree = made('halloween', 'grinningTree');
  const grin = tree.children.find(isGrin);
  shelf.put('grinningTree', tree, pick, FESTIVE);
  shelf.put('grin', group(grin), () => 'grin');
  const [ghosts, bats] = movingOf('halloween') as any[];
  const ghost = ghosts.root.children[0];
  ghost.position.set(0, 0, 0);
  const sheet = ghost.children[0].material;
  shelf.put('ghost', ghost, (mesh) => (mesh.material === sheet ? 'ghost' : undefined), FESTIVE);
  shelf.put(
    'bat',
    new THREE.Mesh(bats.root.geometry, new THREE.MeshToonMaterial({ vertexColors: true, side: THREE.DoubleSide })),
    () => 'stays',
    FLYING,
  );
  shelf.about = {
    lights: { lanternPole: lightsOf('halloween', 'lanternPole'), grinningTree: lightsOf('halloween', 'grinningTree') },
  };
  await savePictures('halloween');
  await Bun.write(`${OUT}/grin.pictures.json`, JSON.stringify([{ map: stepsOf(grin.material.map) }]));
  await shelf.save();
}

await Bun.write(`${OUT}/report.txt`, report.join('\n'));
console.log(report.join('\n'));
process.exit();
