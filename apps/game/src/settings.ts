import { SEASONS, WEATHERS, type Season, type Weather } from '@campfire/shared';

import { parseKeys, USUAL_KEYS, type Keys } from './keys';
import { SOUND_KINDS, type SoundKind } from './sound/kinds';

/** How the game looks on this computer, and how much that asks of it. */
export interface Settings {
  /** Whether everything down to the particles goes along with how well the game runs. */
  autoQuality: boolean;
  resolution: 'half' | 'most' | 'full' | 'extra';
  /** Static ones are only those of what stands still, such as trees and tents. */
  shadows: 'off' | 'static' | 'simple' | 'fine';
  shadowDistance: 'near' | 'usual' | 'far';
  /** How many lanterns and torches give light at once. */
  lamps: '1' | '4' | '8' | '12';
  plants: 'few' | 'some' | 'all';
  particles: 'few' | 'some' | 'all';
  clouds: boolean;
  outlines: boolean;
  animals: boolean;
  /** How many frames there are in a second at most. */
  frames: '30' | '60' | 'all';
  /** What to show about how well it runs. */
  performance: 'off' | 'fps' | 'all';
  /** What the sky looks like for this player alone, or as it is at the camp. */
  time: 'camp' | 'sunrise' | 'noon' | 'evening' | 'sunset' | 'night';
  weather: 'camp' | Weather;
  /** What grows and lies around, what stands there for it, and what there is to hear. */
  season: 'camp' | Season;
  /** In any weather, but only at night. */
  aurora: 'camp' | 'on' | 'off';
  brightness: 'dim' | 'usual' | 'bright';
  colors: 'soft' | 'usual' | 'vivid';
  /** Whether the interface is light or dark, or as the device is. */
  theme: 'system' | 'light' | 'dark';
  /** How large names, speech bubbles and the chat are written. */
  textSize: 'usual' | 'large' | 'largest';
  /** For those who get sick from it, or asked their device for less of it. */
  lessMotion: boolean;
  /** Whose names are above their heads. The player's party counts as friends. */
  names: 'everyone' | 'friends' | 'nobody';
  /** How much of the world is in the picture from top to bottom, in degrees. */
  fieldOfView: number;
  /** How far the camera turns when the player looks around, in percent of the usual. */
  sensitivity: number;
  /** The same for the stick of a controller. */
  padSensitivity: number;
  /** How far one step of the scroll wheel zooms, and everything else that does, in percent of the usual. */
  zoomSpeed: number;
  /** Whether up looks down, and the other way around. */
  reverseLook: boolean;
  /** How far a stick has to be pushed before it counts, in percent, as old ones never quite rest. */
  deadZone: number;
  /** Whether the right stick walks and the left one looks around. */
  swapSticks: boolean;
  /** The names of keys on the buttons that do the same. */
  showKeys: boolean;
  /** Whether controllers and phones shake for what shouldn't be missed. */
  vibration: boolean;
  /** Where the thumb that walks is on a touch screen. Jumping is on the other side. */
  walkSide: 'left' | 'right';
  /** Whether the stick there comes to wherever the thumb lands, or stays in its corner. */
  stickPlace: 'thumb' | 'corner';
  /** Whether they run as soon as it's pushed all the way, instead of further than that. */
  alwaysRun: boolean;
  /** How large the stick and the buttons for the other thumb are. */
  touchSize: 'small' | 'usual' | 'large';
  /** How well they can be seen on top of the world, in percent. */
  touchVisibility: number;
  /** Whether the player holds a key to run, or presses it to start and again to stop. */
  run: 'hold' | 'toggle';
  /** The key for everything that has one. */
  keys: Keys;
  /** How loud everything is, in percent, voices too, and how loud each kind of sound is next to that. */
  mainVolume: number;
  natureVolume: number;
  worldVolume: number;
  menuVolume: number;
  messageVolume: number;
  /** What there is to hear while the player is in another tab, voices with all but `nothing`. */
  background: 'all' | 'messages' | 'nothing';
  /** Which sounds the player doesn't want to hear at all. */
  silenced: readonly SoundKind[];
  /** Whether the player hears others and can talk to them. */
  voice: boolean;
  /** Whether it's on while they hold a key, or all the time: for those close by, and for their party. */
  microphone: 'push' | 'open';
  partyMicrophone: 'push' | 'open';
  /** Which one it is, as the browser calls it. Empty for whichever the device uses. */
  microphoneId: string;
  /** What the browser takes out of the player's voice: noise around them, and what comes out of their speakers. */
  noiseSuppression: boolean;
  echoCancellation: boolean;
  /** How loud others are, in percent. */
  voiceVolume: number;
  partyVolume: number;
  /** Up to where the player hears those close by, and up to where those hear them, in metres. */
  hearsUntil: number;
  heardUntil: number;
}

