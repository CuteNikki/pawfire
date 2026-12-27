import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { BED, TENT } from '@campfire/shared';

import { tube } from './loft';
import { snowless, stays } from './outside';
import { painted } from './painted';
import { seeThrough, type Air } from './scatter';
import { snowy } from './settled';
import { drawn, makeOutline, OUTLINE_WIDTH, outlined, toon } from './toon';
import { trunk } from './wood';

/** What tents are made of, and the sleeping bags in them, one after the other. */
const STYLES = [
  {
    canvas: '#ead6aa',
    seam: '#c4a878',
    trim: '#b8604a',
    patch: '#8fa67c',
    bag: '#3f7f8c',
    foot: '#2f6471',
    lining: '#f0a45c',
    mat: '#8c9a78',
  },
  {
    canvas: '#93a883',
    seam: '#71865f',
    trim: '#ead9b0',
    patch: '#d99a5b',
    bag: '#b9573f',
    foot: '#96432f',
    lining: '#f3dcb0',
    mat: '#6f8794',
  },
  {
    canvas: '#d9a066',
    seam: '#b57d45',
    trim: '#5f7f86',
    patch: '#efd9a8',
    bag: '#7a8f4e',
    foot: '#5e7038',
    lining: '#f2c879',
    mat: '#8b7a92',
  },
  {
    canvas: '#a7bcc4',
    seam: '#7f98a2',
    trim: '#c98a52',
    patch: '#e8d3a4',
    bag: '#8c5f86',
    foot: '#6f4869',
    lining: '#f0c9a0',
    mat: '#7d8f6c',
  },
] as const;
type Style = (typeof STYLES)[number];

const COLORS = { floor: '#8b7b63', rope: '#e3d3a8', peg: '#9a6f4a', pillow: '#fbf3e2' };
/** How thick the cloth is, in metres, a little more than in life for its edge to be seen. */
const CLOTH = 0.035;
/** The cloth is pegged down in this many places on each side. */
const PEGS = 5;
/** Nothing of it is left out between the camera and the player from closer than this, in metres. */
const CLOSEST = 0.12;
const LINES = { closest: 0.05, wider: 0.06 };

const { half, height, depth } = TENT;
const SLOPE = Math.hypot(half, height);
const { sin, cos, abs, sign, PI } = Math;
const smooth = THREE.MathUtils.smoothstep;
type Point = readonly [x: number, y: number, z: number];

/**
 * A spot on the cloth, `over` it from the ground on the left at 0 to that on the right at 1, and `back` from the front
 * at 1 to the back at 0. It hangs through between its poles, and is tight where it's pegged down.
 */
function clothAt(over: number, back: number, out: number) {
  const side = over < 0.5 ? -1 : 1;
  const down = abs(over * 2 - 1);
  const between = sin(back * PI);
  const pegs = (PEGS - 1) * PI * back;
  const low = smooth(down, 0.45, 1);
  // Soft over the ridge pole
  const ridge = Math.hypot(down, 0.03) - 0.03;
  const sag = -0.075 * sin(down * PI) * (0.35 + 0.65 * between) + cos(pegs * 2) * 0.018 * low + out;
  return new THREE.Vector3(
    side * half * down + (side * sag * height) / SLOPE,
    height * (1 - ridge) - 0.05 * between * (1 - down) + (sag * half) / SLOPE + abs(sin(pegs)) ** 0.8 * 0.05 * low,
    -depth + back * depth * 2,
  );
}

