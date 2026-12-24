import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Catch, CatchKind } from '@campfire/shared';

import { outlined, painted, toon } from './toon';

const INK = '#33242e';
const WHITE = '#fffaf0';

type Vector = readonly [number, number, number];

/** A ball around `at`, squashed to `size` to every side, and turned by `turn` as seen from its side. */
function blob(at: Vector, size: Vector, color: string, turn = 0) {
  return painted(
    new THREE.SphereGeometry(1, 14, 10)
      .scale(...size)
      .rotateZ(turn)
      .translate(...at),
    color,
  );
}

const eyes = (x: number, y: number, z: number, size: number) =>
  [-1, 1].flatMap((side) => [
    blob([x, y, z * side], [size, size, size * 0.6], INK),
    blob([x + size * 0.35, y + size * 0.4, (z + size * 0.5) * side], [size * 0.36, size * 0.36, size * 0.2], WHITE),
  ]);

interface Fish {
  /** Half as high and as wide as it's long. */
  height: number;
  width: number;
  /** The color of a spot on its skin, from -1 at its tail to 1 at its mouth, and from -1 at its belly to 1. */
  skin: (along: number, up: number) => string;
  fins: string;
  eye: number;
}

/** A fish that's one long, looking along x. */
function makeFish({ height, width, skin, fins, eye }: Fish) {
  const body = new THREE.SphereGeometry(1, 36, 20);
  const position = body.getAttribute('position');
  const colors = new Float32Array(position.count * 3);
  const color = new THREE.Color();
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    // Thinner towards its tail
    const thin = 1 - 0.55 * Math.max(0, -x) ** 1.4;
    position.setXYZ(i, x * 0.38 + 0.1, y * height * thin, z * width * thin);
    color.set(skin(x, y)).toArray(colors, i * 3);
  }
  body.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  body.computeVertexNormals();
  return [
    body,
    blob([-0.36, 0.09, 0], [0.15, 0.055, 0.022], fins, -0.75),
    blob([-0.36, -0.09, 0], [0.15, 0.055, 0.022], fins, 0.75),
    blob([0.04, height * 0.95, 0], [0.15, 0.07, 0.02], fins, -0.25),
    blob([0, -height * 0.9, 0], [0.09, 0.05, 0.02], fins, 0.5),
    ...[-1, 1].map((side) => blob([0.1, -height * 0.25, width * 0.98 * side], [0.09, 0.045, 0.03], fins, 0.5)),
    ...eyes(0.32, height * 0.22, width * 0.72, eye),
  ];
}

/** One of some styles. */
const pick = <T>(styles: readonly [T, ...T[]], style: number) => styles[style % styles.length] ?? styles[0];

/** Weeds that came along. */
const weeds = () => [
  blob([-0.08, 0.3, 0.13], [0.035, 0.15, 0.02], '#5fa05a', 0.2),
  blob([-0.24, 0.24, 0.155], [0.03, 0.2, 0.02], '#74b56b', -0.12),
];
/** From the sole up to a height. */
const shaft = (top: number, color: string) =>
  painted(new THREE.CylinderGeometry(0.15, 0.162, top + 0.24, 24).translate(-0.2, (top - 0.24) / 2, 0), color);
const cuff = (up: number, thick: number, color: string) => [
  painted(new THREE.TorusGeometry(0.155, thick, 8, 20).rotateX(Math.PI / 2).translate(-0.2, up, 0), color),
  painted(new THREE.CylinderGeometry(0.135, 0.135, 0.04, 18).translate(-0.2, up + 0.005, 0), '#3b2a2a'),
];
const sole = (thick: number, color: string) =>
  painted(new THREE.CylinderGeometry(0.17, 0.17, thick, 28).scale(2.25, 1, 1).translate(0.015, -0.25, 0), color);

/** Worn leather, with a toe cap and laces. */
function oldBoot(style: number) {
  const [leather, cap, lace] = pick(
    [
      ['#8a5a3c', '#a87350', '#e7cfa4'],
      ['#4c4a55', '#6b6875', '#d8564c'],
      ['#7d3b3b', '#9d5450', '#f0dcc0'],
      ['#6a6d45', '#888b5e', '#e7cfa4'],
    ],
    style,
  );
  return [
    shaft(0.42, leather),
    blob([0.05, -0.12, 0], [0.33, 0.14, 0.155], leather),
    blob([0.27, -0.13, 0], [0.13, 0.11, 0.14], cap),
    ...cuff(0.42, 0.035, '#c79b6d'),
    sole(0.06, '#4f3a34'),
    ...[0.04, 0.15, 0.26].map((up) => blob([-0.045, up, 0], [0.022, 0.018, 0.085], lace)),
    ...weeds(),
  ];
}