export type Quality = 'low' | 'medium' | 'high';

type Graphics = Pick<
  Settings,
  'resolution' | 'shadows' | 'shadowDistance' | 'lamps' | 'plants' | 'particles' | 'clouds' | 'outlines' | 'animals'
>;

const ALL = { clouds: true, outlines: true, animals: true };

export const QUALITIES: Record<Quality, Graphics> = {
  low: {
    resolution: 'half',
    shadows: 'off',
    shadowDistance: 'near',
    lamps: '1',
    plants: 'few',
    particles: 'few',
    ...ALL,
  },
  medium: {
    resolution: 'most',
    shadows: 'simple',
    shadowDistance: 'usual',
    lamps: '4',
    plants: 'some',
    particles: 'some',
    ...ALL,
  },
  high: {
    resolution: 'full',
    shadows: 'fine',
    shadowDistance: 'usual',
    lamps: '4',
    plants: 'all',
    particles: 'all',
    ...ALL,
  },
};

/** From high over medium to low, with less to draw each time. What's missed the least goes first. */
export const LEVELS: readonly Graphics[] = [
  QUALITIES.high,
  { ...QUALITIES.high, shadows: 'simple' },
  { ...QUALITIES.medium, resolution: 'full' },
  QUALITIES.medium,
  { ...QUALITIES.medium, shadowDistance: 'near', lamps: '1' },
  { ...QUALITIES.low, resolution: 'most', shadows: 'simple' },
  { ...QUALITIES.low, resolution: 'most' },
  QUALITIES.low,
];

/** How far voices can be heard, in metres. */
export const VOICE_DISTANCE = { least: 5, usual: 20, most: 40, step: 5 };
/** In degrees. */
export const FIELD_OF_VIEW = { least: 40, usual: 50, most: 80 };
/** In percent, for whatever can be faster or slower than usual. */
export const SPEED = { least: 20, usual: 100, most: 300, step: 10 };

/** In percent. They have to be found, still. */
export const VISIBILITY = { least: 20, usual: 100, most: 100, step: 10 };
/** In percent of all the way. */
export const DEAD_ZONE = { least: 4, usual: 18, most: 50, step: 2 };

export const DEFAULT_SETTINGS: Settings = {
  ...QUALITIES.high,
  autoQuality: true,
  frames: 'all',
  performance: 'off',
  time: 'camp',
  weather: 'camp',
  season: 'camp',
  aurora: 'camp',
  brightness: 'usual',
  colors: 'usual',
  theme: 'system',
  textSize: 'usual',
  lessMotion: false,
  names: 'everyone',
  fieldOfView: FIELD_OF_VIEW.usual,
  sensitivity: SPEED.usual,
  padSensitivity: SPEED.usual,
  zoomSpeed: SPEED.usual,
  reverseLook: false,
  deadZone: DEAD_ZONE.usual,
  swapSticks: false,
  showKeys: true,
  vibration: true,
  walkSide: 'left',
  stickPlace: 'thumb',
  alwaysRun: false,
  touchSize: 'usual',
  touchVisibility: VISIBILITY.usual,
  run: 'hold',
  keys: USUAL_KEYS,
  mainVolume: 100,
  natureVolume: 100,
  worldVolume: 100,
  menuVolume: 100,
  messageVolume: 100,
  background: 'messages',
  silenced: [],
  voice: true,
  microphone: 'push',
  partyMicrophone: 'push',
  microphoneId: '',
  noiseSuppression: false,
  echoCancellation: false,
  voiceVolume: 100,
  partyVolume: 100,
  hearsUntil: VOICE_DISTANCE.usual,
  heardUntil: VOICE_DISTANCE.usual,
};

