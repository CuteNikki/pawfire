import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom } from '@campfire/shared';

import { tube } from './loft';
import { outlined, painted, toon } from './toon';

const COLORS = {
  bark: '#6e5847',
  light: '#837060',
  groove: '#493930',
  rim: '#a87d55',
  wood: '#e6c08c',
  ring: '#c9975f',
  crack: '#8a5f3d',
  moss: '#5a8a45',
  lightMoss: '#74a34f',
  char: '#2e2528',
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
  /** How much of it is overgrown, from 0 to 1. */
  moss?: number;
  /** From where on it's burnt, from -1 at one end to 1 at the other. */
  charred?: number;
  /** How many ridges its bark has, all around it. */
  ridges?: number;
}

/** Paints every corner of a geometry on its own. */
function shaded(geometry: THREE.BufferGeometry, colorOf: (corner: number) => THREE.Color) {
  const { count } = geometry.getAttribute('position');
  const colors = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) colorOf(i).toArray(colors, i * 3);
  return geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
}

const { sin, cos, abs, PI } = Math;
const smooth = THREE.MathUtils.smoothstep;

/** An uneven piece of a tree that lies along x, with bark all around and its rings at both ends. */
export function trunk({ length, radius, seed, taper = 0, bend = 0, moss = 0, charred = 2, ridges = 9 }: Trunk) {
  const random = createRandom(seed);
  const [a, b, c, d] = [0, 1, 2, 3].map(() => random() * PI * 2) as [number, number, number, number];
  const [rings, corners] = [Math.max(8, Math.round(length / 0.035)), ridges * 8];
  const half = length / 2;

  /** Its middle and how far out it goes from there, at `along` from -1 to 1. */
  const middle = (along: number) => ({ y: sin(along * 2 + a) * bend * 0.4, z: (1 - along ** 2) * bend });
  const reach = (along: number, angle: number) => {
    // Calmer on top, where people sit
    const uneven = 1 - Math.max(0, sin(angle)) * 0.65;
    const lumps =
      sin(angle * 2 + a + along) * 0.05 + sin(angle * 3 + b - along * 2) * 0.04 + sin(along * 4 + c) * 0.035;
    return radius * (1 - taper * (along + 1) * 0.5 + lumps * uneven);
  };
  /** 0 in the grooves between two ridges of bark, which wander and end here and there, to 1 on them. */
  const ridge = (along: number, angle: number) => {
    const wander = sin(along * half * 7 + b) * 0.5 + sin(along * half * 17 + c) * 0.22;
    const groove = abs(sin((angle * ridges) / 2 + wander));
    const crossing = abs(
      sin(along * half * 11 + sin(angle * 2 + d) * 3 + Math.floor((angle * ridges) / (2 * PI)) * 2.4),
    );
    return Math.min(smooth(groove, 0.08, 0.5), smooth(crossing, 0, 0.16));
  };
  const overgrown = (along: number, angle: number) => {
    const patch = sin(along * 3.1 + d) * 0.5 + sin(along * 7 + angle * 2 + a) * 0.3 + sin(angle * 3 - along * 5) * 0.2;
    // Mostly on top and towards one side
    return moss ? smooth(patch + sin(angle + 0.5) * 0.7, 1.35 - moss, 1.6 - moss) : 0;
  };
  const place = (along: number, angle: number, out: number, slant = 0) => {
    const { y, z } = middle(along);
    return new THREE.Vector3(along * half + slant, y + sin(angle) * out, z + cos(angle) * out);
  };

  const bark = tube(rings, corners, (part, turn) => {
    const [along, angle] = [part * 2 - 1, (1 - turn) * PI * 2];
    const depth = (ridge(along, angle) - 1) * radius * 0.055 + overgrown(along, angle) * radius * 0.05;
    return place(along, angle, reach(along, angle) + depth);
  });
  const [darker, plain, lighter, green, lightGreen, black] = (
    ['groove', 'bark', 'light', 'moss', 'lightMoss', 'char'] as const
  ).map((name) => new THREE.Color(COLORS[name])) as [
    THREE.Color,
    THREE.Color,
    THREE.Color,
    THREE.Color,
    THREE.Color,
    THREE.Color,
  ];
  const burnt = (color: THREE.Color, along: number) => color.lerp(black, smooth(along, charred - 0.3, charred + 0.3));
  shaded(bark, (i) => {
    const [ring, corner] = [Math.floor(i / (corners + 1)), i % (corners + 1)];
    const [along, angle] = [(ring / rings) * 2 - 1, (1 - corner / corners) * PI * 2];
    const tone = sin(Math.floor((angle * ridges) / (2 * PI)) * 5.1 + along * half * 6);
    const color = darker.clone().lerp(plain.clone().lerp(lighter, smooth(tone, -0.2, 0.6)), ridge(along, angle));
    const grown = overgrown(along, angle);
    const tuft = sin(along * half * 31 + sin(angle * 7) * 2) * sin(angle * 11 + along * 5);
    color.lerp(green.clone().lerp(lightGreen, smooth(tuft, -0.1, 0.3)), smooth(grown, 0.3, 0.45));
    return burnt(color, along);
  });

  // Its ends: a rim of bark, and the rings of all its years, no two of which were the same
  const ends = [-1, 1].flatMap((side) => {
    const years = [1, 0.9, 0.83, 0.79, 0.64, 0.6, 0.5, 0.455, 0.32, 0.28, 0.12, 0];
    const [upwards, sideways] = [between(random, -0.12, 0.12), between(random, -0.12, 0.12)];
    // They grew around a spot that isn't quite its middle
    const heart = { y: between(random, -0.14, 0.14) * radius, z: between(random, -0.14, 0.14) * radius };
    const at = (year: number, angle: number) => {
      const out = reach(side, angle) * (year === 1 ? 0.985 : year);
      const spot = place(side, angle, out);
      spot.y += heart.y * (1 - year);
      spot.z += heart.z * (1 - year);
      // Not sawn off straight
      spot.x += upwards * (spot.y - middle(side).y) + sideways * (spot.z - middle(side).z) + side * (1 - year) * 0.004;
      return spot;
    };
    const bands = years.slice(1).map((inner, i) => {
      const outer = years[i] ?? 1;
      const band = tube(1, 32, (part, turn) => at(part ? inner : outer, side * -turn * PI * 2));
      band.deleteAttribute('uv');
      const color = new THREE.Color(i === 0 ? COLORS.rim : i % 2 ? COLORS.wood : COLORS.ring);
      return shaded(band, () => burnt(color.clone(), side));
    });
    // Where it dried and split
    const split = between(random, 0, PI * 2);
    const crack = new THREE.BufferGeometry().setFromPoints(
      [at(0.1, split), at(0.84, split - 0.07 * side), at(0.84, split + 0.07 * side)].map((spot) => {
        spot.x += side * 0.004;
        return spot;
      }),
    );
    crack.setIndex([0, 1, 2]);
    crack.computeVertexNormals();
    return [...bands, shaded(crack, () => burnt(new THREE.Color(COLORS.crack), side))];
  });
  bark.deleteAttribute('uv');
  return mergeGeometries([bark, ...ends]);
}