/** Rubber, tall and shiny, with a stripe around the top. */
function rainBoot(style: number) {
  const [rubber, stripe] = pick(
    [
      ['#ffc93d', '#fffaf0'],
      ['#e8604f', '#fffaf0'],
      ['#4aa8c0', '#ffd966'],
      ['#7dbb62', '#fffaf0'],
      ['#f29bb2', '#fffaf0'],
    ],
    style,
  );
  return [
    shaft(0.54, rubber),
    blob([0.06, -0.1, 0], [0.34, 0.16, 0.165], rubber),
    painted(new THREE.CylinderGeometry(0.157, 0.157, 0.07, 18).translate(-0.2, 0.43, 0), stripe),
    ...cuff(0.54, 0.024, rubber),
    sole(0.07, stripe),
    ...weeds(),
  ];
}

/** Low, with laces and a white nose. */
function sneaker(style: number) {
  const cloth = pick(['#d8483e', '#3f6fb5', '#4d4a58', '#4fae93', '#a779c9'], style);
  return [
    shaft(0.14, cloth),
    blob([0.03, -0.11, 0], [0.33, 0.15, 0.155], cloth),
    blob([0.27, -0.15, 0], [0.135, 0.1, 0.145], WHITE),
    ...cuff(0.14, 0.03, WHITE),
    sole(0.09, WHITE),
    ...[0, 1, 2].map((i) => blob([0.0 + i * 0.075, 0.035 - i * 0.022, 0], [0.018, 0.022, 0.09], WHITE, -0.3)),
    ...[-1, 1].map((side) => blob([-0.2, 0.02, 0.153 * side], [0.05, 0.05, 0.014], WHITE)),
    blob([-0.12, 0.09, 0.15], [0.03, 0.14, 0.02], '#5fa05a', 0.2),
  ];
}

