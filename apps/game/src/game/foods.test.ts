import { describe, expect, test } from 'bun:test';
import * as THREE from 'three';

import { FOODS, type Snack } from '@campfire/shared';

import { leftAfter, Morsel } from './foods';

const TUNA = { kind: 'tuna', size: 120, style: 0 } as const;
const MINNOW = { kind: 'minnow', size: 6, style: 4 } as const;
const all: Snack['food'][] = [...FOODS, TUNA, MINNOW];

/** Every corner that can be seen, without the lines, as it is on the stick. */
function corners({ root }: Morsel) {
  const spots: THREE.Vector3[] = [];
  root.updateMatrixWorld(true);
  root.traverseVisible((mesh) => {
    if (!(mesh instanceof THREE.Mesh) || mesh.material instanceof THREE.MeshBasicMaterial) return;
    const position = mesh.geometry.getAttribute('position');
    for (let i = 0; i < position.count; i++) {
      spots.push(new THREE.Vector3().fromBufferAttribute(position, i).applyMatrix4(mesh.matrixWorld));
    }
  });
  return spots;
}
const longest = (spots: THREE.Vector3[]) => spots.reduce((most, { z }) => Math.max(most, z), 0);
/** How thick something is at its thickest, up to there. */
const thickness = (spots: THREE.Vector3[], to: number) =>
  spots.reduce((most, { x, y, z }) => (z < to ? Math.max(most, Math.hypot(x, y)) : most), 0);

describe('food that is bitten into', () => {
  for (const food of all) {
    const name = typeof food === 'string' ? food : food.kind;
    test(`gets shorter, and what is left of it stays the way it was: ${name}`, () => {
      const morsel = new Morsel(food);
      const whole = corners(morsel);
      for (const times of [1, 2]) {
        morsel.bitten(times);
        const end = morsel.length * leftAfter(times);
        const rest = corners(morsel);
        expect(longest(rest)).toBeLessThan(end + 0.004);
        expect(longest(rest)).toBeGreaterThan(end * 0.75);
        // Well before the marks of the teeth nothing has moved
        expect(thickness(rest, end * 0.5)).toBeCloseTo(thickness(whole, end * 0.5), 2);
      }
      morsel.bitten(3);
      expect(corners(morsel)).toHaveLength(0);
      morsel.dispose();
    });

    test(`has no holes where it was bitten: ${name}`, () => {
      const morsel = new Morsel(food);
      morsel.bitten(1);
      // Whatever leads out of a closed shape is made up for on its other side
      const out = new THREE.Vector3();
      let size = 0;
      const spots = corners(morsel);
      for (let i = 0; i < spots.length; i += 3) {
        const [a, b, c] = [spots[i], spots[i + 1], spots[i + 2]];
        if (!a || !b || !c) continue;
        const side = b.clone().sub(a).cross(c.clone().sub(a));
        size += side.length();
        out.add(side);
      }
      // The core of corn lies on top of the rest of it
      if (food === 'corn') out.z -= Math.PI * 0.025 ** 2 * 2;
      expect(out.length() / size).toBeLessThan(0.02);
      morsel.dispose();
    });
  }

  test('is only cut once for everyone who eats the same', () => {
    const [one, other] = [new Morsel('corn'), new Morsel('corn')];
    for (const morsel of [one, other]) morsel.bitten(1);
    const shapeOf = ({ root }: Morsel) => {
      const shapes: THREE.BufferGeometry[] = [];
      root.traverseVisible((mesh) => mesh instanceof THREE.Mesh && shapes.push(mesh.geometry));
      return shapes[0];
    };
    expect(shapeOf(one)).toBe(shapeOf(other));
  });
});
