import { afterEach, beforeEach, expect, jest, test } from 'bun:test';

import {
  CLOSE_FULL,
  FIRST_LOOKS,
  lookAt,
  randomLook,
  type ClientEvent,
  type Look,
  type ServerEvent,
} from '@campfire/shared';

import { Connection, type Failure } from './connection';

/** Stands in for the server, which keeps quiet until it's told to say something. */
class Socket extends EventTarget {
  static readonly OPEN = 1;
  static all: Socket[] = [];
  readyState = 1;
  heard: ClientEvent[] = [];

  constructor() {
    super();
    Socket.all.push(this);
  }
  send(text: string) {
    this.heard.push(JSON.parse(text) as ClientEvent);
  }
  close(code = 1000) {
    if (this.readyState !== 1) return;
    this.readyState = 3;
    this.dispatchEvent(Object.assign(new Event('close'), { code }));
  }
  say(event: object) {
    this.dispatchEvent(new MessageEvent('message', { data: JSON.stringify(event) }));
  }
}

const usual = { WebSocket: globalThis.WebSocket, window: globalThis.window };
beforeEach(() => {
  Socket.all = [];
  Object.assign(globalThis, { WebSocket: Socket, window: { location: { protocol: 'http:', host: 'localhost' } } });
  jest.useFakeTimers();
});
afterEach(() => {
  jest.useRealTimers();
  Object.assign(globalThis, usual);
});

const witch: Look = { ...lookAt(FIRST_LOOKS, randomLook()), hat: 'witch', mouth: 'fangs', glasses: 'stars' };
const bare: Look = { ...witch, hat: 'none', mouth: 'fang' };
const { glasses: _glasses, glassesColor: _color, ...before } = bare;

function connect(look: Look, type: 'join' | 'menu' = 'join') {
  const events: ServerEvent[] = [];
  const failures: Failure[] = [];
  const connection = new Connection({
    hello: () =>
      type === 'join'
        ? { type, name: 'Mochi', look, camp: null, browser: null }
        : { type, name: 'Mochi', look, browser: null },
    event: (event) => events.push(event),
    lost: () => {},
    failed: (reason) => failures.push(reason),
  });
  const socket = Socket.all.at(-1) as Socket;
  socket.dispatchEvent(new Event('open'));
  return { connection, socket, events, failures };
}
const looksOf = ({ heard }: Socket) => heard.map((event) => ('look' in event ? event.look : null));

test('an older server hears of someone without what it does not know, and a newer one goes by the whole look', () => {
  // The first one who joins counts, and the last one in the menu
  expect(looksOf(connect(witch).socket)).toEqual([witch, bare]);
  expect(looksOf(connect({ ...bare, hat: 'santa' }).socket)).toHaveLength(1);
  expect(looksOf(connect(witch, 'menu').socket)).toEqual([bare, witch]);
});

test('what an older server says of others is complete, and it hears of no new hats', () => {
  const { connection, socket, events } = connect(bare);
  socket.say({ type: 'welcome', players: [{ id: 'a', look: before }] });
  expect(events).toEqual([
    { type: 'welcome', players: [{ id: 'a', look: { ...bare, glasses: 'none', glassesColor: 'coal' } }] },
  ] as never);
  connection.send({ type: 'look', look: witch });
  expect(looksOf(socket).at(-1)).toEqual(bare);
});

test('a newer server hears of every hat', () => {
  const { connection, socket } = connect(bare);
  socket.say({ type: 'welcome', players: [{ id: 'a', look: bare }] });
  connection.send({ type: 'look', look: witch });
  expect(looksOf(socket).at(-1)).toEqual(witch);
});

test('gives up on a server that never answers', () => {
  const { socket, failures } = connect(witch);
  jest.advanceTimersByTime(14_000);
  expect(failures).toEqual([]);
  jest.advanceTimersByTime(2000);
  expect(failures).toEqual(['unreachable']);
  expect(socket.readyState).toBe(3);
});

test('stays with one that has let them in, or that nobody waits for', () => {
  const { socket, failures } = connect(witch);
  socket.say({ type: 'welcome', players: [] });
  const menu = connect(witch, 'menu');
  jest.advanceTimersByTime(60_000);
  expect([...failures, ...menu.failures]).toEqual([]);
});

test('says why it is over only once', () => {
  const { socket, failures } = connect(witch);
  socket.close(CLOSE_FULL);
  jest.advanceTimersByTime(60_000);
  expect(failures).toEqual(['full']);
});