/** The cloth over both sides, in one piece. */
function makeCloth() {
  const [rings, corners] = [44, 96];
  const place = (part: number, turn: number) => {
    // Up and over on the outside, and back again on the inside, with the ground on both sides closed by a piece as thick as the
    // cloth. The first and the last ring close its edges.
    const ring = Math.round(part * rings);
    const back = THREE.MathUtils.clamp((ring - 1) / (rings - 2), 0, 1);
    const corner = Math.round(turn * corners) % corners;
    const outside = corner <= corners / 2;
    const over = outside ? (corner * 2) / corners : (corners - 1 - corner) / (corners / 2 - 2);
    const edge = ring === 0 || ring === rings ? 0 : CLOTH / 2;
    return { over, back, out: outside ? edge : -edge };
  };
  const cloth = tube(rings, corners, (part, turn) => {
    const { over, back, out } = place(part, 1 - turn);
    return clothAt(over, back, out);
  });
  const uv = cloth.getAttribute('uv');
  for (let i = 0; i < uv.count; i++) {
    const [ring, corner] = [Math.floor(i / (corners + 1)), i % (corners + 1)];
    const { over, back } = place(ring / rings, 1 - corner / corners);
    uv.setXY(i, over, back);
  }
  return cloth;
}

/** Stitches along a line. */
function sew(context: CanvasRenderingContext2D, color: string, points: readonly (readonly [number, number])[]) {
  context.strokeStyle = color;
  context.beginPath();
  points.forEach(([x, y], i) => (i ? context.lineTo(x, y) : context.moveTo(x, y)));
  context.stroke();
}

/** What's printed on it: strips of canvas sewn together, a band along the ridge and the ground, and where it was mended. */
function drawCloth({ canvas, seam, trim, patch }: Style, seed: number) {
  const [width, long] = [2048, 1024];
  return drawn(width, long, (context) => {
    context.fillStyle = canvas;
    context.fillRect(0, 0, width, long);
    context.lineCap = 'round';
    for (const part of [0.25, 0.5, 0.75]) {
      const y = part * long;
      context.lineWidth = 5;
      context.setLineDash([]);
      sew(context, seam, [
        [0, y],
        [width, y],
      ]);
      context.lineWidth = 3;
      context.setLineDash([12, 10]);
      for (const aside of [-13, 13])
        sew(context, seam, [
          [0, y + aside],
          [width, y + aside],
        ]);
    }
    context.fillStyle = trim;
    context.setLineDash([]);
    for (const [from, to] of [
      [0, 0.05],
      [0.465, 0.535],
      [0.95, 1],
    ] as const) {
      context.fillRect(from * width, 0, (to - from) * width, long);
    }
    context.lineWidth = 3;
    context.setLineDash([14, 11]);
    for (const at of [0.043, 0.472, 0.528, 0.957])
      sew(context, canvas, [
        [at * width, 0],
        [at * width, long],
      ]);
    // A patch over a hole
    context.save();
    context.translate((seed % 2 ? 0.27 : 0.76) * width, 0.63 * long);
    context.rotate(0.16);
    context.fillStyle = patch;
    context.setLineDash([]);
    const size = 78;
    context.fillRect(-size / 2, -size * 0.65, size, size * 1.3);
    context.lineWidth = 4;
    context.setLineDash([10, 9]);
    context.strokeStyle = COLORS.pillow;
    context.strokeRect(-size / 2 + 7, -size * 0.65 + 7, size - 14, size * 1.3 - 14);
    context.restore();
  });
}

/** The wall at its back, laced up in the middle. */
function makeBack({ canvas, seam }: Style) {
  const [rows, columns] = [12, 20];
  const wall = new THREE.PlaneGeometry(2, 1, columns, rows);
  const [position, uv] = [wall.getAttribute('position'), wall.getAttribute('uv')];
  for (let i = 0; i < position.count; i++) {
    const [aside, up] = [position.getX(i), position.getY(i) + 0.5];
    const wide = half * (1 - up) * 0.985;
    // Folds that run up to the ridge
    const folds = sin(aside * 14) * 0.02 * (1 - up) - (1 - abs(aside)) * sin(up * PI) * 0.05;
    position.setXYZ(i, aside * wide, up * height * 0.985, -depth + 0.05 + folds);
    uv.setXY(i, 0.5 + (aside * (1 - up)) / 2, up);
  }
  wall.computeVertexNormals();
  const map = drawn(512, 512, (context) => {
    context.fillStyle = canvas;
    context.fillRect(0, 0, 512, 512);
    context.strokeStyle = seam;
    context.lineWidth = 4;
    context.strokeRect(-4, 470, 520, 60);
    context.beginPath();
    context.moveTo(256, 0);
    context.lineTo(256, 512);
    for (let y = 150; y < 480; y += 34) {
      context.moveTo(244, y);
      context.lineTo(268, y + 17);
      context.moveTo(268, y);
      context.lineTo(244, y + 17);
    }
    context.stroke();
  });
  return { wall, map };
}

