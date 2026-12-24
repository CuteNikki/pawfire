import { create } from 'zustand';

import {
  clockTime,
  CLOTHES_COLORS,
  HAT_COLORS,
  parseSavedLook,
  placeOf,
  randomLook,
  sameLook,
  SPECIES_COATS,
  type Clothes,
  type Eyes,
  type Hat,
  type Look,
  type Pace,
  type Season,
  type ServerEvent,
  type Species,
  type Weather,
} from '@campfire/shared';

import { ruleText } from './commands';
import type { Device } from './device';
import type { Neighbor, Offer } from './game/game';
import { splitMentions, type Part } from './mentions';
import type { Session } from './session';
import { DEFAULT_SETTINGS, parseSettings, QUALITIES, type Settings } from './settings';

/** How many lines the chat keeps. */
const CHAT_LINES = 60;
/** How many characters a player can save. */
export const KEPT_LOOKS = 12;
const SAVED = 'campfire:look';
const SAVED_SETTINGS = 'campfire:settings';

export interface Someone {
  name: string;
  /** A picture of their cat, once it's taken. */
  portrait: string | null;
}

type Tone = 'whisper' | 'error';

export interface ChatLine {
  key: number;
  /** Nobody, for lines such as "Mochi joined". */
  name: string | null;
  parts: Part[];
  /** For what only two can read, and for what went wrong. */
  tone?: Tone | undefined;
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
  /** The characters they saved, to go back to. */
  kept: Look[];
  settings: Settings;
  /** What the player used last to play. */
  device: Device;
  /** Everyone at the camp by id, oneself included. */
  players: Record<string, Someone>;
  /** One's own id. */
  you: string | null;
  /** Who is close enough to do something with, and where on their label to offer it. */
  neighbor: (Neighbor & { slot: HTMLElement }) | null;
  /** What there is to do right here, and where to show it. */
  offer: (Offer & { slot: HTMLElement }) | null;
  /** Whether the player holds their lantern or torch. */
  light: boolean;
  chat: ChatLine[];
  /** Who gets what is typed into the chat, unless it's everyone. */
  whisperTo: { id: string; name: string; /** Opens the chat to write to them. */ write?: boolean } | null;
  /** Who whispered to the player last. */
  lastWhisper: string | null;
}

function readSaved(): Pick<State, 'name' | 'look' | 'kept'> {
  const fresh = { name: '', look: randomLook(), kept: [] };
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(SAVED) ?? '{}');
    if (typeof saved !== 'object' || saved === null) return fresh;
    const look = 'look' in saved ? parseSavedLook(saved.look) : null;
    // Whoever made a character before they could save any doesn't lose it to the first other one they try
    const kept = 'kept' in saved && Array.isArray(saved.kept) ? saved.kept.map(parseSavedLook) : [look];
    return {
      name: 'name' in saved && typeof saved.name === 'string' ? saved.name : fresh.name,
      look: look ?? fresh.look,
      kept: kept.filter((one) => one !== null).slice(0, KEPT_LOOKS),
    };
  } catch {
    // Storage can be blocked, or hold something else
    return fresh;
  }
}

/** Whether the screen is made for fingers, as on phones. */
const isTouchScreen = window.matchMedia('(pointer: coarse)').matches;

function readSettings() {
  // Phones have less to draw with, and get hot
  const usual = { ...DEFAULT_SETTINGS, ...(isTouchScreen && QUALITIES.medium) };
  try {
    return parseSettings(JSON.parse(localStorage.getItem(SAVED_SETTINGS) ?? 'null'), usual);
  } catch {
    return usual;
  }
}

export const useStore = create<State>(() => ({
  session: null,
  phase: 'menu',
  error: null,
  unsupported: false,
  ...readSaved(),
  settings: readSettings(),
  device: isTouchScreen ? 'touch' : 'keys',
  players: {},
  you: null,
  neighbor: null,
  offer: null,
  light: false,
  chat: [],
  whisperTo: null,
  lastWhisper: null,
}));

