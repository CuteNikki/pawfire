import { expect, test } from 'bun:test';

import { centered, moved, WHOLE, ZOOM, zoomed } from './view';

test('what the pointer is at stays there', () => {
  const at = { x: 0.3, y: 0.6 };
  const { zoom, x, y } = zoomed(zoomed(WHOLE, 2, at), 1.5, at);
  expect(zoom).toBeCloseTo(3);
  expect((at.x - x) / zoom).toBeCloseTo(0.3);
  expect((at.y - y) / zoom).toBeCloseTo(0.6);
});

test('it never gets away from the map', () => {
  expect(moved(WHOLE, { x: 0.5, y: -0.5 })).toEqual(WHOLE);
  expect(moved({ zoom: 2, x: -0.5, y: -0.5 }, { x: 3, y: -3 })).toEqual({ zoom: 2, x: 0, y: -1 });
  expect(centered(2, { x: 0, y: 1 })).toEqual({ zoom: 2, x: 0, y: -1 });
});

test('all of it is back in sight after zooming out, wherever that was', () => {
  const { zoom, x, y } = zoomed(zoomed(WHOLE, 100, { x: 1, y: 0 }), 0.001, { x: 0, y: 1 });
  expect(zoom).toBe(ZOOM.least);
  expect(x).toBeCloseTo(0);
  expect(y).toBeCloseTo(0);
});
