import { expect, test } from 'bun:test';

import { randomLook } from '@campfire/shared';

import { Camp } from '../camps/camp';
import { Kept, KEPT, MOST_KEPT } from './kept';

const LINES = 4;
/** They count as well. */
const EACH = LINES + 1;
/** What someone leaves behind who wrote a few lines. */
const leftBy = (player: string, camp: Camp, address: string | null, at = 0) => ({
  player,
  camp,
  address,
  at,
  from: 0,
  until: LINES,
  who: null,
  whom: { discordId: null, steamId: null, browser: null, name: player, look: randomLook() },
  lines: new Map([[null, Array.from({ length: LINES }, (_, number) => ({ text: 'x', number }))]]),
});
const camps = Array.from({ length: 3 }, () => new Camp()) as [Camp, Camp, Camp];
const [hub, own, other] = camps;
const TIMES = (3 * MOST_KEPT) / EACH;

test.each([
  ['one address at the same camp', () => hub, () => 'theirs'],
  ['one address at many camps', (i: number) => camps[i % 3]!, () => 'theirs'],
  ['many addresses at a camp of their own', () => own, (i: number) => `their ${i % 40}`],
  ['many without an address there', () => own, () => null],
])('%s can not push out what others wrote, nor fill the memory', (_, campOf, addressOf) => {
  const kept = new Kept();
  // Some of them together, as in one home
  for (let i = 0; i < 100; i++) kept.add(leftBy(`${i}`, i % 2 ? hub : other, `home ${i % 30}`));
  let most = 0;
  for (let i = 0; i < TIMES; i++) {
    kept.add(leftBy(`theirs ${i}`, campOf(i), addressOf(i)));
    most = Math.max(most, kept.many);
  }
  for (let i = 0; i < 100; i++) expect(kept.find(`${i}`)?.player).toBe(`${i}`);
  expect(most).toBeLessThanOrEqual(MOST_KEPT);
  const all = camps.flatMap((camp) => kept.at(camp));
  expect(all.length * EACH).toBe(kept.many);
  // The last ones of them are still there
  expect(kept.find('theirs 0')).toBeUndefined();
  expect(kept.find(`theirs ${TIMES - 1}`)).toBeDefined();
});

test('all of them are forgotten after a while', () => {
  const kept = new Kept();
  kept.add(leftBy('first', hub, 'home'));
  kept.add(leftBy('second', hub, 'home', 1000));
  kept.goOn(KEPT - 1);
  expect(kept.at(hub).length).toBe(2);
  kept.goOn(KEPT);
  expect([kept.find('first'), kept.find('second')?.player, kept.many]).toEqual([undefined, 'second', EACH]);
  kept.goOn(KEPT + 1000);
  expect([kept.at(hub), kept.many]).toEqual([[], 0]);
});