/** Without what a trunk doesn't have, for the two to be merged. */
function plain(geometry: THREE.BufferGeometry, color: string) {
  geometry.deleteAttribute('uv');
  return painted(geometry, color);
}

/** What makes each of the logs around the fire another one. The first one is on their other side, from the fire. */
const LOGS = [
  { seed: 3, taper: 0.1, bend: 0.03, moss: 0.75, stubs: [[0.5, 2.5, 0.13]], mushrooms: [-0.45, 2.75] },
  { seed: 11, taper: -0.12, bend: -0.035, moss: 0.35, stubs: [[-0.35, 0.45, 0.1]], mushrooms: null },
  {
    seed: 24,
    taper: 0.14,
    bend: 0.025,
    moss: 0.6,
    stubs: [
      [-0.55, 2.7, 0.11],
      [0.3, 0.35, 0.07],
    ],
    mushrooms: [0.55, 3],
  },
] as const;
/** About as round, long and high as players find it, who climb on it. */
const LOG = { radius: 0.275, length: 1.9, middle: 0.24 };

/** A log to sit on, each of them another one. */
export function makeLog(index: number) {
  const { seed, taper, bend, moss, stubs, mushrooms } = LOGS[index % LOGS.length] ?? LOGS[0];
  const parts = [trunk({ length: LOG.length, radius: LOG.radius, seed, taper, bend, moss, ridges: 11 })];
  for (const [along, angle, size] of stubs) {
    // Where a branch was sawn off
    const stub = trunk({ length: 0.3, radius: size * 0.75, seed: seed + 5, taper: 0.15, ridges: 5 });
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
      parts.push(
        plain(new THREE.SphereGeometry(1, 14, 8).scale(size, size * 0.3, size * 0.9).translate(...at), COLORS.mushroom),
      );
      const under = new THREE.SphereGeometry(1, 14, 8).scale(size * 0.9, size * 0.22, size * 0.8);
      parts.push(plain(under.translate(at[0], at[1] - size * 0.14, at[2]), COLORS.underside));
    }
  }
  const log = outlined(mergeGeometries(parts), toon({ vertexColors: true }));
  log.position.y = LOG.middle;
  return log;
}
