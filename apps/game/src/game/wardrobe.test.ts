import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { CLOTHES, HATS, SPECIES, type Hat } from '@campfire/shared';

import { catShapes, earsOf, hasWool, isCovered, isOpen, SKULL, tallerWith } from './cat-shapes';
import type { Field } from './sculpt';
import { coveredBy, earRoom, hatShape, headWith, simplerHat } from './wardrobe';

/** Sculpting takes seconds, and longer on a busy machine. */
const PATIENCE = 120_000;
/** Between the middle of a head and the place for its name, less some room, in metres. */
const NAME_HEIGHT = 0.57;
const worn = HATS.filter((hat): hat is Exclude<Hat, 'none'> => hat !== 'none');

const cornersOf = (shape: THREE.BufferGeometry) => {
  const position = shape.getAttribute('position');
  return Array.from({ length: position.count }, (_, i) => new THREE.Vector3().fromBufferAttribute(position, i));
};

const topOf = (shape: THREE.BufferGeometry) => cornersOf(shape).reduce((top, { y }) => Math.max(top, y), -Infinity);

/** How high the top of a hat is there, or as high as can be if there's none. */
function topAt(field: Field, x: number, z: number) {
  let y = 0.8;
  for (let i = 0; i < 60 && y > -0.4; i++) {
    const free = field(x, y, z);
    if (free < 0.001) return SKULL(x, y, z) < 0.005 ? Infinity : y;
    // Half of it, as fields only roughly tell the distance
    y -= Math.max(0.002, free / 2);
  }
  return Infinity;
}

describe('hats', () => {
  test(
    'have ears either come clearly out of them or stay inside',
    () => {
      for (const species of SPECIES) {
        const head = catShapes.head(species, true);
        const joints = head.getAttribute('skinIndex');
        // The left one is enough, as the other one is the same
        const ear = cornersOf(head).filter(({ x }, i) => x > 0 && joints.getX(i) > 0);
        const root = new THREE.Vector3(...(earsOf(species)[0]?.at ?? []));
        for (const hat of worn.filter(isCovered)) {
          const { size, down } = earRoom(hat, species);
          const field = headWith(hat, species);
          let above = -Infinity;
          for (const corner of ear) {
            const { x, y, z } = corner.clone().sub(root).multiplyScalar(size).add(root);
            above = Math.max(above, y - down - topAt(field, x, z));
          }
          // In between, a bit of an ear shows on a hat, or does as soon as it moves
          const isFine = above < -0.015 || above > 0.09;
          expect(`${species} in ${hat}: ${isFine || above.toFixed(3)}`).toBe(`${species} in ${hat}: true`);
        }
      }
    },
    PATIENCE,
  );

  test(
    'leave room for the name above them',
    () => {
      for (const hat of worn) {
        for (const species of SPECIES) {
          expect(topOf(hatShape(hat, species)) - tallerWith(species, hat)).toBeLessThan(NAME_HEIGHT);
        }
      }
    },
    PATIENCE,
  );

  test(
    'stand on top of a head instead of sliding down its front',
    () => {
      for (const hat of ['party', 'crown', 'sprout'] as const) {
        for (const species of ['cat', 'sheep'] as const) {
          const box = new THREE.Box3().setFromBufferAttribute(
            hatShape(hat, species).getAttribute('position') as THREE.BufferAttribute,
          );
          const { x, z } = box.getCenter(new THREE.Vector3());
          expect(Math.abs(x)).toBeLessThan(0.02);
          expect(Math.abs(z)).toBeLessThan(0.05);
        }
      }
    },
    PATIENCE,
  );

  test(
    'lie on whatever there is on top of a head',
    () => {
      for (const hat of worn) {
        const [onSkull, onWool] = [hatShape(hat, 'cat'), hatShape(hat, 'sheep')];
        expect([hat, onSkull === onWool]).toEqual([hat, !isOpen(hat)]);
        if (!isOpen(hat)) continue;
        // Higher up, as wool is
        const [low, high] = [onSkull, onWool].map(topOf);
        expect(high).toBeGreaterThan(low ?? NaN);
      }
      expect(SPECIES.filter(hasWool)).toEqual(['sheep']);
    },
    PATIENCE,
  );

  test('of many small things have far fewer triangles from further away', () => {
    const trianglesOf = (shape: THREE.BufferGeometry | null) => (shape?.index?.count ?? 0) / 3;
    expect(trianglesOf(simplerHat('flowers', 'cat'))).toBeGreaterThan(0);
    expect(trianglesOf(simplerHat('flowers', 'cat'))).toBeLessThan(trianglesOf(hatShape('flowers', 'cat')) / 4);
    expect(simplerHat('beanie', 'cat')).toBeNull();
  });
});

test('clothes hide the middle of a body, but neither its paws nor its tail', () => {
  for (const kind of CLOTHES) {
    if (kind === 'none') continue;
    const { body } = coveredBy(kind);
    expect(body(0, 0.25, 0)).toBeLessThan(0);
    expect(body(0, 0.02, 0)).toBeGreaterThan(0);
    expect(body(0, 0.2, -0.45)).toBeGreaterThan(0);
  }
});

test('overalls go over the shoulders in one piece, right next to the arms', () => {
  const { body } = coveredBy('overalls');
  const SPOTS = { bib: [0.075, 0.4, 0.11], shoulder: [0.13, 0.485, 0], back: [0.075, 0.4, -0.11] } as const;
  for (const [x, y, z] of Object.values(SPOTS)) {
    for (const side of [-1, 1]) expect(body(x * side, y, z)).toBeLessThan(0);
  }
  // Free where an arm comes out
  expect(body(0.17, 0.4, 0)).toBeGreaterThan(0.01);
});
