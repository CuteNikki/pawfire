import { create } from 'zustand';

import {
  addCatch,
  clockTime,
  CLOTHES_COLORS,
  findOf,
  GLASSES_COLORS,
  HAT_COLORS,
  isHub,
  KEPT_LOOKS,
  placeOf,
  sameLook,
  SPECIES_COATS,
  type Bars,
  type CampAbout,
  type CampRank,
  type CampSeason,
  type CampTime,
  type CampWeather,
  type Catch,
  type Clothes,
  type Collection,
  type Eyes,
  type FriendsAnswer,
  type Glasses,
  type Hat,
  type Look,
  type Measure,
  type Pace,
  type Party,
  type PartyInvite,
  type Person,
  type Player,
  type Privacy,
  type Reason,
  type Role,
  type Season,
  type ServerEvent,
  type Species,
  type VoicePass,
  type WeatherChange,
} from '@campfire/shared';

import type { Target } from './camps';
import { ruleText } from './commands';
import type { Device } from './device';
import type { AtBoard } from './game/at-table';
import type { Neighbor, Offer } from './game/game';
import { readLayout, type Layout } from './layout';
import { splitMentions, withName, type Part } from './mentions';
import { isGraphicsKept } from './quality';
import { SEASON_WORDS, seasonWords } from './season-words';
import type { Session } from './session';
import { DEFAULT_SETTINGS, parseSettings, QUALITIES, type Settings } from './settings';
import { readAccount, readCounter, readGuest } from './storage';
import type { ChannelKind } from './voice/channel';
import { readVolumes, type Volumes } from './volumes';

/** How many lines the chat keeps. */
const CHAT_LINES = 60;
const SAVED_SETTINGS = 'campfire:settings';

export interface Someone {
  name: string;
  /** Whether the camp is theirs. */
  isOwner: boolean;
  /** Whether the owner has picked them to help with this camp. Undefined if the server doesn't know such a thing. */
  isCampModerator?: boolean | undefined;
  /** Whether they look after the whole game. */
  role: Role | null;
  /** A picture of their cat, once it's taken. */
  portrait: string | null;
}

/** What the player is asked once more before it's done about someone, by their id at the camp. */
export type Asking = { name: string } & (
  | { about: 'report'; id: string }
  | { about: 'block' | 'send-out' | 'keep-out' | 'camp-moderator'; id: string }
  /** Also by their id on the list of a camp that the player may not be at. */
  | { about: 'drop-camp-moderator'; id: string; camp?: string }
  /** The player themselves, by the address of the camp, and with its name. */
  | { about: 'stop-helping'; id: string }
  /** With what tells them from someone else who is called the same. */
  | { about: 'game-moderator'; id: string; look: Look; camp: string; since?: number }
  /** Someone who plays, or whom a report is about. */
  | {
      about: 'measure';
      target: { player: string } | { report: string };
      measure: Measure;
      reason?: Reason;
    }
);

/** Someone to whisper to, by their id at the camp, and that of the friendship for a friend, who gets it anywhere. */
export interface Whispered {
  id: string;
  name: string;
  friend?: string;
}

type Tone = 'whisper' | 'party' | 'error' | 'news' | 'joined' | 'left';

/** Whoever wrote something, as they were then: they may be gone by the time it's read. */
export interface Sender {
  name: string;
  /** Their id at the camp, for those who are there. */
  player: string | null;
  portrait: string | null;
  /** What they look like, where there's no picture yet. */
  look: Look | null;
}

export interface ChatLine {
  key: number;
  /** Nobody, for what the game itself says. */
  from: Sender | null;
  /** Whom it's about, for the game to say so next to their face. */
  who?: Sender | undefined;
  /** What goes above what the game says, or next to the name of whoever wrote it: "whispers to you". */
  title: string | null;
  parts: Part[];
  /** For what only some can read, what went wrong, and who comes and goes. */
  tone?: Tone | undefined;
}

