import * as THREE from 'three';

import type { Prop, PropKind } from '@campfire/shared';

import type { Bulb } from '../fairy-lights';
import { painted } from '../painted';
import { snowy } from '../settled';
import { outlined, toon } from '../toon';

export const RED = '#d8433f';
export const CREAM = '#fff6ea';
export const GOLD = '#f7c544';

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
}
/** Something that doesn't just stand there. */
export interface Moving {
  readonly root: THREE.Object3D;
  update(moment: Moment): void;
  dispose(): void;
}

/** What a camp looks like at a time of the year. */
export interface Festivity {
  /** What each prop of it looks like, around the spot it stands on. */
  make: Partial<Record<PropKind, (prop: Prop) => THREE.Object3D | null>>;
  /** Strings of lights around the fire, from the tents over everything in here to the next one. */
  strings?: {
    colors: readonly [string, ...string[]];
    /** Where they're tied to a prop, seen from its spot. */
    from: Partial<Record<PropKind, THREE.Vector3>>;
  };
  /** More lights. */
  bulbs?: (props: readonly Prop[]) => Bulb[];
  moving?: () => Moving[];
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
  outlined(geometry, snowy(toon({ vertexColors: true })), line);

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