/** A rope from one spot to another, hanging through by `sag` metres. */
function rope(from: Point, to: Point, sag = 0, thickness = 0.011) {
  const [a, b] = [new THREE.Vector3(...from), new THREE.Vector3(...to)];
  const middle = a.clone().add(b).multiplyScalar(0.5);
  middle.y -= sag * 2;
  const line = new THREE.TubeGeometry(new THREE.QuadraticBezierCurve3(a, middle, b), 10, thickness, 6);
  return painted(line, COLORS.rope);
}

/** A peg in the ground that leans away from what pulls at it. */
function peg(x: number, z: number, awayX: number, awayZ: number) {
  const lean = new THREE.Quaternion().setFromUnitVectors(
    new THREE.Vector3(0, 1, 0),
    new THREE.Vector3(awayX * 0.45, 1, awayZ * 0.45).normalize(),
  );
  const wood = new THREE.CylinderGeometry(0.028, 0.018, 0.26, 7).translate(0, 0.05, 0).applyQuaternion(lean);
  return painted(wood.translate(x, 0, z), COLORS.peg);
}

/** Two crossed poles at either end with one between them, tied together, and the ropes that hold it all up. */
function makeFrame(seed: number, air: Air) {
  const wood: THREE.BufferGeometry[] = [];
  const ropes: THREE.BufferGeometry[] = [];
  const long = SLOPE + 0.42;
  for (const end of [-1, 1]) {
    const z = end * (depth + 0.05);
    for (const side of [-1, 1]) {
      const pole = trunk({
        length: long,
        radius: 0.045,
        seed: seed + end * 2 + side,
        taper: 0.3,
        bend: 0.02,
      });
      // From the ground beside it up past the ridge
      const way = new THREE.Vector3(-side * half, height, 0).normalize();
      pole.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(1, 0, 0), way));
      const start = new THREE.Vector3(side * (half + 0.03), -0.06, z + side * 0.035);
      pole.translate(...start.addScaledVector(way, long / 2).toArray());
      wood.push(pole);
      // A rope to either side, clear of the way in
      const [x, far] = [side * 1.5, z + end * 1.05];
      ropes.push(rope([0, height + 0.02, z], [x, 0.09, far], 0.03));
      wood.push(peg(x, far, side * 0.8, end));
    }
    for (const [i, turn] of [0.35, -0.35, 0.1].entries()) {
      const wound = new THREE.TorusGeometry(0.075, 0.016, 6, 16).rotateX(PI / 2 + turn);
      ropes.push(painted(wound.translate(0, height - 0.02 + i * 0.022, z), COLORS.rope));
    }
  }
  wood.push(
    trunk({ length: depth * 2 + 0.5, radius: 0.04, seed: seed + 9, taper: 0.2, bend: 0.01 })
      .rotateY(PI / 2)
      .translate(0, height - 0.07, 0),
  );
  for (const side of [-1, 1]) {
    for (let i = 0; i < PEGS; i++) {
      const z = (-1 + (i / (PEGS - 1)) * 2) * (depth - 0.06);
      ropes.push(rope([side * (half - 0.03), 0.05, z], [side * (half + 0.17), 0.08, z], 0, 0.013));
      wood.push(peg(side * (half + 0.17), z, side, 0));
    }
  }
  const frame = new THREE.Group();
  const material = snowy(seeThrough(toon({ vertexColors: true }), air, CLOSEST), 0.25);
  const line = (width: number) => seeThrough(makeOutline(width), air, LINES.closest, LINES.wider);
  frame.add(outlined(mergeGeometries(wood.map(bare)), material, line(OUTLINE_WIDTH), true));
  frame.add(outlined(mergeGeometries(ropes.map(bare)), material, line(OUTLINE_WIDTH / 2), true));
  return frame;
}

