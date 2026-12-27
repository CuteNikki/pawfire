import type { SoundName } from './recipes';

/** Sounds that players can turn off by themselves, whatever their group's volume is. Those in two of them go with either one. */
export const SOUND_KINDS = {
  wind: ['wind', 'gale', 'blizzard', 'leaves'],
  rain: ['rain', 'rainOnTent', 'sizzle'],
  thunder: ['strike', 'thunder'],
  waves: ['waves', 'surf'],
  river: ['river'],
  birds: ['bird', 'gull', 'owl', 'wings'],
  insects: ['bee', 'crickets', 'grasshopper'],
  steps: [
    'grass',
    'dirt',
    'sand',
    'wetSand',
    'snow',
    'tentFloor',
    'wood',
    'stone',
    'jump',
    'landing',
    'snowScoop',
    'snowPress',
    'snowThrow',
    'snowBreaks',
    'snowHits',
    'snowComes',
  ],
  bell: ['bell'],
  plants: ['rustle'],
  water: [
    'wade',
    'swim',
    'splash',
    'splashShallow',
    'puddle',
    'splat',
    'plop',
    'struggle',
    'gurgle',
    'shake',
    'floatie',
    'floatieOff',
  ],
  fishing: ['whip', 'bobber', 'nibble', 'bite', 'reel', 'caught', 'special', 'missed'],
  fire: ['fire', 'flare', 'torch', 'lantern', 'out', 'sizzle'],
  hugs: ['clothes', 'pat', 'stroke'],
  eating: ['munch', 'crunch', 'chew'],
} as const satisfies Record<string, readonly SoundName[]>;

export type SoundKind = keyof typeof SOUND_KINDS;

const KINDS = new Map<SoundName, SoundKind[]>();
for (const kind of Object.keys(SOUND_KINDS) as SoundKind[])
  for (const name of SOUND_KINDS[kind]) KINDS.set(name, [...(KINDS.get(name) ?? []), kind]);
/** None for those of menus and messages. */
export const kindsOf = (name: SoundName): readonly SoundKind[] => KINDS.get(name) ?? [];
