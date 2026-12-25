import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom, rockTriangles } from '@campfire/shared';

import { painted } from './painted';
import { outlined, toon } from './toon';
import { trunk } from './wood';

const COLORS = { stones: ['#83888f', '#94897c', '#6f747e', '#8b8078', '#9a958f'], soot: '#3d3739' };
const ASH = { edge: '#4d4039', ash: '#6e6562', coal: '#2a2225', hot: '#ff8a3a' };
/** What the glowing bits look like when they are hot, and when it's out. */
export const COALS = { hot: new THREE.Color(ASH.hot), cold: new THREE.Color(ASH.coal) };
/** How far from the fire its stones lie, in metres. */
const RING = 0.7;
/** How big they are, one next to the other. Those with a second number have another one lying on the outside. */
const STONES = [
  [0.21],
  [0.15],
  [0.19, 0.09],
  [0.13],
  [0.23],
  [0.16],
  [0.12, 0.1],
  [0.2],
  [0.17],
  [0.14],
  [0.22, 0.08],
  [0.15],
] as const;
/** The wood: which way each piece lies, how long and thick it is, and how steep it stands. */
const WOOD = [
  [0.2, 0.62, 0.062, 0.5],
  [1.35, 0.5, 0.046, 0.72],
  [2.3, 0.66, 0.07, 0.4],
  [3.5, 0.56, 0.054, 0.6],
  [4.4, 0.48, 0.044, 0.8],
  [5.35, 0.64, 0.064, 0.46],
] as const;

/** A stone unlike any other, sooty on the side of the fire, which is at 0. */
function makeStone(random: () => number, seed: number, size: number, x: number, z: number) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(rockTriangles(seed), 3));
  const [long, high, deep] = [between(random, 0.95, 1.35), between(random, 0.68, 0.95), between(random, 0.8, 1.05)];
  geometry
    .scale(size * long, size * high, size * deep)
    // Any way around, but flat on the ground
    .rotateX(between(random, -0.3, 0.3))
    .rotateZ(between(random, -0.3, 0.3))
    .rotateY(random() * Math.PI * 2)
    .translate(x, size * high * 0.45, z);
  geometry.computeVertexNormals();
  const plain = new THREE.Color(COLORS.stones[Math.floor(random() * COLORS.stones.length)]);
  const soot = new THREE.Color(COLORS.soot);
  const [position, normal] = [geometry.getAttribute('position'), geometry.getAttribute('normal')];
  const colors = new Float32Array(position.count * 3);
  const away = Math.hypot(x, z);
  for (let i = 0; i < position.count; i++) {
    const towards = -(normal.getX(i) * x + normal.getZ(i) * z) / away;
    plain
      .clone()
      .lerp(soot, THREE.MathUtils.smoothstep(towards, 0.1, 0.9) * 0.6)
      .toArray(colors, i * 3);
  }
  return geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
}

function makeStones() {
  const random = createRandom(63);
  const around = STONES.reduce((sum, [size]) => sum + size, 0);
  const stones: THREE.BufferGeometry[] = [];
  let angle = 0;
  STONES.forEach(([size, extra], i) => {
    // Big ones take up more of the ring
    const share = (size / around) * Math.PI * 2;
    const at = angle + share / 2 + between(random, -0.04, 0.04);
    angle += share;
    const far = RING + between(random, -0.055, 0.075);
    stones.push(makeStone(random, i * 7 + 20, size * 0.92, Math.cos(at) * far, Math.sin(at) * far));
    if (!extra) return;
    const [beside, out] = [at + share * 0.45, far + size * 0.6 + extra];
    stones.push(makeStone(random, i * 7 + 23, extra, Math.cos(beside) * out, Math.sin(beside) * out));
  });
  // Light would get in under them if only their far side had a shadow, as they're round at the bottom
  return outlined(mergeGeometries(stones), toon({ vertexColors: true, shadowSide: THREE.DoubleSide }));
}

/** Burnt at the top, where the pieces lean on each other. */
function makeWood() {
  const pieces = WOOD.map(([turn, length, radius, steep], i) =>
    trunk({ length, radius, seed: i * 5 + 40, taper: 0.15, bend: 0.025 - (i % 3) * 0.02, charred: -0.15 })
      .translate(-length / 2, 0, 0)
      .rotateZ(steep)
      // Every one leans past the middle a little
      .translate(0.09 - (i % 2) * 0.05, 0.04 + length * Math.sin(steep), 0.03 - (i % 3) * 0.03)
      .rotateY(turn),
  );
  const wood = outlined(mergeGeometries(pieces), toon({ vertexColors: true }));
  // The fire burns all around it
  wood.castShadow = false;
  return wood;
}

/** A low heap of ash with bits of coal, some of which still glow. */
function makeAsh() {
  const random = createRandom(5);
  const heap = new THREE.CircleGeometry(1, 40, 0, Math.PI * 2).rotateX(-Math.PI / 2);
  const position = heap.getAttribute('position');
  const [edge, ash] = [new THREE.Color(ASH.edge), new THREE.Color(ASH.ash)];
  const colors = new Float32Array(position.count * 3);
  for (let i = 0; i < position.count; i++) {
    const [x, z] = [position.getX(i), position.getZ(i)];
    const isMiddle = Math.hypot(x, z) < 0.01;
    const angle = Math.atan2(z, x);
    const reach = 0.56 + Math.sin(angle * 5) * 0.035 + Math.sin(angle * 3 + 1) * 0.03;
    position.setXYZ(i, x * reach, isMiddle ? 0.05 : 0.004, z * reach);
    (isMiddle ? ash : edge).toArray(colors, i * 3);
  }
  heap.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  heap.computeVertexNormals();
  const ground = new THREE.Mesh(heap, toon({ vertexColors: true }));
  ground.receiveShadow = true;

  const bits = { cold: [] as THREE.BufferGeometry[], hot: [] as THREE.BufferGeometry[] };
  for (let i = 0; i < 34; i++) {
    const [angle, far] = [random() * Math.PI * 2, Math.sqrt(random()) * 0.46];
    const size = between(random, 0.018, 0.042);
    const bit = new THREE.BoxGeometry(size * between(random, 1, 1.8), size, size * 1.1)
      .rotateY(random() * Math.PI)
      .rotateX(between(random, -0.4, 0.4))
      .translate(Math.cos(angle) * far, 0.045 * (1 - far / 0.56) + size * 0.35, Math.sin(angle) * far);
    // Hottest in the middle
    bits[far < 0.34 && random() < 0.65 ? 'hot' : 'cold'].push(bit);
  }
  const cold = new THREE.Mesh(
    mergeGeometries(bits.cold.map((bit) => painted(bit, ASH.coal))),
    toon({ vertexColors: true }),
  );
  const hot = new THREE.Mesh(mergeGeometries(bits.hot), new THREE.MeshBasicMaterial({ color: ASH.hot }));
  return [ground, cold, hot] as const;
}

/** What a campfire is made of, without its flames, and the bits of coal in it that glow while it burns. */
export function makeCampfire() {
  const root = new THREE.Group();
  const [ground, cold, hot] = makeAsh();
  root.add(makeStones(), makeWood(), ground, cold, hot);
  return { root, coals: hot.material };
}
