import { create } from 'zustand';

import { parseLook, randomLook, type Look, type ServerEvent } from '@campfire/shared';

import type { Session } from './session';
import { parseSettings, type Settings } from './settings';

/** How many lines the chat keeps. */
const CHAT_LINES = 60;
const SAVED = 'campfire:look';
const SAVED_SETTINGS = 'campfire:settings';

export interface Someone {
  name: string;
  /** A picture of their cat, once it's taken. */
  portrait: string | null;
}

export interface ChatLine {
  key: number;
  /** Nobody, for lines such as "Mochi joined". */
  name: string | null;
  text: string;
  /** Only the two of them can read it. */
  whisper?: boolean;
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
  settings: Settings;
  /** Everyone at the camp by id, oneself included. */
  players: Record<string, Someone>;
  /** One's own id. */
  you: string | null;
  /** Who there is to dance along with, and where on their label to offer it. */
  partner: { id: string; slot: HTMLElement } | null;
  /** The same to pat or hug. `open` is for whoever holds their arms open. */
  neighbor: { id: string; slot: HTMLElement; open: boolean } | null;
  chat: ChatLine[];
  /** Who gets what is typed into the chat, unless it's everyone. */
  whisperTo: { id: string; name: string; /** Opens the chat to write to them. */ write?: boolean } | null;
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

function readSettings() {
  try {
    return parseSettings(JSON.parse(localStorage.getItem(SAVED_SETTINGS) ?? 'null'));
  } catch {
    return parseSettings(null);
  }
}

export const useStore = create<State>(() => ({
  session: null,
  phase: 'menu',
  error: null,
  unsupported: false,
  ...readSaved(),
  settings: readSettings(),
  players: {},
  you: null,
  partner: null,
  neighbor: null,
  chat: [],
  whisperTo: null,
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

export function setSettings(change: Partial<Settings>) {
  const settings = { ...useStore.getState().settings, ...change };
  useStore.setState({ settings });
  try {
    localStorage.setItem(SAVED_SETTINGS, JSON.stringify(settings));
  } catch {
    // Then it's only for this visit
  }
}

let lineKey = 0;

export function addLine(name: string | null, text: string, whisper = false) {
  useStore.setState(({ chat }) => ({ chat: [...chat, { key: lineKey++, name, text, whisper }].slice(-CHAT_LINES) }));
}

export function setPortrait(id: string, portrait: string) {
  const { players } = useStore.getState();
  const player = players[id];
  // They may have left while it was taken
  if (player) useStore.setState({ players: { ...players, [id]: { ...player, portrait } } });
}

/** Keeps what the interface shows up to date with the server. */
export function applyEvent(event: ServerEvent) {
  const { players, phase, you } = useStore.getState();
  switch (event.type) {
    case 'welcome':
      if (phase === 'reconnecting') addLine(null, 'Back online');
      useStore.setState({
        phase: 'playing',
        error: null,
        players: Object.fromEntries(event.players.map(({ id, name }) => [id, { name, portrait: null }])),
        you: event.you,
      });
      break;
    case 'joined':
      useStore.setState({ players: { ...players, [event.player.id]: { name: event.player.name, portrait: null } } });
      addLine(null, `${event.player.name} joined`);
      break;
    case 'left': {
      const { [event.id]: gone, ...rest } = players;
      useStore.setState({ players: rest });
      if (gone) addLine(null, `${gone.name} left`);
      break;
    }
    case 'chat':
      if (event.to === undefined) addLine(event.name, event.text);
      else addLine(event.id === you ? `To ${players[event.to]?.name}` : `${event.name} whispers`, event.text, true);
  }
}
