import * as THREE from 'three';

import type { Prop, PropKind } from '@campfire/shared';

import type { Visitor } from '../creatures';
import type { Bulb } from '../fairy-lights';
import { painted } from '../painted';
import type { Air } from '../scatter';
import { stick, type Field, type Vector } from '../sculpt';
import { outlined, toon } from '../toon';

export const RED = '#d8433f';
export const CREAM = '#fff6ea';
export const GOLD = '#f7c544';

/** How high up strings of lights are tied, in metres, for nobody to reach them where they hang down. */
export const TIED = 4.4;

/** What time it is for what moves. */
export interface Moment {
  /** How long ago the last one was, in seconds. */
  seconds: number;
  /** The server's clock in ms, for what everyone sees the same of. */
  now: number;
  /** From 0 by day to 1 at night. */
  dark: number;
  /** How many pixels high the picture is. */
  height: number;
  /** Everyone on the island. */
  visitors: readonly Visitor[];
}
/** Something that doesn't just stand there. */
export interface Moving {
  readonly root: THREE.Object3D;
  /**
   * What the settings and the weather do to it: a 'thing' stands there like everything else, for snow to settle on it and
   * for it to give way to the player. 'animals' are left out for those who don't want to see any, and 'particles'
   * see to it themselves that there's only the share of them the player chose. Nothing happens to 'light' and 'magic'.
   */
  readonly is: 'thing' | 'animals' | 'particles' | 'light' | 'magic';
  update(moment: Moment): void;
  dispose(): void;
}

/** What a camp looks like at a time of the year. */
export interface Festivity {
  /** What each prop of it looks like, around the spot it stands on. */
  make: Partial<Record<PropKind, (prop: Prop, air: Air) => THREE.Object3D | null>>;
  /** Strings of lights around the fire, from everything in here to the next one. */
  strings?: {
    colors: readonly [string, ...string[]];
    /** Where they're tied to a prop, seen from its spot. */
    from: Partial<Record<PropKind, THREE.Vector3>>;
  };
  /** More lights. */
  bulbs?: (props: readonly Prop[]) => Bulb[];
  moving?: (props: readonly Prop[]) => Moving[];
}

export const at = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z);
/** Without what other shapes don't have, for merging them. */
export function part(geometry: THREE.BufferGeometry, color: string) {
  const plain = geometry.index ? geometry.toNonIndexed() : geometry;
  plain.deleteAttribute('uv');
  return painted(plain, color);
}
export const ball = (radius: number, color: string, { x, y, z }: THREE.Vector3, [w, h, d] = [1, 1, 1]) =>
  part(new THREE.SphereGeometry(radius, 40, 28).scale(w ?? 1, h ?? 1, d ?? 1).translate(x, y, z), color);
export const standing = (geometry: THREE.BufferGeometry, line?: THREE.Material) =>
  outlined(geometry, toon({ vertexColors: true }), line);

/** A bent stick in stripes that wind around it together, `twist` radians from one end to the other. */
export function striped(
  path: THREE.Curve<THREE.Vector3>,
  radius: number,
  paints: readonly string[],
  { rings, twist }: { rings: number; twist: number },
) {
  // Each side of it is one color
  const sides = 12;
  const corner = (ring: number, side: number) => {
    const along = ring / rings;
    const middle = path.getPointAt(along);
    const ahead = path.getTangentAt(along);
    const out = new THREE.Vector3().crossVectors(ahead, at(1, 0, 0)).normalize();
    const angle = (side / sides) * Math.PI * 2 + along * twist;
    const way = out.multiplyScalar(Math.sin(angle)).add(at(Math.cos(angle), 0, 0));
    return { spot: middle.addScaledVector(way, radius), way };
  };
  const [spots, ways, colors]: [number[], number[], number[]] = [[], [], []];
  const all = paints.map((paint) => new THREE.Color(paint));
  // Twice around for two colors, once for more
  const share = sides / all.length / (all.length === 2 ? 2 : 1);
  for (let ring = 0; ring < rings; ring++) {
    for (let side = 0; side < sides; side++) {
      const paint = all[Math.floor(side / share) % all.length] ?? new THREE.Color();
      const [a, b, c, d] = [
        corner(ring, side),
        corner(ring, side + 1),
        corner(ring + 1, side),
        corner(ring + 1, side + 1),
      ];
      for (const { spot, way } of [a, b, c, b, d, c]) {
        spots.push(...spot);
        ways.push(...way);
        colors.push(...paint);
      }
    }
  }
  const stick = new THREE.BufferGeometry();
  for (const [name, values] of Object.entries({ position: spots, normal: ways, color: colors }))
    stick.setAttribute(name, new THREE.Float32BufferAttribute(values, 3));
  return stick;
}

/** Sticks from one spot to the next, each thinner than the last. */
export const crooked = (spots: readonly Vector[], from: number, to: number): Field[] =>
  spots.slice(1).map((spot, i) => {
    const thick = (k: number) => from + ((to - from) * k) / (spots.length - 1);
    return stick(spots[i] ?? spot, spot, thick(i), thick(i + 1));
  });

/** Something that's made the first time it's needed, and kept. */
export function once<Made>(make: () => Made) {
  let made: Made | undefined;
  return () => (made ??= make());
}

/** Where a prop's own spot is in the world. */
export const placed = ({ x, y, z, rotation, scale }: Prop, spot: THREE.Vector3) =>
  spot
    .multiplyScalar(scale)
    .applyAxisAngle(at(0, 1, 0), rotation)
    .add(at(x, y, z));
