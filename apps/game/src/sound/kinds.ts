import type { SoundName } from './recipes';

/** Sounds that players can turn off by themselves, whatever their group's volume is. */
export const SOUND_KINDS = {
  wind: ['wind', 'gale', 'blizzard', 'leaves'],
  rain: ['rain', 'rainOnTent'],
  thunder: ['strike', 'thunder'],
  waves: ['waves', 'surf'],
  river: ['river'],
  birds: ['bird', 'gull', 'owl', 'wings'],
  insects: ['bee', 'crickets', 'grasshopper'],
  steps: ['grass', 'dirt', 'sand', 'wetSand', 'snow', 'tentFloor', 'wood', 'stone', 'jump', 'landing'],
  bell: ['bell'],
  plants: ['rustle'],
  water: ['wade', 'swim', 'splash', 'plop', 'struggle', 'gurgle', 'shake', 'floatie'],
  fishing: ['whip', 'bobber', 'nibble', 'bite', 'reel', 'caught', 'special', 'missed'],
  fire: ['fire', 'flare', 'torch', 'lantern', 'out', 'sizzle'],
  hugs: ['clothes', 'pat'],
  eating: ['munch'],
} as const satisfies Record<string, readonly SoundName[]>;

export type SoundKind = keyof typeof SOUND_KINDS;

const KINDS = new Map<SoundName, SoundKind>(
  (Object.keys(SOUND_KINDS) as SoundKind[]).flatMap((kind) => SOUND_KINDS[kind].map((name) => [name, kind] as const)),
);
/** None for those of menus and messages. */
export const kindOf = (name: SoundName) => KINDS.get(name);
