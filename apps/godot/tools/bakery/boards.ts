// bun tools/bakery/boards.ts: converts the boards and pieces of the games at tables, once, out of Pawfire's own code. Writes
// build/bake/boards.json, which tools/bakery/boards.gd turns into made/boards/boards.res.
import { mkdirSync } from 'node:fs';

const PAWFIRE = `${import.meta.dir}/../../../..`;
const G = `${import.meta.dir}/original/game`;
const OUT = `${import.meta.dir}/../../build/bake`;
mkdirSync(OUT, { recursive: true });

// Some of what comes along draws pictures right away, which nobody looks at here
Reflect.set(globalThis, 'document', { createElement: () => ({ getContext: () => null, style: {}, append() {} }) });

const THREE = await import(`${import.meta.dir}/../node_modules/three`);
const { MeshoptSimplifier } = await import(
  `${import.meta.dir}/../node_modules/three/examples/jsm/libs/meshopt_simplifier.module.js`
);
await MeshoptSimplifier.ready;
const at = (name: string) => import(`${G}/${name}.ts`);
const { moveTo } = await at('here');
const { landOf, EVERYONES_CAMP, RULES, TABLE } = await import(`${PAWFIRE}/packages/shared/src/index.ts`);
moveTo(landOf(EVERYONES_CAMP));
const { PieceMaker } = await at('pieces');
const { makeBoard, fineLine, CELLS, RACK } = await at('table');
const { joinCorners } = await at('join-corners');
const { isLine, outlined } = await at('toon');

/** What a corner is of: see game/boards/piece.gdshader, which has the same. */
const KINDS = { own: 0, painted: 1, line: 2 };
/** How far off they may be, in metres: right in front of those who play, and from further away. */
const ERRORS = { fine: 0.0005, coarse: 0.002 };
const BOARD_ERROR = 0.0005;
/** How many corners a hole of the rack has, half as many as in Pawfire. */
const HOLES = { fine: 14, coarse: 8 };
const SHADOW_HOLES = 0.6;
const LOOKS = { normal: 0.012, color: 1 };
/** Further away than that, how round something looks matters less. */
const ROUGH = 0.2;
/** Below this many triangles there's nothing to save. */
const FEW = 60;

interface Shape {
  places: number[];
  normals: number[];
  /** Red, green, blue and which kind it is. */
  paints: number[];
  index: number[];
}

function simpler(
  index: Uint32Array,
  position: Float32Array,
  seen: { array: Float32Array; weight: number }[],
  error: number,
): Uint32Array {
  if (index.length < FEW * 3) return index;
  const corners = position.length / 3;
  const each = seen.length * 3;
  const values = new Float32Array(corners * each);
  seen.forEach(({ array }, k) => {
    for (let i = 0; i < corners; i++) values.set(array.subarray(i * 3, i * 3 + 3), i * each + k * 3);
  });
  const scale = MeshoptSimplifier.getScale(position, 3);
  const weights = seen.flatMap(({ weight }) => Array(3).fill(weight / scale));
  return MeshoptSimplifier.simplifyWithAttributes(index, position, 3, values, each, weights, null, 0, error, [
    'ErrorAbsolute',
  ])[0];
}

/** Everything below `root` as one shape, along with its lines. `own` is the color that comes from whose piece it is. */
function shapeOf(root: any, error: number, own?: any): Shape {
  const shape: Shape = { places: [], normals: [], paints: [], index: [] };
  root.updateWorldMatrix(true, true);
  root.traverse((mesh: any) => {
    if (!mesh.isMesh) return;
    let geometry = mesh.geometry.clone();
    for (const name of Object.keys(geometry.attributes))
      if (!['position', 'normal', 'color'].includes(name)) geometry.deleteAttribute(name);
    geometry = joinCorners(geometry) ?? geometry;
    geometry.applyMatrix4(mesh.matrixWorld);
    const position = Float32Array.from(geometry.getAttribute('position').array);
    const normal = Float32Array.from(geometry.getAttribute('normal').array);
    const count = position.length / 3;
    const line = isLine(mesh);
    const colors = geometry.getAttribute('color');
    const { color: whole, vertexColors } = mesh.material;
    const color = new Float32Array(count * 3);
    for (let i = 0; i < count; i++)
      color.set(vertexColors ? [colors.getX(i), colors.getY(i), colors.getZ(i)] : [whole.r, whole.g, whole.b], i * 3);
    const all = Uint32Array.from(geometry.index.array);
    const less = simpler(
      all,
      position,
      [
        { array: normal, weight: LOOKS.normal * (error === ERRORS.coarse ? ROUGH : 1) },
        { array: color, weight: line ? 0 : LOOKS.color },
      ],
      error,
    );
    const places = new Map<number, number>();
    const put = (corner: number) => {
      let place = places.get(corner);
      if (place === undefined) {
        place = shape.places.length / 3;
        places.set(corner, place);
        const from = corner * 3;
        shape.places.push(...position.subarray(from, from + 3));
        shape.normals.push(...normal.subarray(from, from + 3));
        const [r, g, b] = color.subarray(from, from + 3) as unknown as [number, number, number];
        const isOwn = own && Math.abs(own.r - r) + Math.abs(own.g - g) + Math.abs(own.b - b) < 0.01;
        if (line) shape.paints.push(0, 0, 0, KINDS.line);
        else if (isOwn) shape.paints.push(1, 1, 1, KINDS.own);
        else shape.paints.push(r, g, b, KINDS.painted);
      }
      return place;
    };
    // Three.js and Godot see the front of a triangle from different sides, and lines are inside out
    for (let i = 0; i < less.length; i += 3) {
      const three = line ? [less[i]!, less[i + 1]!, less[i + 2]!] : [less[i]!, less[i + 2]!, less[i + 1]!];
      shape.index.push(...three.map(put));
    }
  });
  return shape;
}

