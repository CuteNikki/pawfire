import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Catch, CatchKind } from '@campfire/shared';

import { makeBlahaj } from './blahaj';
import { painted } from './painted';
import { LooseEnd } from './rope';
import type { Field } from './sculpt';
import { makeShoe, pick } from './shoes';
import { disposeTree, outlined, thinner, toon } from './toon';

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

export type Skin = (along: number, up: number) => string;

/** `skin` paints whatever has its place on that as its uv. */
export interface Shape {
  parts: THREE.BufferGeometry[];
  skin?: Skin;
  /** How many pixels wide and high its skin is, if there are small things on it. */
  detail?: number;
}

interface Fish {
  /** Half as high and as wide as it's long. */
  height: number;
  width: number;
  /** The color of a spot on its skin, from -1 at its tail to 1 at its mouth, and from -1 at its belly to 1. */
  skin: Skin;
  fins: string;
  eye: number;
}

/** A fish that's one long, looking along x. */
function makeFish({ height, width, skin, fins, eye }: Fish): Shape {
  const body = new THREE.SphereGeometry(1, 36, 20);
  const position = body.getAttribute('position');
  const uv = body.getAttribute('uv');
  for (let i = 0; i < position.count; i++) {
    const [x, y, z] = [position.getX(i), position.getY(i), position.getZ(i)];
    // Thinner towards its tail
    const thin = 1 - 0.55 * Math.max(0, -x) ** 1.4;
    position.setXYZ(i, x * 0.38 + 0.1, y * height * thin, z * width * thin);
    uv.setXY(i, (x + 1) / 2, (y + 1) / 2);
  }
  body.computeVertexNormals();
  const parts = [
    painted(body, '#ffffff'),
    blob([-0.36, 0.09, 0], [0.15, 0.055, 0.022], fins, -0.75),
    blob([-0.36, -0.09, 0], [0.15, 0.055, 0.022], fins, 0.75),
    blob([0.04, height * 0.95, 0], [0.15, 0.07, 0.02], fins, -0.25),
    blob([0, -height * 0.9, 0], [0.09, 0.05, 0.02], fins, 0.5),
    ...[-1, 1].map((side) => blob([0.1, -height * 0.25, width * 0.98 * side], [0.09, 0.045, 0.03], fins, 0.5)),
    ...eyes(0.32, height * 0.22, width * 0.72, eye),
  ];
  return { parts, skin };
}

const SKIN_PIXELS = 192;

/** A picture of a skin, so its edges are sharp. Its corners are off the fish, and white for everything else. */
function drawSkin(skin: Skin, size: number) {
  const pixels = new Uint8Array(size ** 2 * 4).fill(255);
  const colors = new Map<string, number[]>();
  const place = (pixel: number) => ((pixel + 0.5) / size) * 2 - 1;
  for (let row = 0; row < size; row++) {
    for (let column = 0; column < size; column++) {
      const [along, up] = [place(column), place(row)];
      // A little further out than the fish, for its edge not to turn white
      if (Math.hypot(along, up) > 1.1) continue;
      const name = skin(along, up);
      let color = colors.get(name);
      if (!color) {
        const hex = new THREE.Color(name).getHex();
        color = [hex >> 16, (hex >> 8) & 255, hex & 255];
        colors.set(name, color);
      }
      pixels.set(color, (row * size + column) * 4);
    }
  }
  const texture = new THREE.DataTexture(pixels, size, size);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.magFilter = THREE.LinearFilter;
  texture.minFilter = THREE.LinearMipmapLinearFilter;
  texture.generateMipmaps = true;
  texture.anisotropy = 4;
  texture.needsUpdate = true;
  return texture;
}