/** Without what not every shape has, for them to be merged. */
function bare(geometry: THREE.BufferGeometry) {
  geometry.deleteAttribute('uv');
  return geometry;
}

/** The way in, rolled up to either side and tied to the cloth. */
function makeFlaps({ canvas, trim }: Style) {
  const parts = [-1, 1].flatMap((side) => {
    const at = (down: number, inwards: number, z: number) => {
      const spot = clothAt(0.5 + (side * down) / 2, 1, -inwards);
      return spot.setZ(depth + z);
    };
    const [from, to] = [0.14, 0.86];
    const along = new THREE.Vector3(side * half, -height, 0).normalize();
    const across = new THREE.Vector3(-side * height, -half, 0).normalize();
    const ties = [0.34, 0.64];
    const roll = tube(40, 14, (part, turn) => {
      const down = from + (to - from) * part;
      const tied = Math.min(...ties.map((tie) => abs(tie - down)));
      const ends = Math.sqrt(Math.max(0, 1 - abs(part * 2 - 1) ** 8));
      const thick = (0.055 + part * 0.03) * (0.62 + 0.38 * smooth(tied, 0, 0.09)) * ends;
      const angle = -turn * PI * 2 * side;
      const wavy = 1 + sin(angle * 3 + down * 9) * 0.07;
      return at(down, 0.085, -0.05)
        .addScaledVector(across, cos(angle) * thick * wavy)
        .add(new THREE.Vector3(0, 0, sin(angle) * thick * wavy));
    });
    const bands = ties.map((tie) => {
      const band = new THREE.TorusGeometry(0.052, 0.014, 6, 16);
      band.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), along));
      return painted(band.translate(...at(tie, 0.085, -0.05).toArray()), trim);
    });
    return [painted(roll, new THREE.Color(canvas).multiplyScalar(0.94)), ...bands];
  });
  return mergeGeometries(parts.map(bare));
}

/** A rounded box: `wide` and `high` at any part of its length, and flat below. */
function padded(
  rings: number,
  [from, to]: readonly [number, number],
  shape: (part: number) => readonly [wide: number, low: number, high: number],
) {
  return tube(rings, 28, (part, turn) => {
    const [wide, low, high] = shape(part);
    const angle = -turn * PI * 2;
    const [aside, up] = [cos(angle), sin(angle)];
    return new THREE.Vector3(
      sign(aside) * abs(aside) ** 0.55 * wide,
      up > 0 ? low + (high - low) * up ** 0.6 : low,
      from + (to - from) * part,
    );
  });
}

