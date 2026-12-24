import { expect, test } from 'bun:test';

import {
  floorHeight,
  isBlocked,
  MAX_PLAYERS,
  randomLook,
  shoreNear,
  SPAWN,
  type Pose,
  type ServerEvent,
} from '@campfire/shared';

import { Camp } from './camp';

function setup() {
  const clock = { now: 0 };
  const camp = new Camp(() => clock.now);
  const join = (id: string, at?: Pose) => {
    const inbox: ServerEvent[] = [];
    camp.join(id, { type: 'join', name: id, look: randomLook(), at }, (event) => inbox.push(structuredClone(event)));
    return inbox;
  };
  return { camp, clock, join };
}

const poseAt = (x: number, z: number): Pose => ({ x, y: floorHeight(x, z), z, yaw: 0, speed: 0, grounded: true });

test('players learn who is there, who comes and who goes', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  const ben = join('ben');
  expect(anna.map((event) => event.type)).toEqual(['welcome', 'joined']);
  expect(ben[0]).toMatchObject({ type: 'welcome', you: 'ben', players: [{ id: 'anna' }, { id: 'ben' }] });
  camp.leave('ben');
  expect(anna.at(-1)).toEqual({ type: 'left', id: 'ben' });
  expect(camp.size).toBe(1);
});

test('moves are sent together, and only when there are any', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna');
  join('ben');
  const pose = poseAt(SPAWN.x + 1, SPAWN.z + 1);
  clock.now = 500;
  camp.handle('ben', { type: 'move', pose });
  camp.sendMoves();
  expect(anna.at(-1)).toEqual({ type: 'moves', time: 500, moves: [['ben', pose]] });
  const { length } = anna;
  camp.sendMoves();
  expect(anna.length).toBe(length);
});

test('a teleport is undone and nobody else sees it', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna');
  const ben = join('ben');
  const { length } = anna;
  clock.now = 100;
  camp.handle('ben', { type: 'move', pose: poseAt(0, 50) });
  camp.sendMoves();
  expect(ben.at(-1)?.type).toBe('correct');
  expect(anna.length).toBe(length);
});

test('someone who lost the connection comes back where they were, if that is a real place', () => {
  const { join } = setup();
  const dock = poseAt(0, 50);
  expect(join('anna', dock)[0]).toMatchObject({ players: [{ pose: dock }] });
  const ben = join('ben', { ...dock, y: 90 })[0];
  expect(ben?.type === 'welcome' && ben.players[1]?.pose.y).toBeLessThan(5);
});

test('sitting lasts until the player moves, for those who join later', () => {
  const { camp, clock, join } = setup();
  join('anna');
  camp.handle('anna', { type: 'emote', emote: 'sit' });
  expect(join('ben')[0]).toMatchObject({ players: [{ emote: 'sit' }, {}] });
  clock.now = 500;
  camp.handle('anna', { type: 'move', pose: poseAt(SPAWN.x + 1, SPAWN.z) });
  expect(join('cleo')[0]).toMatchObject({ players: [{ emote: null }, {}, {}] });
});

test('chat reaches everyone, but not as a flood', () => {
  const { camp, clock, join } = setup();
  join('anna');
  const ben = join('ben');
  const chats = () => ben.filter((event) => event.type === 'chat').length;
  for (let i = 0; i < 20; i++) camp.handle('anna', { type: 'chat', text: `${i}` });
  expect(chats()).toBe(5);
  clock.now = 5000;
  camp.handle('anna', { type: 'chat', text: 'again' });
  expect(chats()).toBe(6);
});

test('a camp fills up, with everyone on a free spot of their own', () => {
  const { camp, join } = setup();
  const inboxes = Array.from({ length: MAX_PLAYERS }, (_, i) => join(`p${i}`));
  expect(camp.isFull).toBe(true);
  const welcome = inboxes.at(-1)?.[0];
  if (welcome?.type !== 'welcome') throw new Error('No welcome');
  const spots = welcome.players.map(({ pose }) => pose);
  for (const spot of spots) {
    expect(isBlocked(spot.x, spot.z)).toBe(false);
    for (const other of spots) {
      if (other !== spot) expect(Math.hypot(spot.x - other.x, spot.z - other.z)).toBeGreaterThan(0.3);
    }
  }
});

test('those who dance along share one dance, also after the first one stops', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna');
  join('ben');
  clock.now = 1000;
  camp.handle('anna', { type: 'emote', emote: 'dance', seed: 7 });
  // The dancer learns when it began, too
  expect(anna.at(-1)).toEqual({ type: 'emote', id: 'anna', emote: 'dance', dance: { seed: 7, since: 1000 } });
  clock.now = 4000;
  camp.handle('ben', { type: 'emote', emote: 'dance', seed: 7 });
  expect(anna.at(-1)).toMatchObject({ id: 'ben', dance: { seed: 7, since: 1000 } });
  camp.handle('anna', { type: 'emote', emote: null });
  clock.now = 9000;
  camp.handle('anna', { type: 'emote', emote: 'dance', seed: 7 });
  expect(anna.at(-1)).toMatchObject({ id: 'anna', dance: { since: 1000 } });
  camp.handle('anna', { type: 'emote', emote: 'dance', seed: 8 });
  expect(anna.at(-1)).toMatchObject({ id: 'anna', dance: { seed: 8, since: 9000 } });
});

