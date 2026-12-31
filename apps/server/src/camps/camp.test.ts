import { describe, expect, test } from 'bun:test';

import {
  beside,
  CATCHES,
  DAY_LENGTH,
  emptyTable,
  EVERYONES_CAMP,
  GAMES,
  hasAurora,
  hasSnow,
  hourAt,
  HUB_PLAYERS,
  Land,
  landOf,
  OFFER_TIME,
  randomLook,
  seatAt,
  SNOWBALL,
  SPELL,
  TABLES,
  tablesOn,
  THINK_TIME,
  type CampEdit,
  type Pose,
  type Role,
  type ServerEvent,
  type Snack,
} from '@campfire/shared';

import { Ping } from '../ping';
import { Camp } from './camp';

const land = new Land(landOf(EVERYONES_CAMP));
const SPAWN = land.spawn;
const [dock] = land.decks;
if (!dock) throw new Error('No dock');
/** A spot along the dock, or out at sea. */
const along = (distance: number) => beside(dock, dock.rotation, distance);
const END = along(dock.length - 1);

function setup() {
  const clock = { now: 0 };
  const camp = new Camp(() => clock.now);
  /** Everyone starts at the same spot, unless they should get one of the camp's. */
  const join = (id: string, at: Pose | undefined = poseAt(SPAWN.x, SPAWN.z)) => {
    const inbox: ServerEvent[] = [];
    const browser = `browser of ${id}`;
    camp.join(id, { type: 'join', name: id, look: randomLook(), camp: null, browser, at }, (event) =>
      inbox.push(structuredClone(event)),
    );
    return inbox;
  };
  return { camp, clock, join };
}

/** No spot that anyone can be at, so that the camp finds them one. */
const NOWHERE: Pose = { x: 0, y: 500, z: 0, yaw: 0, speed: 0, grounded: true };
const poseAt = (x: number, z: number): Pose => ({ x, y: land.floorHeight(x, z), z, yaw: 0, speed: 0, grounded: true });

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
  expect(anna.at(-1)).toEqual({ type: 'moves', time: 500, moves: [[1, pose]] });
  const { length } = anna;
  camp.sendMoves();
  expect(anna.length).toBe(length);
});

test('everyone learns in which way someone walks, also who comes when they are on their way', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  join('ben');
  const pose: Pose = { ...poseAt(SPAWN.x + 1, SPAWN.z + 1), speed: 3.6, gait: 9 };
  camp.handle('ben', { type: 'move', pose });
  camp.sendMoves();
  expect(anna.at(-1)).toMatchObject({ type: 'moves', moves: [[1, { gait: 9 }]] });
  expect(join('cleo')[0]).toMatchObject({ players: [{ id: 'anna' }, { id: 'ben', pose: { gait: 9 } }, {}] });
});

test('everyone learns how far down someone is, also who comes later', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  join('ben');
  const pose: Pose = { ...poseAt(SPAWN.x + 1, SPAWN.z + 1), low: 2 };
  camp.handle('ben', { type: 'move', pose });
  camp.sendMoves();
  expect(anna.at(-1)).toMatchObject({ type: 'moves', moves: [[1, { low: 2 }]] });
  expect(join('cleo')[0]).toMatchObject({ players: [{ id: 'anna' }, { id: 'ben', pose: { low: 2 } }, {}] });
});

test('everyone learns who dozes, also who comes later, and that they go on sitting', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  join('ben');
  camp.handle('ben', { type: 'emote', emote: 'sit' });
  const { pose: at } = (join('dora')[0] as Extract<ServerEvent, { type: 'welcome' }>).players[1]!;
  camp.handle('ben', { type: 'move', pose: { ...at, dozes: true } });
  camp.sendMoves();
  expect(anna.at(-1)).toMatchObject({ type: 'moves', moves: [[1, { dozes: true }]] });
  expect(join('cleo')[0]).toMatchObject({ players: [{}, { id: 'ben', emote: 'sit', pose: { dozes: true } }, {}, {}] });
});

test('whoever is not heard of for long dozes, until they are again', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna');
  const seen = () => {
    camp.goOn();
    camp.sendMoves();
    const last = anna.at(-1);
    return last?.type === 'moves' ? last.moves.find(([number]) => number === 1)?.[1].dozes : undefined;
  };
  join('ben');
  camp.handle('anna', { type: 'weather', change: 'clear' });
  clock.now = 200_000;
  // An older game never says that it goes on
  expect(seen()).toBeUndefined();
  camp.handle('ben', { type: 'awake' });
  clock.now += 80_000;
  expect(seen()).toBeUndefined();
  clock.now += 11_000;
  expect(seen()).toBe(true);
  camp.handle('ben', { type: 'awake' });
  expect(seen()).toBeUndefined();
  expect(join('cleo')[0]).toMatchObject({ players: [{}, { pose: { grounded: true } }, {}] });
  // Not in the middle of a dance
  camp.handle('ben', { type: 'emote', emote: 'dance', seed: 1 });
  clock.now += 100_000;
  expect(seen()).toBeUndefined();
});

test('nobody is seen flying just because they say so', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  join('ben');
  const pose = poseAt(SPAWN.x + 1, SPAWN.z + 1);
  const seen = () => {
    camp.handle('ben', { type: 'move', pose: { ...pose, flies: true } });
    camp.sendMoves();
    const last = anna.at(-1);
    return last?.type === 'moves' && last.moves[0]?.[1].flies;
  };
  expect(seen()).toBeUndefined();
  camp.setRole('ben', 'moderator');
  camp.haunt('ben', { flying: true });
  expect(seen()).toBe(true);
});

test('those far away hear less often of someone who walks, but at once of where they end up', () => {
  const { camp, clock, join } = setup();
  const [near, far] = [join('near'), join('far', poseAt(END.x, END.z))];
  const at = SPAWN.z > 0 ? -1 : 1;
  join('ben');
  const count = (inbox: ServerEvent[]) => inbox.filter(({ type }) => type === 'moves').length;
  const walk = (turns: number, speed: number) => {
    for (let i = 0; i < turns; i++) {
      clock.now += 1000 / 15;
      camp.handle('ben', { type: 'move', pose: { ...poseAt(SPAWN.x, SPAWN.z + at * 0.1 * (i % 5)), speed } });
      camp.sendMoves();
    }
  };
  walk(20, 1.5);
  expect(count(near)).toBe(20);
  expect(count(far)).toBe(5);
  walk(1, 0);
  expect(count(far)).toBe(6);
  expect(far.at(-1)).toMatchObject({ moves: [[2, { speed: 0 }]] });
});

test('numbers are given out again', () => {
  const { camp, join } = setup();
  for (const id of ['anna', 'ben', 'cleo']) join(id);
  camp.leave('ben');
  expect(join('dora')[0]).toMatchObject({ players: [{ number: 0 }, { number: 2 }, { number: 1 }] });
});

test('whoever is stuck gets back to the fire, and everyone sees them there', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  const ben = join('ben', poseAt(along(5).x, along(5).z));
  camp.handle('ben', { type: 'respawn' });
  const moved = ben.at(-1);
  if (moved?.type !== 'correct') throw new Error('Still there');
  expect(Math.hypot(moved.pose.x, moved.pose.z)).toBeLessThan(land.clearing);
  camp.sendMoves();
  expect(anna.at(-1)).toMatchObject({ type: 'moves', moves: [[1, moved.pose]] });
});

test('another island takes everyone back to the fire', () => {
  const owned = new Camp(() => 0, undefined, undefined, { ...EVERYONES_CAMP, code: 'ABC' }, { account: 'mia' });
  const inbox: ServerEvent[] = [];
  const send = (event: ServerEvent) => void inbox.push(structuredClone(event));
  const at = poseAt(along(5).x, along(5).z);
  owned.join('mia', { type: 'join', name: 'mia', look: randomLook(), camp: 'ABC', browser: null, at }, send, 'mia');
  expect(inbox[0]).toMatchObject({ players: [{ pose: at }] });
  const { code: _, ...details } = { ...EVERYONES_CAMP, name: 'Elsewhere', size: 4 as const };
  owned.handle('mia', { type: 'details', details });
  expect(inbox.at(-1)).toMatchObject({ type: 'about', about: { name: 'Elsewhere' } });
  owned.handle('mia', { type: 'details', details: { ...details, seed: 77 } });
  expect(inbox.slice(-2)).toMatchObject([{ type: 'about', about: { seed: 77 } }, { type: 'correct' }]);
  // One of another size with the same seed is another one as well
  owned.handle('mia', { type: 'details', details: { ...details, island: 'small', seed: 77 } });
  expect(inbox.slice(-2)).toMatchObject([{ type: 'about', about: { island: 'small' } }, { type: 'correct' }]);
  const moved = inbox.at(-1);
  if (moved?.type !== 'correct') throw new Error('Still there');
  expect(Math.hypot(moved.pose.x, moved.pose.z)).toBeLessThan(new Land(landOf({ island: 'small', seed: 77 })).clearing);
  expect([owned.land.size, owned.land.seed]).toEqual(['small', 77]);
});