/** What each kind looks like, in every style there is of it. */
const SHAPES: Record<Exclude<CatchKind, 'boot'>, (style: number) => Shape> = {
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
      skin: (along, up) => {
        // Three white bands that bulge towards its mouth
        const bend = along + up * up * 0.16;
        const band = Math.min(Math.abs(bend - 0.42), Math.abs(bend + 0.18) - 0.03, Math.abs(bend + 0.74));
        return band < 0.09 ? WHITE : band < 0.135 ? INK : skin;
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
    const fish = makeFish({
      height: 0.3,
      width: 0.27,
      skin: (along, up) => (up < -0.2 ? '#fff4d6' : Math.sin(along * 9) * Math.sin(up * 9) > 0.55 ? spots : skin),
      fins,
      eye: 0.062,
    });
    // Evenly all around
    const all = Array.from({ length: 34 }, (_, i) => {
      const up = 1 - ((i + 0.5) / 34) * 2;
      const [around, out] = [i * 2.4, Math.sqrt(1 - up * up)];
      const way = new THREE.Vector3(Math.cos(around) * out, up, Math.sin(around) * out);
      const spike = new THREE.ConeGeometry(0.016, 0.075, 6).applyQuaternion(
        new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), way),
      );
      return painted(spike.translate(way.x * 0.37 + 0.1, way.y * 0.31, way.z * 0.28), spikes);
    });
    return { ...fish, parts: [...fish.parts, ...all] };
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
    const parts = [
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
    return { parts };
  },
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
  blahaj: makeBlahaj,
};

/** How long something is to hold, in metres. The small ones are shown bigger than life, or nobody could tell them apart. */
export const lengthOf = ({ size }: Pick<Catch, 'size'>) => THREE.MathUtils.clamp(0.16 + size / 115, 0.24, 0.85);

const GOLD = { emissive: '#ffb300', emissiveIntensity: 0.25 };
/** How long something is that gets the usual line around it, in metres. Shorter ones get a thinner one, down to a share of it. */
const USUAL_LINE = { length: 0.5, least: 0.45 };

/** What was caught, looking along x. */
export class Prize {
  readonly mesh: THREE.Mesh;
  /** What moves on its own, apart from the mesh. */
  readonly loose = new THREE.Group();
  private ends: LooseEnd[] = [];
  private materials: THREE.Material[] = [];
  private picture: THREE.Texture | null = null;

  constructor(readonly caught: Catch) {
    const { kind, style } = caught;
    const length = lengthOf(caught);
    const shoe = kind === 'boot' ? makeShoe(style) : null;
    const {
      parts,
      skin,
      detail = SKIN_PIXELS,
    }: Shape = shoe ?? (kind === 'boot' ? { parts: [] } : SHAPES[kind](style));
    this.picture = skin ? drawSkin(skin, detail) : null;
    for (const part of parts) {
      // Everything needs a place on the skin, and what doesn't have one gets a white corner
      if (!skin) part.deleteAttribute('uv');
      else if (part !== parts[0]) {
        const { count } = part.getAttribute('position');
        part.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(count * 2), 2));
      }
    }
    const material = toon({ vertexColors: true, map: this.picture, ...(kind === 'goldfish' ? GOLD : {}) });
    this.materials.push(material);
    const line = THREE.MathUtils.clamp(length / USUAL_LINE.length, USUAL_LINE.least, 1);
    this.mesh = outlined(mergeGeometries(parts).scale(length, length, length), material, thinner(line), true);
    if (!shoe) return;
    const solid: Field = (x, y, z) => shoe.solid(x / length, y / length, z / length) * length;
    this.ends = shoe.loose.map(({ at, thickness, color, length: long }) => {
      const own = toon({ color });
      this.materials.push(own);
      const hold = { at: new THREE.Vector3(...at).multiplyScalar(length), length: long * length, solid };
      return new LooseEnd({ ...hold, thickness: thickness * length }, own);
    });
    for (const { mesh } of this.ends) this.loose.add(mesh);
  }

  /** After the mesh has moved. */
  update(seconds: number) {
    for (const end of this.ends) end.update(this.mesh, seconds);
  }

  /** Multiplies its colors with this one. */
  tint(color: THREE.Color) {
    for (const own of this.materials) if (own instanceof THREE.MeshToonMaterial) own.color.copy(color);
  }

  setVisible(visible: boolean, loose = visible) {
    this.mesh.visible = visible;
    this.loose.visible = visible && loose;
  }

  dispose() {
    this.mesh.removeFromParent();
    this.loose.removeFromParent();
    disposeTree(this.mesh);
    for (const end of this.ends) end.dispose();
    for (const own of this.materials) own.dispose();
    this.picture?.dispose();
  }
}