interface State {
  /** There once the 3D world is built. */
  session: Session | null;
  phase: 'menu' | 'joining' | 'playing' | 'reconnecting';
  error: string | null;
  /** They are at a camp, and on their way to another one. */
  moving: boolean;
  /** This browser can't draw the game. */
  unsupported: boolean;
  name: string;
  look: Look;
  /** The characters they saved, to go back to. */
  kept: Look[];
  /** What they have caught. */
  catches: Collection;
  /** Whether they are signed in. Null until the server has said so, or when it has no accounts. */
  account: 'guest' | 'signed-in' | null;
  /** Who they are at Discord, while they are signed in and the server knows. */
  person: Person | null;
  /** Whether they look after the whole game, as the account says. Without a camp, it's all there is to go by. */
  accountRole: Role | null;
  /** What others see of them, while they are signed in and the server has said so. */
  privacy: Privacy | null;
  /** Who their friends are, once the server has said so. */
  friends: FriendsAnswer | null;
  /** They came back from Discord without an account. */
  signInFailed: boolean;
  /** Whether there has been a controller since the page was opened. */
  hasPad: boolean;
  /** Whether there's only the world to see, for a picture of it. */
  isPhoto: boolean;
  settings: Settings;
  layout: Layout;
  /** What the player used last to play. */
  device: Device;
  /** Everyone at the camp by id, oneself included. */
  players: Record<string, Someone>;
  /** How long it takes to each of them and back, in ms, once that's known. */
  pings: Record<string, number>;
  /** What it's like at the camp, for everyone there. */
  camp: {
    about: CampAbout;
    /** Whether the player can change any of it. */
    mayChange: boolean;
    time: CampTime;
    weather: CampWeather;
    season: CampSeason;
  } | null;
  /** The camp to join next, or null for everyone's. */
  target: Target | null;
  /** One's own id. */
  you: string | null;
  /** Who is close enough to do something with, and where on their label to offer it. */
  neighbor: (Neighbor & { slot: HTMLElement }) | null;
  /** What there is to do right here, and where to show it. */
  offer: (Offer & { slot: HTMLElement }) | null;
  /** The game they play at a table, if they sit at one. */
  board: AtBoard | null;
  /** Whether there's snow within reach to make a snowball of, or one in the player's paw. */
  snowball: 'near' | 'held' | null;
  /** Whether the player holds their lantern or torch. */
  light: boolean;
  /** The voice chats there are for the player, and whether their microphone is on in them. */
  channels: Record<
    ChannelKind,
    ({ isConnected: boolean; isOn: boolean } & Pick<VoicePass, 'listensOnly' | 'unseen'>) | null
  >;
  /** What the player can't do for now, and why. */
  bars: Bars;
  /** For those who look after the game: whether nobody sees them, whether they fly, and how many reports are open. */
  ghost: { hidden: boolean; flying: boolean };
  reports: number;
  asking: Asking | null;
  /** Their party, and those who want them in theirs. */
  party: Party | null;
  partyInvites: PartyInvite[];
  /** Those whose voice the player doesn't want to hear, by their ids at the camp and in the party. */
  muted: Record<string, true>;
  /** How loud someone's voice is for them, by the ids they go by, and as it always is for everyone else. */
  volumes: Volumes;
  chat: ChatLine[];
  /** Who gets what is typed into the chat, unless it's everyone. */
  whisperTo: Whispered | null;
  /** Or whether that's their party. */
  toParty: boolean;
  /** How often something else than the chat has opened it to write to someone. */
  chatOpened: number;
  /** Who whispered to the player last. */
  lastWhisper: string | null;
}

/** Whether the screen is made for fingers, as on phones. */
const isTouchScreen = window.matchMedia('(pointer: coarse)').matches;

/** What the settings are on this device until the player changes them. */
export const USUAL_SETTINGS: Settings = {
  ...DEFAULT_SETTINGS,
  // Phones have less to draw with, and get hot
  ...(isTouchScreen && QUALITIES.medium),
  lessMotion: window.matchMedia('(prefers-reduced-motion: reduce)').matches,
};

function readSettings() {
  try {
    const usual = { ...USUAL_SETTINGS, autoQuality: !isGraphicsKept() };
    return parseSettings(JSON.parse(localStorage.getItem(SAVED_SETTINGS) ?? 'null'), usual);
  } catch {
    return USUAL_SETTINGS;
  }
}

export const useStore = create<State>(() => ({
  session: null,
  phase: 'menu',
  error: null,
  moving: false,
  unsupported: false,
  ...(readAccount()?.mine ?? readGuest()),
  account: readAccount() ? 'signed-in' : null,
  person: null,
  accountRole: null,
  privacy: null,
  friends: null,
  signInFailed: false,
  hasPad: false,
  isPhoto: false,
  settings: readSettings(),
  layout: readLayout(),
  device: isTouchScreen ? 'touch' : 'keys',
  players: {},
  pings: {},
  camp: null,
  target: null,
  you: null,
  neighbor: null,
  offer: null,
  board: null,
  snowball: null,
  light: false,
  bars: {},
  ghost: { hidden: false, flying: false },
  reports: 0,
  asking: null,
  channels: { near: null, party: null },
  party: null,
  partyInvites: [],
  muted: {},
  volumes: readVolumes(),
  chat: [],
  whisperTo: null,
  toParty: false,
  chatOpened: 0,
  lastWhisper: null,
}));