test('on another island, those who are there hear what is at its tables', () => {
  const about = { ...EVERYONES_CAMP, code: 'ABC', island: 'small' as const, seed: 77 };
  const owned = new Camp(() => 0, undefined, undefined, about, { account: 'mia' });
  const inbox: ServerEvent[] = [];
  const send = (event: ServerEvent) => void inbox.push(structuredClone(event));
  owned.join('mia', { type: 'join', name: 'mia', look: randomLook(), camp: 'ABC', browser: null }, send, 'mia');
  expect(inbox).toMatchObject([{ type: 'welcome', tables: [] }]);
  const { code: _, ...details } = { ...EVERYONES_CAMP, size: 4 as const };
  owned.handle('mia', { type: 'details', details });
  const seats = [null, null];
  const heard = tablesOn(land.props).map((_prop, table) => ({ type: 'table', table, state: { seats, moves: null } }));
  expect(heard.length).toBeGreaterThan(0);
  expect(inbox.slice(1)).toMatchObject([{ type: 'about', about: { seed: land.seed } }, ...heard, { type: 'correct' }]);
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
  const there = poseAt(END.x, END.z);
  expect(join('anna', there)[0]).toMatchObject({ players: [{ pose: there }] });
  const ben = join('ben', { ...there, y: 90 })[0];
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

test('what someone does is told apart from what they say', () => {
  const { camp, join } = setup();
  join('anna');
  const ben = join('ben');
  camp.handle('anna', { type: 'chat', text: 'looks at the stars', action: true });
  camp.handle('anna', { type: 'chat', text: 'hi' });
  expect(ben.slice(-2)).toEqual([
    { type: 'chat', id: 'anna', name: 'anna', text: 'looks at the stars', action: true },
    { type: 'chat', id: 'anna', name: 'anna', text: 'hi' },
  ]);
});

test('everyone sees the same side of a die or a coin, but not as a flood', () => {
  let next = 0;
  const camp = new Camp(
    () => 0,
    () => next,
  );
  const inboxes = ['anna', 'ben'].map((id) => {
    const inbox: ServerEvent[] = [];
    camp.join(id, { type: 'join', name: id, look: randomLook(), camp: null, browser: null }, (event) =>
      inbox.push(event),
    );
    return inbox;
  });
  const rolls = (inbox: ServerEvent[] = []) => inbox.filter((event) => event.type === 'roll');
  for (const [of, chance] of [
    ['dice', 0],
    ['dice', 0.999],
    ['coin', 0],
    ['coin', 0.999],
  ] as const) {
    next = chance;
    camp.handle('anna', { type: 'roll', of });
  }
  const [anna, ben] = inboxes.map(rolls);
  expect(anna?.map(({ of, side }) => [of, side])).toEqual([
    ['dice', 1],
    ['dice', 6],
    ['coin', 1],
    ['coin', 2],
  ]);
  expect(ben).toEqual(anna);
  expect(ben?.[0]).toEqual({ type: 'roll', id: 'anna', name: 'anna', of: 'dice', side: 1 });
  for (let i = 0; i < 20; i++) camp.handle('anna', { type: 'roll', of: 'dice' });
  expect(rolls(inboxes[1]).length).toBe(5);
});

test('a camp fills up, with everyone on a free spot of their own', () => {
  const { camp, join } = setup();
  const inboxes = Array.from({ length: HUB_PLAYERS }, (_, i) => join(`p${i}`, NOWHERE));
  expect(camp.isFull).toBe(true);
  const welcome = inboxes.at(-1)?.[0];
  if (welcome?.type !== 'welcome') throw new Error('No welcome');
  const spots = welcome.players.map(({ pose }) => pose);
  for (const spot of spots) {
    expect(land.isBlocked(spot.x, spot.z)).toBe(false);
    expect(Math.hypot(spot.x, spot.z)).toBeLessThan(land.clearing);
    for (const other of spots) {
      if (other !== spot) expect(Math.hypot(spot.x - other.x, spot.z - other.z)).toBeGreaterThan(0.9);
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
  expect(anna.at(-1)).toMatchObject({ type: 'emote', id: 'anna', emote: 'dance', dance: { seed: 7, since: 1000 } });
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

test('a hug takes two: one with open arms, and the one they are for close by', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna', poseAt(SPAWN.x, SPAWN.z));
  const ben = join('ben', poseAt(SPAWN.x + 0.5, SPAWN.z));
  const cleo = join('cleo', poseAt(SPAWN.x - 0.5, SPAWN.z));
  const hugs = (inbox: ServerEvent[]) => inbox.filter((event) => event.type === 'emote' && event.emote === 'hug');
  camp.handle('ben', { type: 'touch', touch: 'hug', to: 'anna' });
  camp.handle('anna', { type: 'emote', emote: 'openArms' });
  camp.handle('ben', { type: 'touch', touch: 'hug', to: 'anna' });
  camp.handle('anna', { type: 'emote', emote: 'openArms', to: 'ben' });
  expect(cleo.at(-1)).toMatchObject({ id: 'anna', emote: 'openArms', to: 'ben' });
  // Just as close, but nobody asked them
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

test('two who go up to each other for a hug get one, whoever is there first', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna', poseAt(SPAWN.x, SPAWN.z));
  const ben = join('ben', poseAt(SPAWN.x + 0.5, SPAWN.z));
  join('cleo', poseAt(SPAWN.x - 0.5, SPAWN.z));
  const hugs = (inbox: ServerEvent[]) =>
    inbox.filter((event) => event.type === 'emote' && event.emote === 'hug').length;
  const goUp = (id: string, to: string) => camp.handle(id, { type: 'touch', touch: 'hug', to });
  // Both have closed their arms on the way
  goUp('anna', 'ben');
  goUp('cleo', 'anna');
  goUp('ben', 'cleo');
  expect(hugs(anna)).toBe(0);
  clock.now += 1500;
  goUp('ben', 'anna');
  expect([hugs(anna), hugs(ben)]).toEqual([2, 2]);
  // Once, and only for a moment
  goUp('anna', 'ben');
  expect(hugs(anna)).toBe(2);
  clock.now += 2500;
  goUp('ben', 'anna');
  expect(hugs(anna)).toBe(2);
  // Whoever has gone somewhere else doesn't want it anymore
  camp.handle('ben', { type: 'move', pose: poseAt(SPAWN.x + 0.6, SPAWN.z) });
  goUp('anna', 'ben');
  expect(hugs(anna)).toBe(2);
  // Nor does whoever does something else by now
  clock.now += 2500;
  goUp('ben', 'anna');
  camp.handle('ben', { type: 'emote', emote: 'dance' });
  goUp('anna', 'ben');
  expect(hugs(anna)).toBe(2);
});

test('pats reach whoever is close, whatever they are doing', () => {
  const { camp, join } = setup();
  const anna = join('anna', poseAt(SPAWN.x, SPAWN.z));
  join('ben', poseAt(SPAWN.x + 0.8, SPAWN.z));
  join('cleo', poseAt(SPAWN.x + 6, SPAWN.z));
  camp.handle('anna', { type: 'emote', emote: 'sit' });
  camp.handle('ben', { type: 'touch', touch: 'pat', to: 'anna', seed: 3 });
  // How it looks goes along, to be the same for everyone
  expect(anna.at(-1)).toEqual({ type: 'emote', id: 'ben', emote: 'pat', dance: null, to: 'anna', seed: 3 });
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

describe('writing something', () => {
  const typing = (inbox: ServerEvent[]) => inbox.flatMap((event) => (event.type === 'typing' ? [event.on] : []));

  test('everyone else sees it, until they stop or send it', () => {
    const { camp, join } = setup();
    const [anna, ben] = [join('anna'), join('ben')];
    camp.handle('anna', { type: 'typing', on: true });
    expect(ben.at(-1)).toEqual({ type: 'typing', id: 'anna', on: true });
    camp.handle('anna', { type: 'typing', on: false });
    // Only once
    camp.handle('anna', { type: 'typing', on: false });
    expect(typing(ben)).toEqual([true, false]);
    camp.handle('anna', { type: 'typing', on: true });
    camp.handle('anna', { type: 'chat', text: 'hi' });
    expect(ben.slice(-2).map(({ type }) => type)).toEqual(['typing', 'chat']);
    expect(typing(ben)).toEqual([true, false, true, false]);
    expect(typing(anna)).toEqual([]);
  });

  test('a whisper is only seen by the one who gets it', () => {
    const { camp, join } = setup();
    const [, ben, cleo] = [join('anna'), join('ben'), join('cleo')];
    camp.handle('anna', { type: 'typing', on: true, to: 'ben' });
    expect([typing(ben), typing(cleo)]).toEqual([[true], []]);
    // On to someone else, and then to everyone
    camp.handle('anna', { type: 'typing', on: true, to: 'cleo' });
    expect([typing(ben), typing(cleo)]).toEqual([[true, false], [true]]);
    camp.handle('anna', { type: 'typing', on: true });
    expect([typing(ben), typing(cleo)]).toEqual([
      [true, false, true],
      [true, false, true],
    ]);
    camp.handle('anna', { type: 'typing', on: true, to: 'gone' });
    camp.handle('anna', { type: 'typing', on: true, to: 'anna' });
    expect([typing(ben).at(-1), typing(cleo).at(-1)]).toEqual([false, false]);
  });

  test('it always ends, however often they begin', () => {
    const { camp, join } = setup();
    const [, ben] = [join('anna'), join('ben')];
    for (let i = 0; i < 50; i++) camp.handle('anna', { type: 'typing', on: true });
    camp.handle('anna', { type: 'typing', on: false });
    expect(typing(ben).length).toBeLessThan(20);
    expect(typing(ben).at(-1)).toBe(false);
  });
});

describe('at a table', () => {
  const props = tablesOn(land.props);
  const table = props.findIndex(({ shape }) => GAMES[shape] === 'ticTacToe');
  const by = (seat: 0 | 1, away = 0): Pose => {
    const { x, z } = seatAt(props[table]!, seat);
    return poseAt(x + away, z);
  };
  const put = (to: number) => ({ from: null, to });

  /** Anna and Ben sit at opposite sides, where Anna begins as she was there first, and Cleo watches. */
  const sitDown = () => {
    const all = setup();
    const { camp, join } = all;
    const [anna, ben, cleo] = [join('anna', by(0)), join('ben', by(1)), join('cleo')];
    camp.handle('anna', { type: 'sit-down', table, seat: 0, game: 'ticTacToe' });
    expect(cleo.at(-1)).toMatchObject({ type: 'table', table, state: { seats: ['anna', null], moves: null } });
    camp.handle('ben', { type: 'sit-down', table, seat: 1, game: 'ticTacToe' });
    const play = (id: string, to: number, at: number) => camp.handle(id, { type: 'play', move: put(to), at });
    return { ...all, anna, ben, cleo, play };
  };

  test('a game begins with two, for everyone to see, and goes on until someone wins', () => {
    const { camp, cleo, play, join } = sitDown();
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', 'ben'], first: 0, moves: [], ended: null } });
    play('ben', 0, 0);
    expect(cleo.at(-1)?.type).toBe('table');
    play('anna', 4, 0);
    expect(cleo.at(-1)).toMatchObject({ type: 'played', table, move: put(4) });
    const { length } = cleo;
    // Not twice, not where something is, not for another position, and not by others
    play('anna', 0, 1);
    play('ben', 4, 1);
    play('ben', 0, 0);
    play('cleo', 0, 1);
    expect(cleo.length).toBe(length);
    play('ben', 0, 1);
    play('anna', 2, 2);
    expect(join('dora')[0]).toMatchObject({
      tables: { [table]: { moves: [put(4), put(0), put(2)] } },
    });
    play('ben', 1, 3);
    play('anna', 6, 4);
    expect(cleo.at(-1)).toMatchObject({ type: 'table', state: { ended: { winner: 0, how: 'played' } } });
    // Once more, with the other one beginning
    camp.handle('anna', { type: 'next-game', game: 'ticTacToe' });
    expect(cleo.at(-1)).toMatchObject({ state: { wants: ['ticTacToe', null], moves: { length: 5 } } });
    camp.handle('ben', { type: 'next-game', game: 'ticTacToe' });
    expect(cleo.at(-1)).toMatchObject({ state: { first: 1, moves: [], ended: null, wants: [null, null] } });
  });

  test('any game can be played at any table, once both want the same', () => {
    const { camp, clock, join } = setup();
    const cleo = join('cleo');
    join('anna', by(0));
    join('ben', by(1));
    camp.handle('anna', { type: 'sit-down', table, seat: 0, game: 'chess' });
    expect(cleo.at(-1)).toMatchObject({ state: { game: 'chess', seats: ['anna', null], moves: null } });
    // She changes her mind while she waits, which Ben hasn't seen yet
    camp.handle('anna', { type: 'next-game', game: 'connectFour' });
    expect(cleo.at(-1)).toMatchObject({ state: { game: 'connectFour', seats: ['anna', null] } });
    camp.handle('ben', { type: 'sit-down', table, seat: 1, game: 'chess' });
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', null] } });
    camp.handle('ben', { type: 'sit-down', table, seat: 1, game: 'connectFour' });
    expect(cleo.at(-1)).toMatchObject({ state: { game: 'connectFour', seats: ['anna', 'ben'], moves: [] } });

    // Not in the middle of a game
    const { length } = cleo;
    camp.handle('ben', { type: 'next-game', game: 'checkers' });
    expect(cleo.length).toBe(length);
    camp.handle('ben', { type: 'give-up' });
    camp.handle('ben', { type: 'next-game', game: 'checkers' });
    expect(cleo.at(-1)).toMatchObject({ state: { game: 'connectFour', wants: [null, 'checkers'] } });
    clock.now = 3000;
    camp.handle('anna', { type: 'next-game', game: 'connectFour' });
    expect(cleo.at(-1)).toMatchObject({ state: { ended: { winner: 0 }, wants: ['connectFour', 'checkers'] } });
    camp.handle('anna', { type: 'next-game', game: 'checkers' });
    expect(cleo.at(-1)).toMatchObject({ state: { game: 'checkers', first: 1, moves: [], ended: null } });

    // The last one stays on the table
    camp.handle('anna', { type: 'get-up' });
    camp.handle('ben', { type: 'get-up' });
    expect(cleo.at(-1)).toMatchObject({ state: emptyTable('checkers') });
  });

  test('nobody gets a seat that is taken, or far away, or two of them', () => {
    const { camp, cleo, join } = sitDown();
    camp.handle('cleo', { type: 'sit-down', table, seat: 0, game: 'ticTacToe' });
    expect(cleo.at(-1)).toMatchObject({ type: 'table', state: { seats: ['anna', 'ben'] } });
    camp.handle('cleo', { type: 'sit-down', table: table ? 0 : 1, seat: 0, game: 'chess' });
    expect(cleo.at(-1)).toMatchObject({ type: 'table', state: { seats: [null, null] } });
    camp.handle('ben', { type: 'get-up' });
    camp.handle('anna', { type: 'sit-down', table, seat: 1, game: 'ticTacToe' });
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', null] } });
    expect(join('dora')[0]).toMatchObject({ tables: { length: TABLES.length } });
    camp.handle('dora', { type: 'sit-down', table: 99, seat: 0, game: 'chess' });
  });

  test('giving up, getting up and walking off lose the game', () => {
    for (const [event, how] of [
      [{ type: 'give-up' }, 'gaveUp'],
      [{ type: 'get-up' }, 'left'],
      [{ type: 'respawn' }, 'left'],
    ] as const) {
      const { camp, cleo } = sitDown();
      camp.handle('anna', event);
      const said = cleo.findLast((one) => one.type === 'table');
      expect(said).toMatchObject({ state: { ended: { winner: 1, how } } });
    }
    const { camp, clock, cleo } = sitDown();
    clock.now = 3000;
    camp.handle('ben', { type: 'move', pose: by(1, 3.5) });
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', null], ended: { winner: 0, how: 'left' } } });
    // The board is empty again once nobody is there
    camp.handle('anna', { type: 'get-up' });
    expect(cleo.at(-1)).toMatchObject({ state: emptyTable('ticTacToe') });
  });

  test('only someone who lost the connection is back, and only as who they were', () => {
    const { camp, clock, join } = setup();
    const anna = join('anna');
    const look = randomLook();
    let count = 0;
    /** Ben goes, and comes as another one. Whether the others hear that he is back. */
    const isBack = (isLost: boolean, more = {}, after = 1000) => {
      const was = `ben${count++}`;
      const event = { type: 'join' as const, name: 'ben', look, camp: null, browser: 'browser of ben' };
      camp.join(was, event, () => {});
      camp.leave(was, isLost);
      clock.now += after;
      camp.join(`ben${count}`, { ...event, was, ...more }, () => {});
      const last = anna.at(-1);
      camp.leave(`ben${count++}`);
      return last?.type === 'joined' && last.isBack === true;
    };
    expect(isBack(true)).toBe(true);
    // Sent out
    expect(isBack(false)).toBe(false);
    expect(isBack(true, {}, 60_000)).toBe(false);
    // Nobody hears who that was
    expect(isBack(true, { name: 'bert' })).toBe(false);
    expect(isBack(true, { look: { ...look, fur: '#123456' } })).toBe(false);
    // Everyone knows his id, but not his browser's
    expect(isBack(true, { browser: 'browser of eve' })).toBe(false);
    expect(isBack(true, { browser: null })).toBe(false);
    expect(isBack(true, { was: undefined })).toBe(false);
    // Lost once and sent out after that
    camp.join('b', { type: 'join', name: 'ben', look, camp: null, browser: 'browser of ben' }, () => {});
    camp.leave('b', true);
    camp.join('c', { type: 'join', name: 'ben', look, camp: null, browser: 'browser of ben' }, () => {});
    camp.leave('c');
    camp.join('d', { type: 'join', name: 'ben', look, camp: null, browser: 'browser of ben', was: 'b' }, () => {});
    expect(anna.at(-1)).toEqual({ type: 'joined', player: expect.objectContaining({ id: 'd' }) });
  });

  test('someone who lost the connection can go on, but only for a while', () => {
    const { camp, clock, cleo, play } = sitDown();
    /** As someone who says that they were Ben or Anna. */
    const comeAs = (id: string, was: string, browser: string | null, more = {}, role: Role | null = null) =>
      camp.join(
        id,
        { type: 'join', name: id, look: randomLook(), camp: null, browser, at: by(1), was, ...more },
        () => {},
        null,
        role,
      );
    play('anna', 4, 0);
    camp.leave('ben');
    expect(cleo.at(-1)).toEqual({ type: 'left', id: 'ben' });
    clock.now = 5000;
    camp.goOn();
    // Everyone at the camp knows who he was, but not his browser's id
    comeAs('eve', 'ben', 'browser of eve');
    comeAs('nobody', 'ben', null);
    // That would tell that he is there
    comeAs('unseen', 'ben', 'browser of ben', { hidden: true }, 'moderator');
    expect(camp.isHidden('unseen')).toBe(true);
    expect(cleo.at(-1)).toMatchObject({ type: 'joined' });
    comeAs('ben2', 'ben', 'browser of ben');
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', 'ben2'], moves: [put(4)], ended: null } });
    play('ben2', 0, 1);
    expect(cleo.at(-1)).toMatchObject({ type: 'played', move: put(0) });
    // Nor can they be someone who is still there
    comeAs('anna2', 'anna', 'browser of anna');
    expect(cleo.at(-1)).toMatchObject({ type: 'joined' });
    camp.leave('anna');
    clock.now = 60_000;
    camp.goOn();
    expect(cleo.at(-1)).toMatchObject({ state: { seats: [null, 'ben2'], ended: { winner: 1, how: 'left' } } });
  });

  test('two who lose the connection at once both get their seats back, or the table is free again', () => {
    const { camp, clock, cleo, play } = sitDown();
    const comeBack = (was: string, id: string) =>
      camp.join(
        id,
        { type: 'join', name: id, look: randomLook(), camp: null, browser: `browser of ${was}`, was },
        () => {},
      );
    play('anna', 4, 0);
    camp.leave('anna');
    clock.now = 1000;
    camp.leave('ben');
    clock.now = 10_000;
    camp.goOn();
    comeBack('ben', 'ben2');
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', 'ben2'], moves: [put(4)], ended: null } });
    clock.now = 19_000;
    camp.goOn();
    comeBack('anna', 'anna2');
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna2', 'ben2'], moves: [put(4)], ended: null } });
    play('ben2', 0, 1);
    expect(cleo.at(-1)).toMatchObject({ type: 'played', move: put(0) });

    // Only one of them, and then neither
    camp.leave('anna2');
    camp.leave('ben2');
    camp.join(
      'ben3',
      { type: 'join', name: 'ben', look: randomLook(), camp: null, browser: 'browser of ben', was: 'ben2' },
      () => {},
    );
    clock.now = 60_000;
    camp.goOn();
    expect(cleo.at(-1)).toMatchObject({ state: { seats: [null, 'ben3'], ended: { winner: 1, how: 'left' } } });
    camp.leave('ben3');
    clock.now = 120_000;
    camp.goOn();
    expect(cleo.at(-1)).toMatchObject({ state: { seats: [null, null] } });
  });

  test('a table is free again if neither of two comes back', () => {
    const { camp, clock, cleo, play } = sitDown();
    play('anna', 4, 0);
    camp.leave('anna');
    camp.leave('ben');
    clock.now = 60_000;
    camp.goOn();
    expect(cleo.at(-1)).toMatchObject({ state: { seats: [null, null], moves: null } });
  });

  test('whoever takes far too long has lost, and their seat is free again', () => {
    const { camp, clock, cleo } = sitDown();
    clock.now = THINK_TIME;
    camp.goOn();
    expect(cleo.at(-1)).toMatchObject({ state: { ended: null } });
    clock.now += 1;
    camp.goOn();
    expect(cleo.at(-1)).toMatchObject({ state: { seats: [null, 'ben'], ended: { winner: 1, how: 'slow' } } });
  });

  test('someone who vanishes looks just like someone who leaves, whatever they were doing', () => {
    const sits = (id: string, seat: 0 | 1) =>
      ({ id, event: { type: 'sit-down', table, seat, game: 'ticTacToe' } }) as const;
    const plays = (id: string, to: number, at: number) => ({ id, event: { type: 'play', move: put(to), at } }) as const;
    const pier = along(dock.length - 0.5);
    const doing = {
      nothing: [],
      writing: [{ id: 'ben', event: { type: 'typing', on: true } }],
      'writing to someone': [{ id: 'ben', event: { type: 'typing', on: true, to: 'anna' } }],
      fishing: [{ id: 'ben', event: { type: 'cast', at: along(dock.length + 4) } }],
      waiting: [sits('ben', 1)],
      playing: [sits('anna', 0), sits('ben', 1), plays('anna', 4, 0)],
      'done playing': [sits('anna', 0), sits('ben', 1), { id: 'anna', event: { type: 'give-up' } }],
    } as const;
    for (const [what, events] of Object.entries(doing)) {
      const heardBy = (go: (camp: Camp) => void) => {
        const { camp, clock, join } = setup();
        camp.prepare(land);
        const [anna] = [join('anna', by(0)), join('ben', what === 'fishing' ? poseAt(pier.x, pier.z) : by(1))];
        camp.setRole('ben', 'moderator');
        for (const { id, event } of events) camp.handle(id, event);
        anna.length = 0;
        go(camp);
        // As if they still sat there, which their game may not know better
        for (const event of [plays('ben', 0, 1).event, { type: 'give-up' }, { type: 'get-up' }] as const)
          camp.handle('ben', event);
        camp.handle('ben', { type: 'move', pose: poseAt(SPAWN.x, SPAWN.z) });
        for (clock.now = 1000; clock.now < 40_000; clock.now += 1000) camp.goOn();
        camp.leave('ben');
        return anna;
      };
      const left = heardBy((camp) => camp.leave('ben'));
      expect([what, ...heardBy((camp) => camp.haunt('ben', { hidden: true }))]).toEqual([what, ...left]);
      expect(left[0]).toEqual({ type: 'left', id: 'ben' });
    }
  });

  test('whoever vanishes in the middle of a game does not sit there anymore, and has lost once they show themselves', () => {
    const { camp, ben, cleo } = sitDown();
    camp.setRole('ben', 'moderator');
    camp.haunt('ben', { hidden: true });
    expect(ben.at(-2)).toMatchObject({ type: 'table', table, state: { seats: ['anna', null] } });
    expect(cleo.at(-1)).toEqual({ type: 'left', id: 'ben' });
    camp.haunt('ben', { hidden: false });
    expect(cleo.at(-2)).toMatchObject({ type: 'joined', player: { id: 'ben' } });
    expect(cleo.at(-1)).toMatchObject({ state: { seats: ['anna', null], ended: { winner: 0, how: 'left' } } });
  });

  test('nobody who is hidden sits down', () => {
    const { camp, join } = setup();
    const cleo = join('cleo');
    join('mod', by(0));
    camp.setRole('mod', 'moderator');
    camp.haunt('mod', { hidden: true });
    camp.handle('mod', { type: 'sit-down', table, seat: 0, game: 'ticTacToe' });
    expect(cleo.at(-1)).toEqual({ type: 'left', id: 'mod' });
  });
});

test('whoever goes under in deep water comes back on the beach, and nowhere else', () => {
  const { camp, clock, join } = setup();
  const { x, z } = along(dock.length + 6);
  const mia = join('mia', { x, y: -1.8, z, yaw: 0, speed: 0, grounded: false });
  clock.now = 100;
  const shore = land.shoreNear(x, z);
  const back = { ...shore, y: land.floorHeight(shore.x, shore.z) + 0.5, yaw: 0, speed: 0, grounded: false };
  camp.handle('mia', { type: 'move', pose: poseAt(0, 5) });
  expect(mia.at(-1)?.type).toBe('correct');
  mia.length = 0;
  camp.handle('mia', { type: 'move', pose: back });
  expect(mia).toEqual([]);
});

test.each(['floatie', 'light', 'afk'] as const)('%s shows to everyone, also to those who join later', (type) => {
  const { camp, join } = setup();
  const anna = join('anna');
  join('ben');
  camp.handle('ben', { type, on: true });
  expect(anna.at(-1)).toEqual({ type, id: 'ben', on: true });
  expect(join('cleo')[0]).toMatchObject({ players: [{ [type]: false }, { [type]: true }, {}] });
});

test('the time of day is the same for everyone, and changes for all of them', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna');
  clock.now = 5000;
  camp.handle('anna', { type: 'time', hour: 22, moves: false });
  // In the morning that's the night before
  const campTime = {
    hour: 22 - 24,
    since: 5000,
    moves: false,
    length: DAY_LENGTH,
    zone: null,
    seed: expect.any(Number),
  };
  expect(anna.at(-1)).toEqual({ type: 'time', id: 'anna', campTime, set: true });
  expect(join('ben')[0]).toMatchObject({ type: 'welcome', campTime });
  camp.handle('ben', { type: 'time', moves: true });
  expect(anna.at(-1)).toEqual({
    type: 'time',
    id: 'ben',
    campTime: { ...campTime, moves: true },
    set: false,
  });
});

test('the weather changes for everyone', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  expect(anna[0]).toMatchObject({ campWeather: { picked: null } });
  camp.handle('anna', { type: 'weather', change: 'snow' });
  const campWeather = { picked: 'snow' as const, length: SPELL };
  expect(anna.at(-1)).toMatchObject({ type: 'weather', id: 'anna', campWeather, change: 'snow' });
  expect(join('ben')[0]).toMatchObject({ campWeather });
  camp.handle('anna', { type: 'weather', change: 'go' });
  expect(anna.at(-1)).toMatchObject({ campWeather: { picked: null } });
  // Northern lights take a clear sky, on a night that has some
  camp.handle('anna', { type: 'weather', change: 'snow' });
  camp.handle('anna', { type: 'weather', change: 'aurora' });
  const event = anna.at(-1);
  expect(event).toMatchObject({ type: 'weather', campWeather: { picked: 'clear' }, change: 'aurora' });
  if (event?.type === 'weather') expect(hasAurora(event.campTime, 0)).toBe(true);
  // Even at a camp that never has any by itself
  camp.handle('anna', { type: 'rule', rule: 'auroras', value: 'never' });
  expect(anna.at(-1)).toMatchObject({ campWeather: { auroras: 'never' } });
  camp.handle('anna', { type: 'weather', change: 'aurora' });
  expect(anna.at(-1)).toMatchObject({ campWeather: { auroras: 'rare' } });
  camp.handle('anna', { type: 'weather', change: 'go' });
  // It stays what it is right now, which is clear when a camp opens
  camp.handle('anna', { type: 'weather', change: 'stop' });
  expect(anna.at(-1)).toMatchObject({ campWeather: { picked: 'clear' }, change: 'stop' });
});

test('the season follows the calendar until someone stops it', () => {
  let today = new Date(2026, 7, 31);
  const camp = new Camp(
    () => 0,
    Math.random,
    () => today,
  );
  const events: ServerEvent[] = [];
  camp.join('anna', { type: 'join', name: 'anna', look: randomLook(), camp: null, browser: null }, (event) =>
    events.push(event),
  );
  expect(events[0]).toMatchObject({ campSeason: { season: 'summer', moves: true } });
  camp.goOn();
  expect(events.length).toBe(1);
  today = new Date(2026, 8, 1);
  camp.goOn();
  expect(events.at(-1)).toMatchObject({ type: 'season', id: null, campSeason: { season: 'fall' } });
  camp.handle('anna', { type: 'season', change: 'stop' });
  today = new Date(2026, 11, 24);
  camp.goOn();
  expect(events.at(-1)).toMatchObject({ campSeason: { season: 'fall', moves: false }, change: 'stop' });
  camp.handle('anna', { type: 'season', change: 'spring' });
  expect(events.at(-1)).toMatchObject({ campSeason: { season: 'spring', moves: false } });
  camp.handle('anna', { type: 'season', change: 'go' });
  expect(events.at(-1)).toMatchObject({ campSeason: { season: 'christmas', moves: true } });
});

test('rules decide what goes on by itself, and how fast', () => {
  const { camp, clock, join } = setup();
  const anna = join('anna');
  camp.handle('anna', { type: 'rule', rule: 'timeCycle', value: false });
  expect(anna.at(-1)).toMatchObject({ type: 'rule', id: 'anna', rule: 'timeCycle', campTime: { moves: false } });
  camp.handle('anna', { type: 'rule', rule: 'timeCycle', value: true });
  camp.handle('anna', { type: 'rule', rule: 'dayMinutes', value: 1 });
  camp.handle('anna', { type: 'rule', rule: 'weatherCycle', value: false });
  camp.handle('anna', { type: 'rule', rule: 'weatherMinutes', value: 2 });
  expect(anna.at(-1)).toMatchObject({
    campTime: { length: 60_000 },
    campWeather: { picked: 'clear', length: 120_000 },
  });
  camp.handle('anna', { type: 'season', change: 'fall' });
  camp.handle('anna', { type: 'rule', rule: 'seasonDays', value: 2 });
  clock.now += 200_000;
  camp.goOn();
  // It was picked, so it stays
  expect(anna.at(-1)).toMatchObject({ campSeason: { season: 'fall', moves: false, days: 2 } });
  camp.handle('anna', { type: 'rule', rule: 'seasonCycle', value: true });
  const seasons = Array.from({ length: 8 }, () => {
    clock.now += 60_100;
    camp.goOn();
    const last = anna.at(-1);
    return last && 'campSeason' in last && last.campSeason.season;
  });
  expect(seasons).toEqual(['fall', 'winter', 'winter', 'spring', 'spring', 'summer', 'summer', 'fall']);
});

test('a new look shows to everyone, also to those who join later', () => {
  const { camp, join } = setup();
  const anna = join('anna');
  const ben = join('ben');
  const looks = Array.from({ length: 30 }, () => randomLook());
  const { length } = ben;
  camp.handle('ben', { type: 'look', look: looks[0]! });
  expect(anna.at(-1)).toEqual({ type: 'look', id: 'ben', look: looks[0]! });
  expect(ben.length).toBe(length);
  expect(join('cleo')[0]).toMatchObject({ players: [{}, { look: looks[0]! }, {}] });
  // Not as fast as a script can click
  for (const look of looks) camp.handle('ben', { type: 'look', look });
  expect(anna.filter(({ type }) => type === 'look').length).toBeLessThan(15);
});

describe('cooking', () => {
  const FIRE = { x: 1.5, z: 0 };
  const snacks = (inbox: ServerEvent[]) => inbox.flatMap((event) => (event.type === 'snack' ? [event] : []));
  const offers = (inbox: ServerEvent[]) => inbox.filter(({ type }) => type === 'offer');
  const cook = () => {
    const game = setup();
    const anna = game.join('anna', poseAt(1.5, 1));
    const ben = game.join('ben', poseAt(FIRE.x, FIRE.z));
    game.camp.handle('ben', { type: 'cook', food: 'marshmallow' });
    return { ...game, anna, ben };
  };

  test('everyone sees it over the fire, and how long it has been there', () => {
    const { camp, clock, anna, ben, join } = cook();
    const since = clock.now;
    const snack: Snack = { food: 'marshmallow', since, taken: null };
    for (const inbox of [anna, ben]) expect(snacks(inbox)).toEqual([{ type: 'snack', id: 'ben', snack, how: 'cook' }]);
    expect(join('cleo')[0]).toMatchObject({ players: [{ snack: null }, { snack }, {}] });
    clock.now += 9000;
    camp.handle('ben', { type: 'take' });
    expect(snacks(anna).at(-1)?.snack?.taken).toBe(since + 9000);
    // Only once
    camp.handle('ben', { type: 'take' });
    expect(snacks(anna)).toHaveLength(2);
    camp.handle('ben', { type: 'eat' });
    camp.handle('ben', { type: 'eat' });
    expect(snacks(anna).map(({ how }) => how)).toEqual(['cook', 'take', 'eat']);
  });

  test('walking off and dancing take it off the fire, sitting down does not, and nobody eats it while it is there', () => {
    const { camp, clock, anna } = cook();
    camp.handle('ben', { type: 'emote', emote: 'sit' });
    camp.handle('ben', { type: 'eat' });
    expect(snacks(anna)).toHaveLength(1);
    clock.now += 500;
    camp.handle('ben', { type: 'move', pose: poseAt(FIRE.x + 0.5, 0) });
    expect(snacks(anna).at(-1)).toMatchObject({ how: 'take' });
    // One at a time
    camp.handle('ben', { type: 'cook', food: 'corn' });
    expect(snacks(anna)).toHaveLength(2);
  });

  test('there is no cooking without a fire', () => {
    const { camp, join } = setup();
    const ben = join('ben', poseAt(5, 0));
    camp.handle('ben', { type: 'cook', food: 'marshmallow' });
    camp.handle('ben', { type: 'cook', food: 'catch' });
    expect(snacks(ben)).toEqual([]);
  });

  test('what someone offered before they vanished is gone, and so is what they were offered', () => {
    for (const hides of ['ben', 'anna']) {
      const { camp, clock, anna, ben } = cook();
      clock.now += 8000;
      camp.handle('ben', { type: 'take' });
      camp.handle('ben', { type: 'offer', to: 'anna' });
      camp.setRole(hides, 'moderator');
      camp.haunt(hides, { hidden: true });
      const before = [snacks(anna).length, snacks(ben).length];
      camp.handle('anna', { type: 'accept', from: 'ben' });
      expect([snacks(anna).length, snacks(ben).length]).toEqual(before);
    }
  });

  test('something cooked can be offered to someone close by whose paws are free, who takes it if they like', () => {
    const { camp, clock, anna, ben } = cook();
    camp.handle('ben', { type: 'offer', to: 'anna' });
    expect(offers(anna)).toHaveLength(0);
    clock.now += 8000;
    camp.handle('ben', { type: 'take' });
    camp.handle('ben', { type: 'offer', to: 'nobody' });
    camp.handle('anna', { type: 'accept', from: 'ben' });
    camp.handle('ben', { type: 'offer', to: 'anna' });
    expect(offers(anna)).toEqual([{ type: 'offer', id: 'ben', to: 'anna' }]);
    expect(offers(ben)).toHaveLength(1);
    // It's still his until she takes it
    expect(snacks(ben).at(-1)?.how).toBe('take');
    camp.handle('anna', { type: 'accept', from: 'ben' });
    camp.handle('anna', { type: 'accept', from: 'ben' });
    expect(snacks(ben).map(({ id, how }) => `${id} ${how}`)).toEqual(['ben cook', 'ben take', 'ben give', 'anna get']);
    expect(snacks(ben).at(-1)?.snack?.food).toBe('marshmallow');
    // Everyone knows who to turn to
    expect(snacks(ben).map(({ other }) => other)).toEqual([undefined, undefined, 'anna', 'ben']);
    // Now hers are full
    camp.handle('ben', { type: 'cook', food: 'corn' });
    clock.now += 8000;
    camp.handle('ben', { type: 'take' });
    camp.handle('ben', { type: 'offer', to: 'anna' });
    expect(offers(anna)).toHaveLength(1);
    // He can have it back, but an offer doesn't last forever
    camp.handle('ben', { type: 'eat' });
    camp.handle('anna', { type: 'offer', to: 'ben' });
    clock.now += OFFER_TIME + 1000;
    camp.handle('ben', { type: 'accept', from: 'anna' });
    expect(snacks(ben).at(-1)?.how).toBe('eat');
  });
});

describe('the smaller fires', () => {
  const grove = land.hangouts.find(({ kind }) => kind === 'grove');
  if (!grove) throw new Error('No grove');
  const index = land.fires.indexOf(grove);
  const atGrove = beside(grove, grove.heading, 1.6);
  const fires = (inbox: ServerEvent[]) => inbox.filter(({ type }) => type === 'fire');

  test('someone has to light them, which everyone sees, also those who come later', () => {
    const { camp, join } = setup();
    const [anna, ben] = [join('anna'), join('ben', poseAt(atGrove.x, atGrove.z))];
    camp.handle('ben', { type: 'cook', food: 'marshmallow' });
    expect(ben.some(({ type }) => type === 'snack')).toBe(false);
    // Nobody can from far away, and the one in the middle burns already
    camp.handle('anna', { type: 'kindle' });
    expect(fires(anna)).toEqual([]);
    camp.handle('ben', { type: 'kindle' });
    camp.handle('ben', { type: 'kindle' });
    expect(fires(anna)).toEqual([{ type: 'fire', fire: index, lit: true }]);
    camp.handle('ben', { type: 'cook', food: 'marshmallow' });
    expect(ben.at(-1)).toMatchObject({ type: 'snack', how: 'cook' });
    expect(join('cleo')[0]).toMatchObject({ type: 'welcome', lit: [index] });
  });

  test('they go out a while after everyone has left', () => {
    const { camp, clock, join } = setup();
    const anna = join('anna');
    join('ben', poseAt(atGrove.x, atGrove.z));
    camp.handle('ben', { type: 'kindle' });
    const wait = (seconds: number) => {
      for (let i = 0; i < seconds; i++) {
        clock.now += 1000;
        camp.goOn();
      }
    };
    wait(60);
    expect(fires(anna)).toHaveLength(1);
    camp.leave('ben');
    wait(10);
    expect(fires(anna)).toHaveLength(1);
    wait(10);
    expect(fires(anna).at(-1)).toEqual({ type: 'fire', fire: index, lit: false });
    expect(join('cleo')[0]).toMatchObject({ lit: [] });
  });
});

describe('fishing', () => {
  const DOCK_END = along(dock.length - 0.5);
  const STEP_BACK = along(dock.length - 1.5);
  const far = along(dock.length + 22);
  const spot = along(dock.length + 4);
  const angler = () => {
    const game = setup();
    const anna = game.join('anna');
    const ben = game.join('ben', poseAt(DOCK_END.x, DOCK_END.z));
    const wait = (ms: number) => {
      for (const until = game.clock.now + ms; game.clock.now < until; game.clock.now += 50) game.camp.letBite();
    };
    game.camp.handle('ben', { type: 'cast', at: spot });
    return { ...game, anna, ben, wait };
  };
  const last = (inbox: ServerEvent[]) => inbox.at(-1);

  test('a line is cast, something bites, and whoever is quick enough has it', () => {
    const { camp, clock, anna, ben, join } = angler();
    expect(last(anna)).toEqual({ type: 'fishing', id: 'ben', at: spot });
    expect(join('cleo')[0]).toMatchObject({ players: [{ fishing: null }, { fishing: spot }, {}] });
    while (last(ben)?.type !== 'bite') {
      clock.now += 50;
      camp.letBite();
      expect(clock.now).toBeLessThan(12_000);
    }
    expect(clock.now).toBeGreaterThan(3000);
    clock.now += 900;
    camp.handle('ben', { type: 'reel' });
    for (const inbox of [anna, ben]) {
      const event = last(inbox);
      expect(event?.type === 'catch' && event.catch && CATCHES.includes(event.catch.kind)).toBe(true);
    }
    // One line, one fish
    camp.handle('ben', { type: 'reel' });
    expect(ben.filter(({ type }) => type === 'catch').length).toBe(1);
  });

  test('too early there is nothing on it, and too late it got away until the next one', () => {
    const early = angler();
    early.camp.handle('ben', { type: 'reel' });
    expect(last(early.ben)).toEqual({ type: 'catch', id: 'ben', catch: null });

    const { ben, wait } = angler();
    wait(60_000);
    expect(ben.filter(({ type }) => type === 'bite').length).toBeGreaterThan(3);
  });

  test('walking off or dancing ends it, sitting down does not', () => {
    const { camp, clock, anna } = angler();
    camp.handle('ben', { type: 'emote', emote: 'sit' });
    expect(anna.filter((event) => event.type === 'fishing' && event.at === null)).toEqual([]);
    clock.now += 500;
    camp.handle('ben', { type: 'move', pose: poseAt(STEP_BACK.x, STEP_BACK.z) });
    expect(last(anna)).toEqual({ type: 'fishing', id: 'ben', at: null });
    camp.handle('ben', { type: 'cast', at: spot });
    camp.handle('ben', { type: 'emote', emote: 'dance' });
    expect(anna.filter((event) => event.type === 'fishing' && event.at === null).length).toBe(2);
  });

  test('pulling in a line the camp knows nothing about takes it away', () => {
    const { camp, join } = setup();
    const ben = join('ben', poseAt(DOCK_END.x, DOCK_END.z));
    camp.handle('ben', { type: 'reel' });
    expect(last(ben)).toEqual({ type: 'fishing', id: 'ben', at: null });
  });

  test('a catch is carried around until it is thrown back', () => {
    const { camp, clock, anna, ben, join } = angler();
    while (last(ben)?.type !== 'bite') {
      clock.now += 50;
      camp.letBite();
    }
    camp.handle('ben', { type: 'reel' });
    const event = last(ben);
    const caught = event?.type === 'catch' ? event.catch : null;
    expect(caught).not.toBeNull();

    clock.now += 500;
    camp.handle('ben', { type: 'move', pose: poseAt(STEP_BACK.x, STEP_BACK.z) });
    expect(join('cleo')[0]).toMatchObject({ players: [{ carries: null }, { carries: caught }, {}] });
    // There's no room for another one
    camp.handle('ben', { type: 'cast', at: spot });
    expect(last(ben)).toEqual({ type: 'fishing', id: 'ben', at: null });

    camp.handle('ben', { type: 'release', at: far });
    expect(last(anna)?.type).not.toBe('release');
    camp.handle('ben', { type: 'release', at: spot });
    expect(last(anna)).toEqual({ type: 'release', id: 'ben', at: spot });
    camp.handle('ben', { type: 'cast', at: spot });
    expect(last(anna)).toEqual({ type: 'fishing', id: 'ben', at: spot });
  });

  test('nobody fishes on land or across the sea', () => {
    for (const at of [SPAWN, far]) {
      const { camp, clock, join } = setup();
      const ben = join('ben', poseAt(DOCK_END.x, DOCK_END.z));
      camp.handle('ben', { type: 'cast', at });
      expect(last(ben)).toEqual({ type: 'fishing', id: 'ben', at: null });
      clock.now = 30_000;
      camp.letBite();
      expect(last(ben)?.type).toBe('fishing');
    }
  });
});

test('a camp goes on where it was after a restart', () => {
  let date = new Date(2026, 11, 25).getTime();
  const open = (clock: { now: number }) =>
    new Camp(
      () => clock.now,
      Math.random,
      () => new Date(date),
    );
  const join = (camp: Camp) => {
    const events: ServerEvent[] = [];
    camp.join('anna', { type: 'join', name: 'anna', look: randomLook(), camp: null, browser: null }, (event) =>
      events.push(event),
    );
    return events;
  };
  const before = { now: 70_000 };
  const camp = open(before);
  join(camp);
  camp.handle('anna', { type: 'time', hour: 12 });
  camp.handle('anna', { type: 'weather', change: 'fog' });
  camp.handle('anna', { type: 'rule', rule: 'auroras', value: 'always' });
  camp.handle('anna', { type: 'season', change: 'fall' });
  const saved = JSON.parse(JSON.stringify(camp.savedSky()));

  // A quarter of a day later, on a clock that has started over
  date += DAY_LENGTH / 4;
  const after = { now: 10 };
  const again = open(after);
  const events = join(again);
  again.restoreSky(saved);
  const event = events.at(-1);
  expect(event).toMatchObject({
    type: 'camp',
    campWeather: { picked: 'fog', auroras: 'always' },
    campSeason: { season: 'fall', moves: false },
  });
  if (event?.type === 'camp') expect(hourAt(event.campTime, after.now)).toBeCloseTo(18);
  // Without what an older server didn't know about yet
  const { auroras: _, ...weather } = saved.weather;
  again.restoreSky({ weather });
  expect(events.at(-1)).toMatchObject({ campWeather: { picked: 'fog', auroras: 'always' } });
});

describe('those who look after the game', () => {
  function withRoles() {
    const clock = { now: 0 };
    const camp = new Camp(() => clock.now, undefined, undefined, undefined, 'nobody');
    const join = (id: string, role: Role | null = null, more: { hidden?: boolean; at?: Pose } = {}) => {
      const inbox: ServerEvent[] = [];
      const send = (event: ServerEvent) => void inbox.push(structuredClone(event));
      const event = { type: 'join', name: id, look: randomLook(), camp: null, browser: null, ...more } as const;
      camp.join(id, event, send, null, role);
      return inbox;
    };
    return { camp, clock, join };
  }
  const about = (inbox: ServerEvent[], id: string) =>
    inbox.filter((event) => JSON.stringify(event).includes(`"${id}"`)).map(({ type }) => type);

  test('only developers change the camp that belongs to nobody', () => {
    const { camp, clock, join } = withRoles();
    const inboxes = [join('dev', 'developer'), join('mod', 'moderator'), join('anna')];
    expect(inboxes.map(([welcome]) => welcome?.type === 'welcome' && welcome.mayChange)).toEqual([true, false, false]);
    const { season } = camp.sky.season;
    camp.handle('mod', { type: 'season', change: 'christmas' });
    camp.handle('anna', { type: 'season', change: 'christmas' });
    expect(camp.sky.season.season).toBe(season);
    clock.now = 1000;
    camp.handle('dev', { type: 'season', change: 'christmas' });
    expect(camp.sky.season.season).toBe('christmas');
  });

  test('developers decide on everything but the island and who finds the camp that belongs to nobody', () => {
    const { camp, clock, join } = withRoles();
    const [dev] = [join('dev', 'developer'), join('mod', 'moderator'), join('anna')];
    const edits: CampEdit[] = [];
    camp.onEdit = (_by, all) => void edits.push(...all);
    const { code: _, ...details } = { ...EVERYONES_CAMP, size: 4 as const };
    const wanted = {
      ...details,
      name: 'The big fire',
      size: 50,
      voice: false,
      accountsOnly: true,
      tags: ['chill' as const],
    };
    for (const id of ['mod', 'anna']) camp.handle(id, { type: 'details', details: wanted });
    expect(camp.about).toEqual(EVERYONES_CAMP);
    camp.handle('dev', { type: 'details', details: { ...wanted, isPublic: false, island: 'small', seed: 7 } });
    expect(camp.about).toEqual({ ...EVERYONES_CAMP, ...wanted });
    expect(dev?.at(-1)).toEqual({ type: 'about', about: camp.about });
    expect(edits.length).toBe(5);
    // Not for so few that nobody gets in anymore
    clock.now = 5000;
    camp.handle('dev', { type: 'details', details: { ...wanted, size: 2 } });
    expect(camp.about.size).toBe(50);
  });

  test('a whisper to someone unseen is like one to someone who left, until they whisper themselves', () => {
    const { camp, join } = withRoles();
    const [mod, anna, ben] = [join('mod', 'moderator'), join('anna'), join('ben')];
    camp.haunt('mod', { hidden: true });
    const whispers = (from: string, to: string) => {
      const before = [mod, anna, ben].map(({ length }) => length);
      camp.handle(from, { type: 'chat', text: 'psst', to });
      return [mod, anna, ben].map(({ length }, i) => length - before[i]!);
    };
    expect(whispers('anna', 'mod')).toEqual(whispers('anna', 'gone'));
    expect(whispers('mod', 'anna')).toEqual([1, 1, 0]);
    expect(whispers('anna', 'mod')).toEqual([1, 1, 0]);
    expect(whispers('ben', 'mod')).toEqual([0, 0, 0]);
    // The next time nobody sees them starts anew
    camp.haunt('mod', { hidden: false });
    camp.haunt('mod', { hidden: true });
    expect(whispers('anna', 'mod')).toEqual([0, 0, 0]);
  });

  test('nobody sees that someone unseen is writing, or that others write to them', () => {
    const { camp, join } = withRoles();
    const [mod, anna] = [join('mod', 'moderator'), join('anna')];
    const typing = (inbox: ServerEvent[]) => inbox.flatMap((event) => (event.type === 'typing' ? [event.on] : []));
    camp.handle('mod', { type: 'typing', on: true });
    camp.haunt('mod', { hidden: true });
    // That they left says it all
    expect(typing(anna)).toEqual([true]);
    camp.handle('mod', { type: 'typing', on: true });
    camp.handle('mod', { type: 'typing', on: true, to: 'anna' });
    camp.handle('anna', { type: 'typing', on: true, to: 'mod' });
    expect([typing(mod), typing(anna)]).toEqual([[], [true]]);
  });

  test('a role can come later, and go again', () => {
    const { camp, join } = withRoles();
    const [dev, anna] = [join('dev'), join('anna')];
    camp.haunt('dev', { hidden: true });
    expect(camp.isHidden('dev')).toBe(false);
    camp.setRole('dev', 'developer');
    expect(dev.at(-1)).toEqual({ type: 'role', id: 'dev', role: 'developer', mayChange: true, isNew: false });
    expect(anna.at(-1)).toEqual({ type: 'role', id: 'dev', role: 'developer' });
    camp.haunt('dev', { hidden: true, flying: true });
    camp.setRole('dev', null);
    // Nobody stays hidden without one
    expect(camp.isHidden('dev')).toBe(false);
    expect(anna.map(({ type }) => type).slice(-3)).toEqual(['left', 'joined', 'role']);
  });

  test('nobody hears anything of someone hidden', () => {
    const { camp, clock, join } = withRoles();
    const anna = join('anna');
    const dev = join('dev', 'developer', { hidden: true });
    const ben = join('ben');
    expect(dev[0]).toMatchObject({ type: 'welcome', players: [{ id: 'anna' }, { id: 'dev' }] });
    expect(ben[0]).toMatchObject({ type: 'welcome', players: [{ id: 'anna' }, { id: 'ben' }] });
    expect([camp.size, camp.shown]).toEqual([3, 2]);
    // Nor is there a number missing
    const numbers = (inbox: ServerEvent[]) =>
      inbox[0]?.type === 'welcome' && inbox[0].players.map(({ number }) => number);
    expect(numbers(ben)).toEqual([0, 1]);

    camp.handle('dev', { type: 'emote', emote: 'wave' });
    camp.handle('dev', { type: 'light', on: true });
    camp.handle('dev', { type: 'look', look: randomLook() });
    camp.handle('dev', { type: 'chat', text: 'boo' });
    camp.handle('dev', { type: 'roll', of: 'dice' });
    camp.handle('dev', { type: 'touch', touch: 'pat', to: 'anna' });
    clock.now = 1000;
    camp.handle('dev', { type: 'move', pose: poseAt(SPAWN.x + 1, SPAWN.z) });
    camp.sendMoves();
    expect(about(anna, 'dev')).toEqual([]);
    expect(anna.some(({ type }) => type === 'moves')).toBe(false);
    // They still hear the others
    camp.handle('anna', { type: 'emote', emote: 'wave' });
    expect(dev.at(-1)).toMatchObject({ type: 'emote', id: 'anna' });

    camp.haunt('dev', { hidden: false });
    expect(anna.at(-1)).toMatchObject({ type: 'joined', player: { id: 'dev', light: true } });
    expect(anna.at(-1)).toMatchObject({ player: { number: 2 } });
    camp.haunt('dev', { hidden: true });
    expect(anna.at(-1)).toEqual({ type: 'left', id: 'dev' });
    expect(numbers(join('cleo'))).toEqual([0, 1, 2]);
    const { length } = anna;
    camp.leave('dev');
    expect(anna.length).toBe(length);
  });

  test('what someone hidden changes at the camp is there for everyone, but not who did it', () => {
    const { camp, clock, join } = withRoles();
    const [dev, anna] = [join('dev', 'developer', { hidden: true }), join('anna')];
    dev.length = anna.length = 0;
    const changes = [
      { type: 'time', hour: 5 },
      { type: 'weather', change: 'fog' },
      { type: 'season', change: 'christmas' },
      { type: 'rule', rule: 'auroras', value: 'always' },
    ] as const;
    for (const change of changes) {
      clock.now += 1000;
      camp.handle('dev', change);
      const { time: campTime, weather: campWeather, season: campSeason } = camp.sky;
      expect(anna.splice(0)).toEqual([{ type: 'camp', campTime, campWeather, campSeason }]);
      expect(dev.splice(0)).toMatchObject([{ type: change.type, id: 'dev' }]);
    }
    expect(camp.sky).toMatchObject({ season: { season: 'christmas' } });
  });

  test('everyone hears how good the connections are, except of those who are hidden', () => {
    const clock = { now: 0 };
    const camp = new Camp(() => clock.now, undefined, undefined, undefined, 'nobody');
    const join = (id: string, takes: number | null, role: Role | null = null) => {
      const inbox: ServerEvent[] = [];
      const ping = new Ping(
        () => {},
        () => clock.now,
      );
      const event = { type: 'join', name: id, look: randomLook(), camp: null, browser: null, hidden: true } as const;
      camp.join(id, event, (out) => void inbox.push(structuredClone(out)), null, role, ping);
      ping.measure();
      return { inbox, answer: () => takes !== null && ping.answered(), takes };
    };
    const anna = join('anna', 20);
    const all = [anna, join('ben', 90), join('cleo', null), join('dev', 30, 'developer')];
    for (const { answer, takes } of all) {
      clock.now = takes ?? clock.now;
      answer();
    }
    camp.tellPings();
    expect(anna.inbox.at(-1)).toEqual({ type: 'pings', pings: { anna: 20, ben: 90 } });
  });

  test('they fly as fast and as high as they want, and nobody else does', () => {
    const { camp, join } = withRoles();
    const [dev, anna] = [join('dev', 'developer'), join('anna')];
    const up: Pose = { ...poseAt(SPAWN.x + 30, SPAWN.z), y: 40, grounded: false };
    camp.handle('anna', { type: 'move', pose: up });
    expect(anna.at(-1)?.type).toBe('correct');
    camp.handle('dev', { type: 'move', pose: up });
    expect(dev.at(-1)?.type).toBe('correct');
    camp.haunt('dev', { flying: true });
    camp.handle('dev', { type: 'move', pose: up });
    expect(dev.at(-1)).toEqual({ type: 'ghost', hidden: false, flying: true });
    camp.sendMoves();
    expect(anna.at(-1)).toMatchObject({ type: 'moves', moves: [[0, { y: 40 }]] });
    // Not out of the world
    camp.handle('dev', { type: 'move', pose: { ...up, y: 400 } });
    expect(dev.at(-1)?.type).toBe('correct');
  });

  test('someone is put next to someone else, in front of them', () => {
    const { camp, join } = withRoles();
    const far = { ...poseAt(along(3).x, along(3).z), yaw: 1 };
    const anna = join('anna', null, { at: far });
    const dev = join('dev', 'developer');
    expect(camp.putBeside('dev', 'anna')).toBe(true);
    const correct = dev.at(-1);
    if (correct?.type !== 'correct') throw new Error('They stayed where they were');
    const { x, z } = correct.pose;
    expect(Math.hypot(x - far.x, z - far.z)).toBeLessThan(2);
    expect(correct.by).toBeUndefined();
    const look = randomLook();
    camp.putBeside('anna', 'dev', { name: 'dev', look });
    expect(anna.at(-1)).toMatchObject({ type: 'correct', by: 'dev', look });
    expect(camp.putBeside('dev', 'nobody')).toBe(false);
  });
});

describe('snowballs', () => {
  const spots = Array.from({ length: 900 }, (_, i) => poseAt((i % 30) * 2 - 30, Math.floor(i / 30) * 2 - 30));
  const snowy = spots.find((spot) => hasSnow(land, 'winter', spot) && land.near(spot.x, spot.z).length === 0);
  if (!snowy) throw new Error('No snow');
  const from = { x: snowy.x, y: snowy.y + SNOWBALL.high, z: snowy.z };
  const velocity = { x: 0, y: 1, z: SNOWBALL.speed * 0.9 };
  const winter = () => {
    const all = setup();
    const anna = all.join('anna', snowy);
    const ben = all.join('ben', poseAt(snowy.x, snowy.z + 5));
    all.camp.handle('anna', { type: 'season', change: 'winter' });
    return { ...all, anna, ben, act: (event: Parameters<typeof all.camp.handle>[1]) => all.camp.handle('anna', event) };
  };
  const last = (inbox: ServerEvent[]) => inbox.at(-1);

  test('are made of snow, so not in summer', () => {
    const { act, anna, ben } = winter();
    act({ type: 'season', change: 'summer' });
    act({ type: 'snowball' });
    expect(last(anna)).toEqual({ type: 'snowball', id: 'anna', on: false });
    expect(last(ben)).toMatchObject({ type: 'season' });
    act({ type: 'season', change: 'christmas' });
    act({ type: 'snowball' });
    expect(last(ben)).toEqual({ type: 'snowball', id: 'anna', on: true });
  });

  test('are seen by whoever comes later', () => {
    const { act, join } = winter();
    act({ type: 'snowball' });
    expect(join('cleo')[0]).toMatchObject({
      players: [{ id: 'anna', snowball: true }, { id: 'ben', snowball: false }, {}],
    });
  });

  test('are thrown once, and hit whoever is in their way once', () => {
    const { act, clock, ben } = winter();
    act({ type: 'snowball' });
    act({ type: 'throw', from, velocity });
    expect(last(ben)).toEqual({ type: 'throw', id: 'anna', from, velocity });
    const { length } = ben;
    act({ type: 'throw', from, velocity });
    expect(ben.length).toBe(length);
    clock.now += 700;
    act({ type: 'splat', to: 'ben' });
    expect(last(ben)).toEqual({ type: 'splat', id: 'anna', to: 'ben' });
    act({ type: 'splat', to: 'ben' });
    expect(ben.length).toBe(length + 1);
  });

  test('hit nobody who is somewhere else, and nobody without being thrown', () => {
    const { act, clock, ben } = winter();
    act({ type: 'splat', to: 'ben' });
    act({ type: 'snowball' });
    act({ type: 'throw', from, velocity: { ...velocity, z: -velocity.z } });
    clock.now += 700;
    const { length } = ben;
    act({ type: 'splat', to: 'ben' });
    act({ type: 'splat', to: 'anna' });
    act({ type: 'splat', to: 'nobody' });
    expect(ben.length).toBe(length);
    expect(ben.some(({ type }) => type === 'splat')).toBe(false);
  });

  test('are gone when thrown from somewhere impossible', () => {
    const { act, ben } = winter();
    act({ type: 'snowball' });
    act({ type: 'throw', from: { ...from, x: from.x + 20 }, velocity });
    expect(last(ben)).toEqual({ type: 'snowball', id: 'anna', on: false });
  });

  test('are dropped for anything else that needs paws', () => {
    const { act, ben } = winter();
    act({ type: 'snowball' });
    act({ type: 'emote', emote: 'wave' });
    expect(ben).toContainEqual({ type: 'snowball', id: 'anna', on: false });
  });

  test('cannot be made without end', () => {
    const { act, ben } = winter();
    for (let i = 0; i < 40; i++) {
      act({ type: 'snowball' });
      act({ type: 'throw', from, velocity });
    }
    expect(ben.filter(({ type }) => type === 'throw').length).toBeLessThan(12);
  });
});
