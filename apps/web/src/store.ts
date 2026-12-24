import { create } from 'zustand';

import { parseLook, randomLook, type Look, type ServerEvent } from '@campfire/shared';

import type { Session } from './session';

/** How many lines the chat keeps. */
const CHAT_LINES = 60;
const SAVED = 'campfire:look';

export interface ChatLine {
  key: number;
  /** Nobody, for lines such as "Mochi joined". */
  name: string | null;
  text: string;
}

interface State {
  /** There once the 3D world is built. */
  session: Session | null;
  phase: 'menu' | 'joining' | 'playing' | 'reconnecting';
  error: string | null;
  /** This browser can't draw the game. */
  unsupported: boolean;
  name: string;
  look: Look;
  /** Names by player id, one's own included. */
  players: Record<string, string>;
  chat: ChatLine[];
}

function readSaved(): Pick<State, 'name' | 'look'> {
  const fresh = { name: '', look: randomLook() };
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(SAVED) ?? '{}');
    if (typeof saved !== 'object' || saved === null) return fresh;
    return {
      name: 'name' in saved && typeof saved.name === 'string' ? saved.name : fresh.name,
      look: ('look' in saved && parseLook(saved.look)) || fresh.look,
    };
  } catch {
    // Storage can be blocked, or hold something else
    return fresh;
  }
}

export const useStore = create<State>(() => ({
  session: null,
  phase: 'menu',
  error: null,
  unsupported: false,
  ...readSaved(),
  players: {},
  chat: [],
}));

function save() {
  const { name, look } = useStore.getState();
  try {
    localStorage.setItem(SAVED, JSON.stringify({ name, look }));
  } catch {
    // Then it's only for this visit
  }
}

export function setName(name: string) {
  useStore.setState({ name });
  save();
}

export function setLook(change: Partial<Look>) {
  useStore.setState(({ look }) => ({ look: { ...look, ...change } }));
  save();
}

let lineKey = 0;

function addLine(name: string | null, text: string) {
  useStore.setState(({ chat }) => ({ chat: [...chat, { key: lineKey++, name, text }].slice(-CHAT_LINES) }));
}

/** Keeps what the interface shows up to date with the server. */
export function applyEvent(event: ServerEvent) {
  const { players, phase } = useStore.getState();
  switch (event.type) {
    case 'welcome':
      if (phase === 'reconnecting') addLine(null, 'Back online');
      useStore.setState({
        phase: 'playing',
        error: null,
        players: Object.fromEntries(event.players.map((player) => [player.id, player.name])),
      });
      break;
    case 'joined':
      useStore.setState({ players: { ...players, [event.player.id]: event.player.name } });
      addLine(null, `${event.player.name} joined`);
      break;
    case 'left': {
      const { [event.id]: name, ...rest } = players;
      useStore.setState({ players: rest });
      if (name) addLine(null, `${name} left`);
      break;
    }
    case 'chat':
      addLine(event.name, event.text);
  }
}
