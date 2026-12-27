import { expect, test } from 'bun:test';

import { closerFor, type Box } from './wheel-layout';

const around = (x: number, y: number, width: number, height: number): Box => ({
  left: x - width / 2,
  top: y - height / 2,
  right: x + width / 2,
  bottom: y + height / 2,
});

test('long names make room for the key beside them', () => {
  // The last of three slices, down on the left
  const way = [-Math.sqrt(3) / 2, 0.5] as const;
  const key = around(way[0] * 139, way[1] * 139, 14, 18);
  const at = (row: number, width: number) => around(way[0] * 96, way[1] * 96 + row, width, 17);
  expect(closerFor([at(14, 30)], key, way)).toBe(0);

  const lines = [at(-3, 57), at(14, 40), at(31, 74)];
  const closer = closerFor(lines, key, way);
  expect(closer).toBeGreaterThan(0);
  const right = Math.min(...lines.slice(1).map(({ left }) => left - way[0] * closer));
  expect(right).toBeGreaterThanOrEqual(key.right);

  // But never over the hole in the middle
  expect(closerFor([around(0, -56, 30, 17)], around(0, -56, 14, 18), [0, -1])).toBe(1);
});
