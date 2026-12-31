import { expect, test } from 'bun:test';

import { createRandom } from '../math/random';
import {
  addCatch,
  findOf,
  FINDS,
  joinCollections,
  nameOf,
  nameOfFind,
  parseCollection,
  sameCollection,
  totalOf,
  type Collection,
  type Find,
} from './collection';
import { CATCHES, pickCatch, STYLES, type Catch } from './fish';

const [HERE, THERE] = ['aaaaaaaa', 'bbbbbbbb'];
const perch = (size: number): Catch => ({ kind: 'perch', size, style: 0 });
const total = (collection: Collection, find: Find) => {
  const caught = collection[find];
  return caught ? totalOf(caught) : 0;
};

test('there is a place for everything that can be caught', () => {
  const all = new Set(
    CATCHES.flatMap((kind) => Array.from({ length: STYLES }, (_, style) => findOf({ kind, size: 1, style }))),
  );
  expect([...all].toSorted()).toEqual([...FINDS].toSorted());
  expect(new Set(FINDS.map(nameOfFind)).size).toBe(FINDS.length);
  expect(nameOf({ kind: 'boot', size: 28, style: 4 })).toBe('Rain boot');
});

test('counts, and keeps the smallest, the biggest and the first', () => {
  let mine: Collection = {};
  for (const [i, size] of [20, 14, 31, 18].entries()) mine = addCatch(mine, perch(size), HERE, 1000 + i);
  expect(mine).toEqual({ perch: { counts: { [HERE]: 4 }, smallest: 14, biggest: 31, first: 1000 } });
});

test('two devices are brought together without counting anything twice', () => {
  const before = addCatch({}, perch(20), HERE, 1000);
  const mine = addCatch(before, perch(15), HERE, 3000);
  const theirs = addCatch(addCatch(before, perch(30), THERE, 2000), { kind: 'tuna', size: 90, style: 0 }, THERE, 2500);
  const both = joinCollections(mine, theirs);
  expect(both.perch).toEqual({ counts: { [HERE]: 2, [THERE]: 1 }, smallest: 15, biggest: 30, first: 1000 });
  expect(total(both, 'tuna')).toBe(1);
  // In any order, and as often as it takes
  expect(sameCollection(joinCollections(theirs, mine), both)).toBe(true);
  expect(sameCollection(joinCollections(joinCollections(both, mine), theirs), both)).toBe(true);
  expect(sameCollection(both, mine)).toBe(false);
});

test('is read back as it was, without what makes no sense', () => {
  const random = createRandom(5);
  let all: Collection = {};
  for (let i = 0; i < 3000; i++) all = addCatch(all, pickCatch(random), HERE, 1000 + i);
  expect(Object.keys(all).length).toBe(FINDS.length);
  expect(parseCollection(JSON.parse(JSON.stringify(all)))).toEqual(all);

  const good = { counts: { [HERE]: 1 }, smallest: 5, biggest: 6, first: 1000 };
  const wrong = [
    3,
    { ...good, counts: {} },
    { ...good, counts: { constructor: 3, [HERE]: -1 } },
    { ...good, smallest: 7 },
    { ...good, biggest: 1e9 },
    { ...good, first: 'today' },
  ];
  for (const one of wrong) expect(parseCollection({ perch: one, tuna: good, shark: good })).toEqual({ tuna: good });
  for (const one of [null, undefined, 'fish', []]) expect(parseCollection(one)).toEqual({});
});