/** Opens the chat to write to someone, or to the party. */
export function writeTo(to: Whispered | 'party') {
  useStore.setState(({ chatOpened }) => ({
    whisperTo: to === 'party' ? null : to,
    toParty: to === 'party',
    chatOpened: chatOpened + 1,
  }));
}

export function setName(name: string) {
  useStore.setState({ name });
}

export function setLook(change: Partial<Look>) {
  useStore.setState(({ look }) => ({ look: { ...look, ...change } }));
}

/** Saves the character as it is now, next to the others. */
export function keepLook() {
  const { look, kept } = useStore.getState();
  if (kept.length === KEPT_LOOKS || kept.some((other) => sameLook(other, look))) return;
  useStore.setState({ kept: [...kept, look] });
}

export function dropLook(look: Look) {
  useStore.setState(({ kept }) => ({ kept: kept.filter((other) => !sameLook(other, look)) }));
}

/** Puts something into the player's collection. Says what's special about it. */
export function countCatch(caught: Catch) {
  const { catches } = useStore.getState();
  const before = catches[findOf(caught)];
  useStore.setState({ catches: addCatch(catches, caught, readCounter(), Date.now()) });
  if (!before) return 'Your first!';
  if (caught.size > before.biggest) return 'Your biggest!';
  return caught.size < before.smallest ? 'Your smallest!' : null;
}

/** The fur the player had as each animal, and the colors of each hat and piece of clothing, to find them like that again. */
const speciesCoats = { ...SPECIES_COATS };
const hatColors = { ...HAT_COLORS };
const glassesColors = { ...GLASSES_COLORS };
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