const maker = new PieceMaker();
/** The second bar of a cross goes this far down, as where both are at the same height the light of a fire would count twice. */
const LOWER = 0.0008;
function lower(geometry: any) {
  const position = geometry.getAttribute('position');
  const isDone = geometry.userData.isLower;
  for (let i = position.count / 2; !isDone && i < position.count; i++) position.setY(i, position.getY(i) - LOWER);
  geometry.userData.isLower = true;
}
const shapes: Record<string, Shape> = {};
const report = (name: string) =>
  console.log(name, shapes[name]!.index.length / 3, 'triangles', shapes[name]!.places.length / 3, 'corners');
const PIECES: [game: string, letters: string][] = [
  ['ticTacToe', 'Oo'],
  ['connectFour', 'O'],
  ['checkers', 'MK'],
  ['chess', 'PRNBQK'],
];
const FIRST: Record<string, string> = {
  ticTacToe: '#e2674a',
  connectFour: '#e2674a',
  checkers: '#f7e8c8',
  chess: '#f7e8c8',
};
for (const [game, letters] of PIECES)
  for (const letter of letters) {
    const own = new THREE.Color(letter === 'o' ? '#4f93a8' : FIRST[game]);
    for (const [how, error] of Object.entries(ERRORS)) {
      // Those of the other side are the same ones turned around, but for crosses and rings
      const piece = maker.make(game, letter);
      if (letter === 'O' && game === 'ticTacToe') lower(piece.geometry);
      const name = `${game} ${game === 'ticTacToe' ? (letter === 'O' ? 'cross' : 'ring') : letter.toLowerCase()} ${how}`;
      shapes[name] = shapeOf(piece, error, own);
      if (!shapes[name].paints.some((one, i) => i % 4 === 3 && one === KINDS.own))
        throw new Error(`${name} has nobody's color`);
      report(name);
    }
  }

/** One wall of the rack, whose holes are as round as whoever makes a shape of it wants. */
function wallOf(hole = RACK.hole) {
  const { columns, rows } = RULES.connectFour;
  const cell = CELLS.connectFour;
  const [half, bottom] = [(columns * cell) / 2 + RACK.edge, TABLE.height + RACK.feet];
  const top = bottom + rows * cell + RACK.edge;
  const wall = new THREE.Shape();
  const corner = 0.03;
  wall.moveTo(-half, bottom - RACK.edge);
  wall.lineTo(half, bottom - RACK.edge);
  wall.lineTo(half, top - corner);
  wall.quadraticCurveTo(half, top, half - corner, top);
  wall.lineTo(-half + corner, top);
  wall.quadraticCurveTo(-half, top, -half, top - corner);
  wall.closePath();
  for (let i = 0; i < columns * rows; i++) {
    const [x, y] = [((i % columns) - (columns - 1) / 2) * cell, bottom + (Math.floor(i / columns) + 0.5) * cell];
    wall.holes.push(new THREE.Path().absarc(x, y, cell * hole, 0, Math.PI * 2, true));
  }
  return wall;
}
/** Both of them, with the feet. */
function rack(corners: number) {
  const wall = wallOf();
  const thin = 0.008;
  const made = makeBoard('connectFour');
  const walls = made.children.slice(0, 2);
  made.remove(...walls);
  for (const [i, { material }] of walls.entries()) {
    const shape = new THREE.ExtrudeGeometry(wall, { depth: thin, bevelEnabled: false, curveSegments: corners / 2 });
    made.add(
      outlined(shape.translate(0, 0, (i ? 1 : -1) * (RACK.thick / 2 - thin / 2) - thin / 2), material, fineLine, true),
    );
  }
  return made;
}
// Its shadow is that of a single sheet, which the sun may see from either side. Less light comes through two walls with room
// between them, so the holes are smaller.
const sheet = new THREE.Mesh(
  new THREE.ShapeGeometry(wallOf(RACK.hole * SHADOW_HOLES), HOLES.coarse / 2),
  new THREE.MeshBasicMaterial(),
);
const behind = new THREE.Mesh(sheet.geometry.clone(), sheet.material);
const corners = behind.geometry.index.array;
for (let i = 0; i < corners.length; i += 3) [corners[i], corners[i + 1]] = [corners[i + 1], corners[i]];
const sheets = new THREE.Group().add(sheet, behind);
shapes['connectFour shadow'] = shapeOf(sheets, 0);
report('connectFour shadow');

for (const [game] of PIECES)
  for (const [how, corners] of Object.entries(HOLES)) {
    const name = `${game} board ${how}`;
    shapes[name] = shapeOf(game === 'connectFour' ? rack(corners) : makeBoard(game), BOARD_ERROR);
    report(name);
  }
// Close enough to the real ones, and far easier to pack
const round = (values: number[], steps: number) => values.map((value) => Math.round(value * steps) / steps);
for (const shape of Object.values(shapes))
  Object.assign(shape, { places: round(shape.places, 16384), normals: round(shape.normals, 64) });
await Bun.write(`${OUT}/boards.json`, JSON.stringify(shapes));
process.exit();