/** What each kind looks like, in every style there is of it. */
const SHAPES: Record<CatchKind, (style: number) => THREE.BufferGeometry[]> = {
  minnow: (style) => {
    const [back, side, fins] = pick(
      [
        ['#6f9fb5', '#a9d3df', '#8fbccb'],
        ['#7fa56f', '#c3dba0', '#a5c587'],
        ['#a58cc0', '#d3c3e6', '#bfa9d8'],
      ],
      style,
    );
    return makeFish({
      height: 0.13,
      width: 0.08,
      skin: (_, up) => (up > 0.35 ? back : up > 0.05 ? side : '#eef6f4'),
      fins,
      eye: 0.055,
    });
  },
  perch: (style) => {
    const [stripes, skin, fins] = pick(
      [
        ['#4d6b3a', '#92ad4e', '#ee7d4a'],
        ['#6e5530', '#c2a24c', '#e8604f'],
        ['#35605c', '#6fae9c', '#f2a65a'],
      ],
      style,
    );
    return makeFish({
      height: 0.19,
      width: 0.11,
      skin: (along, up) => (up < -0.45 ? '#f3ecc4' : Math.sin(along * 11 + 0.8) > 0.45 ? stripes : skin),
      fins,
      eye: 0.05,
    });
  },
  mackerel: (style) => {
    const [stripes, back, fins] = pick(
      [
        ['#285a7d', '#5fa6bd', '#48809c'],
        ['#2c6b5a', '#64b89a', '#468f78'],
        ['#4b4a86', '#8c94cf', '#6a6fae'],
      ],
      style,
    );
    return makeFish({
      height: 0.135,
      width: 0.1,
      skin: (along, up) => (up < 0.1 ? '#e9f0f2' : Math.sin(along * 17 + up * 4) > 0.3 ? stripes : back),
      fins,
      eye: 0.042,
    });
  },
  clownfish: (style) => {
    const [skin, fins] = pick(
      [
        ['#ff8a3c', '#ff9f4f'],
        ['#f0605a', '#ff8a72'],
        ['#4b4553', '#ffb347'],
        ['#ffbe3d', '#ffd36b'],
      ],
      style,
    );
    return makeFish({
      height: 0.2,
      width: 0.12,
      skin: (along) => {
        const band = Math.min(Math.abs(along - 0.42), Math.abs(along + 0.18), Math.abs(along + 0.78));
        return band < 0.11 ? WHITE : band < 0.16 ? INK : skin;
      },
      fins,
      eye: 0.055,
    });
  },
  pufferfish: (style) => {
    const [skin, spots, fins, spikes] = pick(
      [
        ['#f5c95a', '#c98f35', '#f0a94a', '#d99a3e'],
        ['#8ccbd6', '#4f97ab', '#6fb4c4', '#5a9fb0'],
        ['#f2a7b5', '#cf7389', '#ea8ea0', '#d87f93'],
        ['#a9cf7a', '#6f9a49', '#8fba62', '#7ba552'],
      ],
      style,
    );
    return [
      ...makeFish({
        height: 0.3,
        width: 0.27,
        skin: (along, up) => (up < -0.2 ? '#fff4d6' : Math.sin(along * 9) * Math.sin(up * 9) > 0.55 ? spots : skin),
        fins,
        eye: 0.062,
      }),
      // Spikes, evenly all around
      ...Array.from({ length: 34 }, (_, i) => {
        const up = 1 - ((i + 0.5) / 34) * 2;
        const [around, out] = [i * 2.4, Math.sqrt(1 - up * up)];
        const way = new THREE.Vector3(Math.cos(around) * out, up, Math.sin(around) * out);
        const spike = new THREE.ConeGeometry(0.016, 0.075, 6).applyQuaternion(
          new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), way),
        );
        return painted(spike.translate(way.x * 0.37 + 0.1, way.y * 0.31, way.z * 0.28), spikes);
      }),
    ];
  },
  starfish: (style) => {
    const [skin, dots] = pick(
      [
        ['#ff9a5c', '#ffd2a1'],
        ['#f2879b', '#ffcfd6'],
        ['#a98bd6', '#dccbf3'],
        ['#ffca4a', '#fff0b0'],
        ['#e2574c', '#ffb3a1'],
      ],
      style,
    );
    return [
      blob([0, 0, 0], [0.22, 0.22, 0.09], skin),
      ...Array.from({ length: 5 }, (_, i) => {
        const angle = Math.PI / 2 + (i / 5) * Math.PI * 2;
        const [x, y] = [Math.cos(angle), Math.sin(angle)];
        return [
          blob([x * 0.25, y * 0.25, 0], [0.24, 0.1, 0.065], skin, angle),
          blob([x * 0.3, y * 0.3, 0.055], [0.028, 0.028, 0.02], dots),
          blob([x * 0.4, y * 0.4, 0.04], [0.02, 0.02, 0.016], dots),
        ];
      }).flat(),
      ...[-1, 1].map((side) => blob([side * 0.075, 0.03, 0.082], [0.026, 0.034, 0.014], INK)),
    ];
  },
  // The name goes by the remainder, so colors have to go by the rest
  boot: (style) => pick([oldBoot, rainBoot, sneaker], style)(Math.floor(style / 3)),
  tuna: () =>
    makeFish({
      height: 0.2,
      width: 0.15,
      skin: (_, up) => (up > 0.15 ? '#2f5478' : up > 0.02 ? '#6f97b5' : '#e6edf0'),
      fins: '#f2c14b',
      eye: 0.036,
    }),
  goldfish: () =>
    makeFish({
      height: 0.21,
      width: 0.14,
      skin: (along, up) =>
        up < -0.4 ? '#fff0b0' : Math.sin(along * 14) * Math.sin(up * 12) > 0.4 ? '#ffe27a' : '#ffbf2e',
      fins: '#ffd966',
      eye: 0.052,
    }),
};

/** How long something is to hold, in metres. The small ones are shown bigger than life, or nobody could tell them apart. */
export const lengthOf = ({ size }: Catch) => THREE.MathUtils.clamp(0.16 + size / 115, 0.24, 0.85);

const material = toon({ vertexColors: true });
const goldMaterial = toon({ vertexColors: true, emissive: '#ffb300', emissiveIntensity: 0.25 });

/** What was caught, looking along x. Its shape is the caller's to dispose. */
export function makeCatch(caught: Catch) {
  const length = lengthOf(caught);
  const shape = mergeGeometries(SHAPES[caught.kind](caught.style)).scale(length, length, length);
  return outlined(shape, caught.kind === 'goldfish' ? goldMaterial : material);
}