/** A quilted sleeping bag on a mat, open and turned down at the top, with a pillow. */
function makeBed({ bag, foot, lining, mat }: Style) {
  const ends = (part: number, sharp: number) => Math.max(0, 1 - abs(part * 2 - 1) ** sharp) ** 0.5;
  const [opening, quilts] = [-0.72, 7];
  const roll = padded(30, [BED.front + 0.08, BED.back - 0.06], (part) => [
    0.66 * ends(part, 40),
    0.03,
    0.03 + 0.035 * ends(part, 40),
  ]);

  const shell = padded(quilts * 12, [BED.front, opening], (part) => {
    const puff = abs(sin(part * quilts * PI)) ** 0.5;
    const end = ends(Math.min(0.5, part * 1.6), 3);
    return [
      (0.42 + smooth(part, 0, 0.8) * 0.12 + puff * 0.014) * (0.55 + 0.45 * end),
      0.05,
      0.05 + (0.1 + puff * 0.035) * (0.3 + 0.7 * end),
    ];
  });
  const [main, dark, end] = [new THREE.Color(bag), new THREE.Color(bag).multiplyScalar(0.72), new THREE.Color(foot)];
  const { count } = shell.getAttribute('position');
  const colors = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) {
    const part = Math.floor(i / 29) / (quilts * 12);
    const groove = 1 - smooth(abs(sin(part * quilts * PI)), 0.1, 0.35);
    (part < 1 / quilts ? end : main)
      .clone()
      .lerp(dark, groove)
      .toArray(colors, i * 3);
  }
  shell.setAttribute('color', new THREE.BufferAttribute(colors, 3));

  // What's below the opening, round at the top end like a hood
  const hoodAt = (part: number) => Math.sqrt(Math.max(0, 1 - Math.max(0, (part - 0.45) / 0.55) ** 2.4));
  const hood = padded(24, [opening + 0.08, BED.back + 0.02], (part) => [
    0.54 * hoodAt(part),
    0.05,
    0.05 + 0.075 * hoodAt(part) ** 0.5,
  ]);
  const inside = padded(24, [opening + 0.08, BED.back + 0.1], (part) => [
    0.47 * hoodAt(part),
    0.06,
    0.06 + 0.078 * hoodAt(part) ** 0.5,
  ]);
  const cuff = new THREE.CapsuleGeometry(0.052, 1.0, 6, 14)
    .rotateZ(PI / 2)
    .scale(1, 0.85, 1.5)
    .translate(0, 0.165, opening + 0.03);
  const corner = new THREE.CapsuleGeometry(0.04, 0.2, 6, 12)
    .rotateX(PI / 2 - 0.1)
    .rotateY(0.5)
    .scale(1.4, 0.8, 1)
    .translate(0.4, 0.185, opening + 0.12);

  const pillow = new THREE.SphereGeometry(1, 28, 18);
  const position = pillow.getAttribute('position');
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    // Square, with corners that stick out and are thin
    const [aside, along] = [sign(x) * abs(x) ** 0.62, sign(z) * abs(z) ** 0.62];
    const thin = 1 - abs(aside * along) ** 1.5 * 0.55;
    position.setXYZ(i, aside * 0.35 * (1 + abs(along) * 0.05), 0.185 + y * 0.075 * thin, -1.24 + along * 0.19);
  }
  pillow.computeVertexNormals();
  return mergeGeometries([
    bare(painted(roll, mat)),
    bare(shell),
    bare(painted(hood, bag)),
    bare(painted(inside, lining)),
    bare(painted(cuff, lining)),
    bare(painted(corner, lining)),
    bare(painted(pillow, COLORS.pillow)),
  ]);
}

/** A ridge tent, open at the front (+z), with a sleeping bag inside. The cloth clears for whoever is in it. */
export function makeTent(air: Air, index: number) {
  const style = STYLES[index % STYLES.length] ?? STYLES[0];
  const group = new THREE.Group();
  const clears = <Material extends THREE.Material>(material: Material) => seeThrough(material, air, CLOSEST);
  const line = seeThrough(makeOutline(), air, LINES.closest, LINES.wider);

  const cloth = outlined(makeCloth(), snowy(clears(toon({ map: drawCloth(style, index + 1) })), 0), line, true);
  const { wall, map } = makeBack(style);
  const back = new THREE.Mesh(wall, snowless(clears(toon({ map, side: THREE.DoubleSide }))));
  back.receiveShadow = true;
  const flaps = outlined(makeFlaps(style), snowy(clears(toon({ vertexColors: true })), 0.25), line, true);

  const floor = new THREE.BoxGeometry(half * 2 - 0.34, TENT.floor + 0.05, depth * 2 - 0.08);
  // What someone lies on doesn't give way to them
  const inside = (parameters: THREE.MeshToonMaterialParameters) => stays(snowless(toon(parameters)));
  const thin = stays(makeOutline(OUTLINE_WIDTH * 0.8));
  const sheet = outlined(
    floor.translate(0, (TENT.floor - 0.05) / 2, 0),
    inside({ color: COLORS.floor }),
    stays(makeOutline()),
    true,
  );
  const bed = outlined(makeBed(style), inside({ vertexColors: true }), thin, true);
  bed.position.y = TENT.floor;

  group.add(cloth, back, flaps, sheet, bed, makeFrame(index * 20 + 3, air));
  return group;
}