/** The share of the screen's pixels, along each side, that get drawn. */
export const RESOLUTIONS: Record<Settings['resolution'], number> = {
  half: 0.5,
  most: 0.75,
  full: 1,
  extra: 1.5,
};
/** The share of all plants or particles that there are. */
export const SHARES: Record<Settings['plants' | 'particles'], number> = { few: 0.3, some: 0.65, all: 1 };
/** The hour of the day the sky stays at. */
export const HOURS: Record<Settings['time'], number | null> = {
  camp: null,
  sunrise: 6,
  noon: 12,
  evening: 18.5,
  sunset: 20.1,
  night: 0,
};
/** How large the stick and the buttons are, next to the usual. */
export const TOUCH_SIZES: Record<Settings['touchSize'], number> = { small: 0.8, usual: 1, large: 1.3 };
/** How large text is, next to the usual. */
export const TEXT_SIZES: Record<Settings['textSize'], number> = { usual: 1, large: 1.2, largest: 1.4 };
/** How far shadows reach, next to the usual. */
export const SHADOW_DISTANCES: Record<Settings['shadowDistance'], number> = { near: 0.6, usual: 1, far: 1.7 };
/** How bright the picture is, next to how it's drawn. */
export const BRIGHTNESS: Record<Settings['brightness'], number> = { dim: 0.8, usual: 1, bright: 1.15 };
/** The same for how colorful it is. */
export const COLORFULNESS: Record<Settings['colors'], number> = { soft: 0.75, usual: 1, vivid: 1.25 };

const GRAPHICS = Object.keys(QUALITIES.high) as (keyof Graphics)[];
const isLike = (settings: Graphics, graphics: Graphics) => GRAPHICS.every((key) => settings[key] === graphics[key]);

/** Which quality the settings add up to, or null for a mix. */
export function qualityOf(settings: Settings): Quality | null {
  const names = Object.keys(QUALITIES) as Quality[];
  return names.find((name) => isLike(settings, QUALITIES[name])) ?? null;
}

/** Which of the levels they are at, or null for none of them. */
export function levelOf(settings: Settings) {
  const level = LEVELS.findIndex((one) => isLike(settings, one));
  return level < 0 ? null : level;
}

const PERCENT = Array.from({ length: 101 }, (_, percent) => percent);
/** Everywhere a slider can stop. */
const stepsOf = ({ least, most, step }: typeof SPEED) =>
  Array.from({ length: (most - least) / step + 1 }, (_, steps) => least + steps * step);
const SPEEDS = stepsOf(SPEED);
const DEAD_ZONES = stepsOf(DEAD_ZONE);
const VOICE_DISTANCES = stepsOf(VOICE_DISTANCE);

/** For everything there's one pick of. */
const OPTIONS: { [Key in Exclude<keyof Settings, 'silenced' | 'keys' | 'microphoneId'>]: readonly Settings[Key][] } = {
  autoQuality: [true, false],
  resolution: ['half', 'most', 'full', 'extra'],
  shadows: ['off', 'static', 'simple', 'fine'],
  shadowDistance: ['near', 'usual', 'far'],
  lamps: ['1', '4', '8', '12'],
  plants: ['few', 'some', 'all'],
  particles: ['few', 'some', 'all'],
  clouds: [true, false],
  outlines: [true, false],
  animals: [true, false],
  frames: ['30', '60', 'all'],
  performance: ['off', 'fps', 'all'],
  time: ['camp', 'sunrise', 'noon', 'evening', 'sunset', 'night'],
  weather: ['camp', ...WEATHERS],
  season: ['camp', ...SEASONS],
  aurora: ['camp', 'on', 'off'],
  brightness: ['dim', 'usual', 'bright'],
  colors: ['soft', 'usual', 'vivid'],
  theme: ['system', 'light', 'dark'],
  textSize: ['usual', 'large', 'largest'],
  lessMotion: [true, false],
  names: ['everyone', 'friends', 'nobody'],
  fieldOfView: Array.from(
    { length: FIELD_OF_VIEW.most - FIELD_OF_VIEW.least + 1 },
    (_, more) => FIELD_OF_VIEW.least + more,
  ),
  sensitivity: SPEEDS,
  padSensitivity: SPEEDS,
  zoomSpeed: SPEEDS,
  reverseLook: [true, false],
  deadZone: DEAD_ZONES,
  swapSticks: [true, false],
  showKeys: [true, false],
  vibration: [true, false],
  walkSide: ['left', 'right'],
  stickPlace: ['thumb', 'corner'],
  alwaysRun: [true, false],
  touchSize: ['small', 'usual', 'large'],
  touchVisibility: stepsOf(VISIBILITY),
  run: ['hold', 'toggle'],
  mainVolume: PERCENT,
  natureVolume: PERCENT,
  worldVolume: PERCENT,
  menuVolume: PERCENT,
  messageVolume: PERCENT,
  background: ['all', 'messages', 'nothing'],
  voice: [true, false],
  microphone: ['push', 'open'],
  partyMicrophone: ['push', 'open'],
  noiseSuppression: [true, false],
  echoCancellation: [true, false],
  voiceVolume: PERCENT,
  partyVolume: PERCENT,
  hearsUntil: VOICE_DISTANCES,
  heardUntil: VOICE_DISTANCES,
};