test('a dance ends when the dancer walks off', () => {
  const { camp, clock, join } = setup();
  join('anna');
  camp.handle('anna', { type: 'emote', emote: 'dance', seed: 7 });
  expect(join('ben')[0]).toMatchObject({ players: [{ emote: 'dance', dance: { seed: 7, since: 0 } }, {}] });
  clock.now = 500;
  camp.handle('anna', { type: 'move', pose: poseAt(SPAWN.x + 1, SPAWN.z) });
  expect(join('cleo')[0]).toMatchObject({ players: [{ emote: null, dance: null }, {}, {}] });
});

test('a hug takes two: one with open arms, and one close by who accepts', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna', poseAt(SPAWN.x, SPAWN.z));
  const ben = join('ben', poseAt(SPAWN.x + 0.5, SPAWN.z));
  const cleo = join('cleo', poseAt(SPAWN.x + 6, SPAWN.z));
  const hugs = (inbox: ServerEvent[]) => inbox.filter((event) => event.type === 'emote' && event.emote === 'hug');
  camp.handle('ben', { type: 'touch', touch: 'hug', to: 'anna' });
  camp.handle('anna', { type: 'emote', emote: 'openArms' });
  camp.handle('cleo', { type: 'touch', touch: 'hug', to: 'anna' });
  expect(hugs(cleo)).toEqual([]);
  clock.now = 700;
  camp.handle('ben', { type: 'touch', touch: 'hug', to: 'anna' });
  const dance = { seed: 700, since: 700 };
  for (const inbox of [anna, ben, cleo]) {
    expect(hugs(inbox)).toEqual([
      { type: 'emote', id: 'ben', emote: 'hug', dance, to: 'anna' },
      { type: 'emote', id: 'anna', emote: 'hug', dance, to: 'ben' },
    ]);
  }
  // Once per time the arms are open
  camp.handle('ben', { type: 'touch', touch: 'hug', to: 'anna' });
  expect(hugs(anna).length).toBe(2);
});

test('pats reach whoever is close, whatever they are doing', () => {
  const { camp, join } = setup();
  const anna = join('anna', poseAt(SPAWN.x, SPAWN.z));
  join('ben', poseAt(SPAWN.x + 0.8, SPAWN.z));
  join('cleo', poseAt(SPAWN.x + 6, SPAWN.z));
  camp.handle('anna', { type: 'emote', emote: 'sit' });
  camp.handle('ben', { type: 'touch', touch: 'pat', to: 'anna' });
  expect(anna.at(-1)).toEqual({ type: 'emote', id: 'ben', emote: 'pat', dance: null, to: 'anna' });
  const { length } = anna;
  for (const to of ['anna', 'cleo', 'nobody']) camp.handle('cleo', { type: 'touch', touch: 'pat', to });
  expect(anna.length).toBe(length);
  // Whoever is patted stays seated
  expect(join('dora')[0]).toMatchObject({ players: [{ emote: 'sit' }, {}, {}, {}] });
});

test('a whisper reaches one player and nobody else', () => {
  const { camp, join } = setup();
  const [anna, ben, cleo] = [join('anna'), join('ben'), join('cleo')];
  const chats = (inbox: ServerEvent[]) => inbox.filter((event) => event.type === 'chat');
  camp.handle('anna', { type: 'chat', text: 'psst', to: 'ben' });
  const whisper = { type: 'chat', id: 'anna', name: 'anna', text: 'psst', to: 'ben' } as const;
  expect(chats(anna)).toEqual([whisper]);
  expect(chats(ben)).toEqual([whisper]);
  // Someone who has left doesn't make it a message to everyone
  camp.handle('anna', { type: 'chat', text: 'still there?', to: 'gone' });
  expect(chats(cleo)).toEqual([]);
  expect(chats(anna).length).toBe(1);
});

test('whoever goes under in deep water comes back on the beach, and nowhere else', () => {
  const { camp, clock, join } = setup();
  const [x, z] = [58, 0];
  const mia = join('mia', { x, y: -1.8, z, yaw: 0, speed: 0, grounded: false });
  clock.now = 100;
  const shore = shoreNear(x, z);
  const back = { ...shore, y: floorHeight(shore.x, shore.z) + 0.5, yaw: 0, speed: 0, grounded: false };
  camp.handle('mia', { type: 'move', pose: { ...back, x: -back.x, z: -back.z } });
  expect(mia.at(-1)?.type).toBe('correct');
  mia.length = 0;
  camp.handle('mia', { type: 'move', pose: back });
  expect(mia).toEqual([]);
});

test('floaties show to everyone, also to those who join later', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  join('ben');
  camp.handle('ben', { type: 'floatie', on: true });
  expect(anna.at(-1)).toEqual({ type: 'floatie', id: 'ben', on: true });
  expect(join('cleo')[0]).toMatchObject({ players: [{ floatie: false }, { floatie: true }, {}] });
});
