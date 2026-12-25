import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom } from '@campfire/shared';

import { tube } from './loft';
import { painted } from './painted';
import { snowy } from './settled';
import { outlined, toon } from './toon';

/** The bark is as plain as that of the trees. */
const COLORS = {
  bark: '#7a5238',
  rim: '#946746',
  wood: '#e3bd8c',
  ring: '#cfa06c',
  char: '#33272a',
  mushroom: '#e8b878',
  underside: '#fbeed3',
};

interface Trunk {
  length: number;
  radius: number;
  seed: number;
  /** How much thinner it gets towards +x, as a share of its radius. */
  taper?: number;
  /** How far its middle is off to a side, in metres. */
  bend?: number;
  /** From where on it's burnt, from -1 at one end to 1 at the other. */
  charred?: number;
  /** How many flat sides it has all around. */
  sides?: number;
}

const { sin, cos, PI } = Math;

/** An uneven piece of a tree that lies along x, with its rings at both ends. */
export function trunk({ length, radius, seed, taper = 0, bend = 0, charred = 2, sides = 9 }: Trunk) {
  const random = createRandom(seed);
  const [a, b, c] = [0, 1, 2].map(() => random() * PI * 2) as [number, number, number];
  const rings = Math.max(3, Math.round(length / 0.24));
  const half = length / 2;

  /** Its middle and how far out it goes from there, at `along` from -1 to 1. */
  const middle = (along: number) => ({ y: sin(along * 2 + a) * bend * 0.4, z: (1 - along ** 2) * bend });
  const reach = (along: number, angle: number) => {
    // Calmer on top, where people sit
    const uneven = 1 - Math.max(0, sin(angle)) * 0.65;
    const lumps = sin(angle * 2 + a + along) * 0.07 + sin(angle * 3 + b - along * 2) * 0.05 + sin(along * 4 + c) * 0.05;
    return radius * (1 - taper * (along + 1) * 0.5 + lumps * uneven);
  };
  const place = (along: number, angle: number, out: number) => {
    const { y, z } = middle(along);
    return new THREE.Vector3(along * half, y + sin(angle) * out, z + cos(angle) * out);
  };
  /** Paints it, and burns what's past where it's charred. */
  const paint = (geometry: THREE.BufferGeometry, name: string) => {
    geometry.deleteAttribute('uv');
    const [plain, black] = [new THREE.Color(name), new THREE.Color(COLORS.char)];
    const position = geometry.getAttribute('position');
    const colors = new Float32Array(position.count * 3);
    for (let i = 0; i < position.count; i++) {
      const burnt = THREE.MathUtils.smoothstep(position.getX(i) / half, charred - 0.3, charred + 0.3);
      plain
        .clone()
        .lerp(black, burnt)
        .toArray(colors, i * 3);
    }
    return geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  };

  const bark = tube(rings, sides, (part, turn) => {
    const [along, angle] = [part * 2 - 1, (1 - turn) * PI * 2];
    return place(along, angle, reach(along, angle));
  });

  const ends = [-1, 1].flatMap((side) => {
    // The bark, and a few of the rings in the wood
    const years = [1, 0.86, 0.6, 0.52, 0.24, 0.16, 0];
    const [upwards, sideways] = [between(random, -0.09, 0.09), between(random, -0.09, 0.09)];
    const at = (year: number, angle: number) => {
      const spot = place(side, angle, reach(side, angle) * year);
      // Not sawn off straight
      spot.x += upwards * (spot.y - middle(side).y) + sideways * (spot.z - middle(side).z);
      return spot;
    };
    return years.slice(1).map((inner, i) => {
      const band = tube(1, sides, (part, turn) => at(part ? inner : (years[i] ?? 1), side * -turn * PI * 2));
      return paint(band, i === 0 ? COLORS.rim : i % 2 ? COLORS.wood : COLORS.ring);
    });
  });
  return mergeGeometries([paint(bark, COLORS.bark), ...ends]);
}

/** Without what a trunk doesn't have, for the two to be merged. */
function plain(geometry: THREE.BufferGeometry, color: string) {
  geometry.deleteAttribute('uv');
  return painted(geometry, color);
}

/** What makes each of the logs around the fire another one: its shape, sawn off branches and mushrooms. */
const LOGS = [
  { seed: 3, taper: 0.12, bend: 0.04, stubs: [[0.5, 2.5, 0.13]], mushrooms: [-0.45, 2.75] },
  { seed: 11, taper: -0.14, bend: -0.045, stubs: [[-0.35, 0.45, 0.1]], mushrooms: null },
  {
    seed: 24,
    taper: 0.16,
    bend: 0.03,
    stubs: [
      [-0.55, 2.7, 0.11],
      [0.3, 0.35, 0.07],
    ],
    mushrooms: null,
  },
] as const;
/** About as round, long and high as players find it, who climb on it. */
const LOG = { radius: 0.28, length: 1.9, middle: 0.24, sides: 14 };

/** A log to sit on, each of them another one. */
export function makeLog(index: number) {
  const { seed: usual, taper, bend, stubs, mushrooms } = LOGS[index % LOGS.length] ?? LOGS[0];
  const seed = usual + Math.floor(index / LOGS.length) * 31;
  const parts = [trunk({ ...LOG, seed, taper, bend })];
  for (const [along, angle, size] of stubs) {
    const stub = trunk({ length: 0.3, radius: size * 0.75, seed: seed + 5, taper: 0.15 });
    const way = new THREE.Vector3(along > 0 ? 0.35 : -0.35, sin(angle), cos(angle)).normalize();
    stub.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(1, 0, 0), way));
    parts.push(stub.translate(along * LOG.length * 0.5, sin(angle) * 0.24, cos(angle) * 0.24 + bend));
  }
  if (mushrooms) {
    const [along, angle] = mushrooms;
    for (const [i, size] of [0.085, 0.065, 0.05].entries()) {
      const at = [
        along * LOG.length * 0.5 + (i - 0.8) * 0.12,
        sin(angle - i * 0.16) * 0.26 - 0.02,
        cos(angle) * 0.27 + bend,
      ] as const;
      const cap = new THREE.SphereGeometry(1, 14, 8).scale(size, size * 0.3, size * 0.9);
      const under = new THREE.SphereGeometry(1, 14, 8).scale(size * 0.9, size * 0.22, size * 0.8);
      parts.push(plain(cap.translate(...at), COLORS.mushroom));
      parts.push(plain(under.translate(at[0], at[1] - size * 0.14, at[2]), COLORS.underside));
    }
  }
  const log = outlined(mergeGeometries(parts), snowy(toon({ vertexColors: true })));
  log.position.y = LOG.middle;
  return log;
}
