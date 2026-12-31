import { expect, test } from 'bun:test';

import { FIRST_LOOKS, lookAt, LOOKS_VERSION, randomLook, type Look } from './looks';
import { joinKept, keepUnknown, KEPT_LOOKS, mergeSaves, parseSave, sameSave, type Save } from './saves';

/** A few that are surely different. */
const looks = Array.from({ length: 30 }, () => randomLook()).filter(
  (look, i, all) => all.findIndex((other) => JSON.stringify(other) === JSON.stringify(look)) === i,
);
const [a, b, c, d] = looks as [Look, Look, Look, Look];
const base: Save = { name: 'Mochi', look: a, kept: [a, b], catches: {} };

test('a save is read back as it was, and nonsense is not', () => {
  expect(parseSave(JSON.parse(JSON.stringify(base)))).toEqual(base);
  expect(parseSave({ ...base, name: '  Mo\nchi ' })?.name).toBe('Mo chi');
  expect(parseSave({ ...base, kept: [a, a, 'cat', null, b] })?.kept).toEqual([a, b]);
  expect(parseSave({ ...base, kept: looks })?.kept.length).toBe(KEPT_LOOKS);
  for (const wrong of [null, 'cat', {}, { ...base, look: 'cat' }, { ...base, kept: 3 }, { ...base, name: ['Mochi'] }])
    expect(parseSave(wrong)).toBeNull();
});

test('only what one device changed counts', () => {
  const mine = { ...base, name: 'Biscuit', kept: [a, b, c] };
  const theirs = { ...base, look: d, kept: [b] };
  expect(mergeSaves(base, mine, theirs, 'theirs')).toEqual({ ...base, name: 'Biscuit', look: d, kept: [b, c] });
});

test('where both changed the same thing, the newer one counts', () => {
  const [mine, theirs] = [
    { ...base, look: c },
    { ...base, look: d },
  ];
  expect(mergeSaves(base, mine, theirs, 'mine').look).toEqual(c);
  expect(mergeSaves(base, mine, theirs, 'theirs').look).toEqual(d);
});

test('a character removed on one device stays gone', () => {
  expect(mergeSaves(base, { ...base, kept: [a] }, base, 'theirs').kept).toEqual([a]);
  expect(mergeSaves(base, base, { ...base, kept: [a] }, 'mine').kept).toEqual([a]);
  expect(sameSave(mergeSaves(base, base, base, 'mine'), base)).toBe(true);
});

test('what was caught on either device counts, and saves from before there was a collection still work', () => {
  const caught = { counts: { aaaaaaaa: 2 }, smallest: 5, biggest: 9, first: 1000 };
  const merged = mergeSaves(
    base,
    { ...base, catches: { minnow: caught } },
    { ...base, catches: { perch: caught } },
    'mine',
  );
  expect(merged.catches).toEqual({ minnow: caught, perch: caught });
  expect(sameSave(merged, base)).toBe(false);
  const { catches: _, ...old } = base;
  expect(parseSave(old)).toEqual(base);
});

test('what does not fit stays behind', () => {
  const { kept, left } = joinKept(looks.slice(0, 10), looks.slice(8, 15));
  expect(kept).toEqual(looks.slice(0, KEPT_LOOKS));
  expect(left).toEqual(looks.slice(KEPT_LOOKS, 15));
});

test('a game that is older than some looks does not take them away', () => {
  const crowned: Look = { ...a, hat: 'tiara', mouth: 'pout' };
  const stored: Save = { ...base, look: crowned, kept: [crowned, b] };
  const seen = lookAt(FIRST_LOOKS, crowned);
  expect(seen).not.toEqual(crowned);
  const sent = { ...stored, name: 'Biscuit', look: seen, kept: [seen, b] };
  // Games from before there was a version don't send one
  for (const version of [FIRST_LOOKS, undefined, 'new', null])
    expect(keepUnknown(stored, sent, version)).toEqual({ ...stored, name: 'Biscuit' });
  // Whoever knows them has taken them off
  expect(keepUnknown(stored, sent, LOOKS_VERSION)).toEqual(sent);
  expect(keepUnknown(null, sent, FIRST_LOOKS)).toEqual(sent);
});

test('what an older game does change counts', () => {
  const crowned: Look = { ...a, hat: 'tiara', mouth: 'pout' };
  const stored: Save = { ...base, look: crowned, kept: [crowned] };
  const seen = lookAt(FIRST_LOOKS, crowned);
  const eyes = a.eyes === 'sea' ? 'leaf' : 'sea';
  // Other eyes, with the same hat and mouth as before
  expect(keepUnknown(stored, { ...stored, look: { ...seen, eyes }, kept: [] }, FIRST_LOOKS)).toEqual({
    ...stored,
    look: { ...crowned, eyes },
    kept: [],
  });
  // Another hat, and only the mouth from before
  expect(keepUnknown(stored, { ...stored, look: { ...seen, hat: 'frog' } }, FIRST_LOOKS).look).toEqual({
    ...crowned,
    hat: 'frog',
  });
  // Another character doesn't get them
  const other: Look = { ...seen, species: a.species === 'fox' ? 'bear' : 'fox' };
  expect(keepUnknown(stored, { ...stored, look: other }, FIRST_LOOKS).look).toEqual(other);
});

test('characters that look the same to an older game all stay', () => {
  // Without what an older game doesn't know, so that only the hat makes a difference
  const known = lookAt(FIRST_LOOKS, a);
  const [bare, crowned] = [
    { ...known, hat: 'none', mouth: 'cat' },
    { ...known, hat: 'tiara', mouth: 'cat' },
  ] as [Look, Look];
  const stored: Save = { ...base, look: bare, kept: [bare, crowned] };
  expect(lookAt(FIRST_LOOKS, crowned)).toEqual({ ...bare, hat: lookAt(FIRST_LOOKS, crowned).hat });
  const seen = stored.kept.map((look) => lookAt(FIRST_LOOKS, look));
  expect(keepUnknown(stored, { ...stored, kept: seen }, FIRST_LOOKS)).toEqual(stored);
  const many = { ...stored, kept: [crowned, ...looks].slice(0, KEPT_LOOKS) };
  expect(keepUnknown(many, { ...many, kept: looks.slice(0, KEPT_LOOKS) }, FIRST_LOOKS).kept.length).toBeLessThanOrEqual(
    KEPT_LOOKS,
  );
});
