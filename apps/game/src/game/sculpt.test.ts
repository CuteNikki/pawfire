import { expect, test } from 'bun:test';
import * as THREE from 'three';

import { ball, sculpt } from './sculpt';

test('a sculpted ball is round, closed and right side out', () => {
  const geometry = sculpt(ball([0, 0, 0], [0.5, 0.5, 0.5]), [-0.7, -0.7, -0.7], [0.7, 0.7, 0.7], 0.05);
  const position = geometry.getAttribute('position');
  const corner = (i: number) => new THREE.Vector3().fromBufferAttribute(position, i);
  for (let i = 0; i < position.count; i++) expect(corner(i).length()).toBeCloseTo(0.5, 2);

  const index = geometry.getIndex();
  if (!index) throw new Error('No index');
  const edges = new Map<string, number>();
  for (let i = 0; i < index.count; i += 3) {
    const triangle = [index.getX(i), index.getX(i + 1), index.getX(i + 2)] as const;
    const [a, b, c] = triangle.map(corner) as [THREE.Vector3, THREE.Vector3, THREE.Vector3];
    const facing = b.clone().sub(a).cross(c.clone().sub(a));
    expect(facing.dot(a)).toBeGreaterThanOrEqual(0);
    triangle.forEach((from, side) => {
      const to = triangle[(side + 1) % 3] ?? 0;
      const key = [Math.min(from, to), Math.max(from, to)].join();
      edges.set(key, (edges.get(key) ?? 0) + 1);
    });
  }
  expect([...edges.values()].every((count) => count === 2)).toBe(true);
});