function save() {
  const { name, look, kept } = useStore.getState();
  try {
    localStorage.setItem(SAVED, JSON.stringify({ name, look, kept }));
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

/** Saves the character as it is now, next to the others. */
export function keepLook() {
  const { look, kept } = useStore.getState();
  if (kept.length === KEPT_LOOKS || kept.some((other) => sameLook(other, look))) return;
  useStore.setState({ kept: [...kept, look] });
  save();
}

export function dropLook(look: Look) {
  useStore.setState(({ kept }) => ({ kept: kept.filter((other) => !sameLook(other, look)) }));
  save();
}

/** The fur the player had as each animal, and the colors of each hat and piece of clothing, to find them like that again. */
const speciesCoats = { ...SPECIES_COATS };
const hatColors = { ...HAT_COLORS };
const clothesColors = { ...CLOTHES_COLORS };

/** Both eyes, as long as they are the same. */
export function setEyes(color: Eyes) {
  const { eyes, otherEye } = useStore.getState().look;
  setLook(eyes === otherEye ? { eyes: color, otherEye: color } : { eyes: color });
}

export function setSpecies(species: Species) {
  const { species: before, coat, pattern, mark, nose, beans } = useStore.getState().look;
  speciesCoats[before] = { coat, pattern, mark, nose, beans };
  setLook({ species, ...speciesCoats[species] });
}

export function setHat(hat: Hat) {
  const { hat: before, hatColor, hatPattern, hatMark } = useStore.getState().look;
  if (before !== 'none') hatColors[before] = { hatColor, hatPattern, hatMark };
  setLook({ hat, ...hatColors[hat] });
}

export function setClothes(clothes: Clothes) {
  const { clothes: before, clothesColor, clothesPattern, clothesMark } = useStore.getState().look;
  if (before !== 'none') clothesColors[before] = { clothesColor, clothesPattern, clothesMark };
  setLook({ clothes, ...clothesColors[clothes] });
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

/** What someone did who changed the weather, or the season. */
const CALLED: Record<Weather | Pace, string> = {
  clear: 'cleared up the sky',
  cloudy: 'brought the clouds',
  rain: 'made it rain',
  storm: 'called a thunderstorm',
  fog: 'let the fog in',
  snow: 'made it snow',
  stop: 'stopped the weather from changing',
  go: 'let the weather change by itself',
};
const TURNED: Record<Season | Pace, string> = {
  spring: 'turned it into spring',
  summer: 'turned it into summer',
  fall: 'turned it into fall',
  winter: 'turned it into winter',
  christmas: 'turned it into Christmas',
  stop: 'stopped the seasons from changing',
  go: 'let the seasons change by themselves',
};
/** The same, when it came by itself. */
const BEGAN: Record<Season, string> = {
  spring: 'Spring is here',
  summer: 'Summer is here',
  fall: 'Fall is here',
  winter: 'Winter is here',
  christmas: 'Christmas time is here',
};

let lineKey = 0;

export function addLine(name: string | null, text: string, tone?: Tone) {
  useStore.setState(({ chat, players }) => {
    // Found now, as they may be gone later
    const parts = splitMentions(text, Object.values(players));
    return { chat: [...chat, { key: lineKey++, name, parts, tone }].slice(-CHAT_LINES) };
  });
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
    case 'time': {
      if (event.id === null) break;
      const { zone } = event.campTime;
      const time = clockTime(event.campTime.hour);
      const who = players[event.id]?.name ?? 'Someone';
      if (event.aurora) addLine(null, `${who} called an aurora`);
      else if (event.set) addLine(null, `${who} set the time to ${time}${zone ? `, as in ${placeOf(zone)}` : ''}`);
      else addLine(null, event.campTime.moves ? `${who} let time go on` : `${who} stopped the time at ${time}`);
      break;
    }
    case 'weather':
      addLine(null, `${players[event.id]?.name ?? 'Someone'} ${CALLED[event.change]}`);
      break;
    case 'rule':
      addLine(null, `${players[event.id]?.name ?? 'Someone'} set ${event.rule} to ${ruleText(event.value)}`);
      break;
    case 'season': {
      const { id, change, campSeason } = event;
      addLine(null, id ? `${players[id]?.name ?? 'Someone'} ${TURNED[change]}` : BEGAN[campSeason.season]);
      break;
    }
    case 'chat':
      if (event.to === undefined) addLine(event.name, event.text);
      else if (event.id === you) addLine(`To @${players[event.to]?.name}`, event.text, 'whisper');
      else {
        addLine(`${event.name} whispers`, event.text, 'whisper');
        useStore.setState({ lastWhisper: event.id });
      }
  }
}