export function setGlasses(glasses: Glasses) {
  const { glasses: before, glassesColor } = useStore.getState().look;
  if (before !== 'none') glassesColors[before] = { glassesColor };
  setLook({ glasses, ...glassesColors[glasses] });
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
const CALLED: Record<WeatherChange, string> = {
  clear: 'cleared up the sky',
  cloudy: 'brought the clouds',
  rain: 'made it rain',
  storm: 'called a thunderstorm',
  fog: 'let the fog in',
  snow: 'made it snow',
  blizzard: 'called a blizzard',
  aurora: 'called an aurora',
  stop: 'stopped the weather from changing',
  go: 'let the weather change by itself',
};
const TURNED: Record<Season | Pace, string> = {
  ...seasonWords('turned'),
  stop: 'stopped the seasons from changing',
  go: 'let the seasons change by themselves',
};
let lineKey = 0;

/** Something that the game says, with a title above it or without one. */
export const addLine = (title: string | null, text: string, tone?: Tone) => add({ from: null, title, tone }, text);

/**
 * Something that the game says about someone, next to their face. Their name goes where the text has `{name}`. Without
 * that, it isn't about them after all, and there's no face.
 */
export function addAbout(who: Sender, text: string, tone?: Tone) {
  const parts = withName(text, who.name);
  if (parts.some(({ mention }) => mention)) addParts({ from: null, who, title: null, tone, parts });
  else addLine(null, text, tone);
}

// Names are found now, as they may be gone later
const add = (line: Pick<ChatLine, 'from' | 'title' | 'tone'>, text: string) =>
  addParts({ ...line, parts: splitMentions(text, Object.values(useStore.getState().players)) });

function addParts(line: Omit<ChatLine, 'key'>) {
  const { from, title, parts } = line;
  useStore.setState(({ chat }) => {
    const last = chat.at(-1);
    // The game says the same thing only once, however often it's asked for
    const isSame =
      !from && !title && last && !last.from && !last.title && JSON.stringify(last.parts) === JSON.stringify(parts);
    const before = isSame ? chat.slice(0, -1) : chat;
    return { chat: [...before, { key: lineKey++, ...line }].slice(-CHAT_LINES) };
  });
}

/**
 * Someone the player hears from or about, by their id at the camp, in the party, or that of a friendship or an invite.
 * They may be somewhere else, and be gone by the time it's said, so ask for them before doing something about it.
 */
export function whoIs(id: string | null, name: string, look: Look | null = null): Sender {
  const { players, party, partyInvites, friends } = useStore.getState();
  const { friends: made = [], asking = [], asked = [], blocked = [] } = friends ?? {};
  const known = [...(party?.members ?? []), ...made, ...asking, ...asked, ...blocked];
  const one = id === null ? undefined : known.find((other) => other.id === id || other.player === id);
  const player = id !== null && id in players ? id : (one?.player ?? null);
  return {
    name,
    player,
    portrait: (player && players[player]?.portrait) || null,
    look: look ?? one?.look ?? partyInvites.find((invite) => invite.id === id)?.look ?? null,
  };
}

/** Something that someone at the camp does, who may just have left. */
export function addDone(id: string, what: string, tone?: Tone) {
  const name = useStore.getState().players[id]?.name;
  if (name === undefined) addLine(null, `Someone ${what}`, tone);
  else addAbout(whoIs(id, name), `{name} ${what}`, tone);
}

/** The player, who sees what they whisper too. */
const yourself = () => {
  const { you, players, name, look } = useStore.getState();
  return whoIs(you, (you && players[you]?.name) || name, look);
};

export function setPortrait(id: string, portrait: string) {
  const { players } = useStore.getState();
  const player = players[id];
  // They may have left while it was taken
  if (player) useStore.setState({ players: { ...players, [id]: { ...player, portrait } } });
}

const someoneOf = ({ name, isOwner, isCampModerator, role }: Player): Someone => ({
  name,
  isOwner,
  isCampModerator,
  role,
  portrait: null,
});

/** Whether the player looks after the whole game, also without a camp. */
export const myRole = (
  { players, you, accountRole }: Pick<State, 'players' | 'you' | 'accountRole'> = useStore.getState(),
) => {
  const me = you ? players[you] : undefined;
  return me ? me.role : accountRole;
};

/** What someone is at this camp, if it's more than a visitor. The player themselves, if nobody else is meant. */
export function campRank(
  { players, you }: Pick<State, 'players' | 'you'> = useStore.getState(),
  id = you,
): CampRank | null {
  const someone = id === null ? undefined : players[id];
  return someone?.isOwner ? 'owner' : someone?.isCampModerator ? 'camp-moderator' : null;
}

/** Keeps what's new about the camp, which some events bring along. */
function updateCamp(event: ServerEvent) {
  const { camp } = useStore.getState();
  if (event.type === 'welcome') {
    const { about, mayChange, campTime: time, campWeather: weather, campSeason: season } = event;
    useStore.setState({ camp: { about, mayChange, time, weather, season } });
  } else if (!camp) return;
  else if (event.type === 'about') useStore.setState({ camp: { ...camp, about: event.about } });
  else if (event.type === 'camp' || event.type === 'rule') {
    const { campTime: time, campWeather: weather, campSeason: season } = event;
    useStore.setState({ camp: { ...camp, time, weather, season } });
  } else if (event.type === 'time') useStore.setState({ camp: { ...camp, time: event.campTime } });
  else if (event.type === 'season') useStore.setState({ camp: { ...camp, season: event.campSeason } });
  else if (event.type === 'weather') {
    useStore.setState({ camp: { ...camp, time: event.campTime, weather: event.campWeather } });
  }
}

/** Whether the player is in the menu that the game opens with, where they can write to friends and their party already. */
export const isInMenu = ({ phase }: Pick<State, 'phase'> = useStore.getState()) =>
  phase === 'menu' || phase === 'joining';

/** Whether they are where so many come and go that nobody wants to read about each of them. */
export function isAtHub() {
  const { camp } = useStore.getState();
  return camp !== null && isHub(camp.about);
}

/** Keeps what the interface shows up to date with the server. */
export function applyEvent(event: ServerEvent) {
  updateCamp(event);
  const { players, phase, you } = useStore.getState();
  switch (event.type) {
    case 'welcome':
      if (phase === 'reconnecting') addLine(null, 'Back online');
      useStore.setState({
        phase: 'playing',
        error: null,
        players: Object.fromEntries(event.players.map((player) => [player.id, someoneOf(player)])),
        you: event.you,
        pings: {},
        bars: {},
      });
      break;
    case 'pings':
      useStore.setState({ pings: event.pings });
      break;
    case 'joined':
      useStore.setState({
        players: { ...players, [event.player.id]: someoneOf(event.player) },
      });
      if (!isAtHub()) addAbout(whoIs(event.player.id, event.player.name, event.player.look), '{name} joined', 'joined');
      break;
    case 'left': {
      const { [event.id]: gone, ...rest } = players;
      if (gone && !isAtHub()) addAbout(whoIs(event.id, gone.name), '{name} left', 'left');
      useStore.setState({ players: rest });
      break;
    }
    case 'time': {
      if (event.id === null) break;
      const { zone } = event.campTime;
      const time = clockTime(event.campTime.hour);
      if (event.set) addDone(event.id, `set the time to ${time}${zone ? `, as in ${placeOf(zone)}` : ''}`);
      else addDone(event.id, event.campTime.moves ? 'let time go on' : `stopped the time at ${time}`);
      break;
    }
    case 'weather':
      addDone(event.id, CALLED[event.change]);
      break;
    case 'rule':
      addDone(event.id, `set ${event.rule} to ${ruleText(event.value)}`);
      break;
    case 'season': {
      const { id, change, campSeason } = event;
      if (id) addDone(id, TURNED[change]);
      else addLine(null, SEASON_WORDS[campSeason.season].began);
      break;
    }
    case 'role': {
      const { id, role, mayChange, isNew } = event;
      const player = players[id];
      if (isNew)
        addLine(
          null,
          role
            ? 'You are a game moderator now, and look after the whole game, at every camp. Look under Menu > Game moderation, or interact with someone'
            : "You aren't a game moderator anymore",
          'news',
        );
      if (player) useStore.setState({ players: { ...players, [id]: { ...player, role } } });
      if (id === useStore.getState().you) useStore.setState({ accountRole: role });
      const { camp } = useStore.getState();
      if (camp && mayChange !== undefined) useStore.setState({ camp: { ...camp, mayChange } });
      break;
    }
    case 'camp-moderator': {
      const { id, on, camp } = event;
      const player = id === null ? undefined : players[id];
      if (id !== null && player)
        useStore.setState({ players: { ...players, [id]: { ...player, isCampModerator: on } } });
      // Only who it is about hears what the camp is called
      if (camp !== undefined)
        addLine(
          null,
          on
            ? `You are a camp moderator of ${camp} now, and only there. Look under Menu > Camp, or interact with someone`
            : `You aren't a camp moderator of ${camp} anymore`,
          'news',
        );
      break;
    }
    case 'game-moderator': {
      const { on, name, look, by } = event;
      const undo = myRole() === 'developer' ? '. Not right? Remove them under Menu > Game moderation > Tools' : '';
      addAbout(
        whoIs(null, name, look),
        on
          ? `{name} is a game moderator now, picked by ${by}${undo}`
          : `{name} isn't a game moderator anymore, removed by ${by}`,
        'news',
      );
      break;
    }
    case 'bars':
      useStore.setState({ bars: event.bars });
      break;
    case 'reports':
      useStore.setState({ reports: event.open });
      if (event.news) {
        const { by, look, name } = event.news;
        addAbout(whoIs(null, by, look), `{name} reported ${name}. Look under Menu > Game moderation`, 'news');
      }
      break;
    case 'announcement':
      addLine('Pawfire', event.text, 'news');
      break;
    case 'correct':
      if (event.by) addAbout(whoIs(null, event.by, event.look), '{name} brought you here');
      break;
    case 'party':
      useStore.setState({
        party: event.party,
        partyInvites: event.invites,
        ...(!event.party && { toParty: false }),
      });
      break;
    case 'party-chat':
      add({ from: whoIs(event.id, event.name), title: 'to the party', tone: 'party' }, event.text);
      break;
    case 'friend-chat':
      if (event.sent) add({ from: yourself(), title: `whispers to ${event.name}`, tone: 'whisper' }, event.text);
      else add({ from: whoIs(event.friend, event.name), title: 'whispers to you', tone: 'whisper' }, event.text);
      if (!event.sent) useStore.setState({ lastWhisper: event.friend });
      break;
    case 'friend-missed': {
      const name = useStore.getState().friends?.friends.find(({ id }) => id === event.friend)?.name ?? 'Your friend';
      const why = event.why === 'away' ? "isn't playing right now" : "doesn't take whispers right now";
      addAbout(whoIs(event.friend, name), `{name} ${why}, so they didn't get that`, 'error');
      break;
    }
    case 'chat':
      if (event.to === undefined) add({ from: whoIs(event.id, event.name), title: null }, event.text);
      else if (event.id === you)
        add({ from: yourself(), title: `whispers to ${players[event.to]?.name}`, tone: 'whisper' }, event.text);
      else {
        add({ from: whoIs(event.id, event.name), title: 'whispers to you', tone: 'whisper' }, event.text);
        useStore.setState({ lastWhisper: event.id });
      }
  }
}
