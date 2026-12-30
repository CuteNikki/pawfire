import { expect, test } from 'bun:test';

import { EVERYONES_CAMP, randomLook, type Sky } from '@campfire/shared';

import { Camp } from './camp';
import { CampKeeper } from './camp-keeper';

function open(saved: Partial<Sky> | null) {
  const camp = new Camp();
  camp.join('anna', { type: 'join', name: 'anna', look: randomLook(), camp: null, browser: null }, () => {});
  const saves: Sky[] = [];
  const keeper = new CampKeeper(
    camp,
    async () => void saves.push(camp.savedSky()),
    async () => saved && { about: EVERYONES_CAMP, sky: saved },
  );
  return { camp, keeper, saves };
}

test('a camp is saved once something has changed, and is the same after a restart', async () => {
  const first = open(null);
  await first.keeper.update();
  expect(first.saves).toEqual([]);
  first.camp.handle('anna', { type: 'weather', change: 'snow' });
  first.camp.handle('anna', { type: 'time', moves: false });
  expect(first.keeper.isSaved).toBe(false);
  await first.keeper.update();
  await first.keeper.update();
  expect(first.saves.length).toBe(1);

  const second = open(first.saves[0] ?? null);
  await second.keeper.update();
  expect(second.camp.sky).toMatchObject({ weather: { picked: 'snow' }, time: { moves: false } });
  expect(second.saves).toEqual([]);

  // Changed before it was known what it was
  const third = open(first.saves[0] ?? null);
  third.camp.handle('anna', { type: 'weather', change: 'rain' });
  await third.keeper.update();
  expect(third.camp.sky).toMatchObject({ weather: { picked: 'rain' }, time: { moves: true } });
  expect(third.saves.length).toBe(1);
});

test('a camp stays open when it cannot be saved', async () => {
  const camp = new Camp();
  const keeper = new CampKeeper(camp, () => Promise.reject(new Error('gone')));
  camp.about = { ...camp.about, name: 'Another' };
  const { error } = console;
  console.error = () => {};
  await keeper.update();
  console.error = error;
  expect(keeper.isSaved).toBe(false);
});