/** What's on which page of the settings, all there is. */
export const PAGES = {
  graphics: ['autoQuality', ...GRAPHICS, 'frames', 'performance'],
  view: ['time', 'weather', 'season', 'aurora', 'brightness', 'colors', 'theme', 'textSize', 'names', 'lessMotion'],
  audio: [
    'mainVolume',
    'natureVolume',
    'worldVolume',
    'menuVolume',
    'messageVolume',
    'silenced',
    'background',
    'voice',
    'hearsUntil',
    'heardUntil',
    'voiceVolume',
    'partyVolume',
    'microphone',
    'partyMicrophone',
    'microphoneId',
    'noiseSuppression',
    'echoCancellation',
  ],
  controls: [
    'sensitivity',
    'padSensitivity',
    'zoomSpeed',
    'fieldOfView',
    'run',
    'reverseLook',
    'deadZone',
    'swapSticks',
    'vibration',
    'walkSide',
    'stickPlace',
    'touchSize',
    'touchVisibility',
    'alwaysRun',
    'showKeys',
    'keys',
  ],
} as const satisfies Record<string, readonly (keyof Settings)[]>;
export type Page = keyof typeof PAGES;

/** What a page has in the settings. */
export const pageOf = (page: Page, settings: Settings): Partial<Settings> =>
  Object.fromEntries(PAGES[page].map((name) => [name, settings[name]]));

/** Whether a page is as it usually is. How much there is to draw may be anything while that goes up and down by itself. */
export function isUsual(page: Page, settings: Settings, usual: Settings) {
  const isOwn = (name: keyof Settings) => !settings.autoQuality || !(GRAPHICS as readonly string[]).includes(name);
  return PAGES[page].filter(isOwn).every((name) => JSON.stringify(settings[name]) === JSON.stringify(usual[name]));
}

/** Makes settings of whatever was saved, with the usual ones for what's missing or unknown. */
export function parseSettings(saved: unknown, usual = DEFAULT_SETTINGS): Settings {
  const settings: Settings = { ...usual };
  if (typeof saved !== 'object' || saved === null) return settings;
  const found = Object.entries(saved).filter(([key, value]) => {
    const options: readonly unknown[] | undefined = Object.hasOwn(OPTIONS, key)
      ? OPTIONS[key as keyof typeof OPTIONS]
      : undefined;
    return options?.includes(value);
  });
  if ('silenced' in saved && Array.isArray(saved.silenced)) {
    const silenced: readonly unknown[] = saved.silenced;
    settings.silenced = (Object.keys(SOUND_KINDS) as SoundKind[]).filter((kind) => silenced.includes(kind));
  }
  if ('keys' in saved) settings.keys = parseKeys(saved.keys);
  if ('microphoneId' in saved && typeof saved.microphoneId === 'string') settings.microphoneId = saved.microphoneId;
  Object.assign(settings, Object.fromEntries(found));
  // There were only the frames before
  if ('showFps' in saved && saved.showFps === true && !('performance' in saved)) settings.performance = 'fps';
  // They were one and the same before
  if ('sensitivity' in saved && !('padSensitivity' in saved)) settings.padSensitivity = settings.sensitivity;
  return settings;
}
