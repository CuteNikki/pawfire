import { create } from 'zustand';

import { FURS, type Fur, type ServerEvent } from '@campfire/shared';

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
  fur: Fur;
  /** Names by player id, one's own included. */
  players: Record<string, string>;
  chat: ChatLine[];
}

function savedLook(): Pick<State, 'name' | 'fur'> {
  const look = { name: '', fur: FURS[Math.floor(Math.random() * FURS.length)] ?? 'ginger' };
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(SAVED) ?? '{}');
    if (typeof saved !== 'object' || saved === null) return look;
    if ('name' in saved && typeof saved.name === 'string') look.name = saved.name;
    if ('fur' in saved && FURS.includes(saved.fur as Fur)) look.fur = saved.fur as Fur;
  } catch {
    // Storage can be blocked, or hold something else
  }
  return look;
}

export const useStore = create<State>(() => ({
  session: null,
  phase: 'menu',
  error: null,
  unsupported: false,
  ...savedLook(),
  players: {},
  chat: [],
}));

export function setLook(look: Partial<Pick<State, 'name' | 'fur'>>) {
  useStore.setState(look);
  const { name, fur } = useStore.getState();
  try {
    localStorage.setItem(SAVED, JSON.stringify({ name, fur }));
  } catch {
    // Then it's only for this visit
  }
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
