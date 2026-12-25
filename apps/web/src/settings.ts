/** How the game looks on this computer, and how much that asks of it. */
export interface Settings {
  resolution: 'half' | 'most' | 'full';
  /** Static ones are only those of what stands still, such as trees and tents. */
  shadows: 'off' | 'static' | 'simple' | 'fine';
  plants: 'few' | 'some' | 'all';
  animals: boolean;
  showFps: boolean;
}

export type Quality = 'low' | 'medium' | 'high';

type Graphics = Omit<Settings, 'showFps'>;

export const QUALITIES: Record<Quality, Graphics> = {
  low: { resolution: 'half', shadows: 'off', plants: 'few', animals: true },
  medium: { resolution: 'most', shadows: 'simple', plants: 'some', animals: true },
  high: { resolution: 'full', shadows: 'fine', plants: 'all', animals: true },
};

export const DEFAULT_SETTINGS: Settings = { ...QUALITIES.high, showFps: false };

/** The share of the screen's pixels, along each side, that get drawn. */
export const RESOLUTIONS: Record<Settings['resolution'], number> = { half: 0.5, most: 0.75, full: 1 };
/** The share of all plants that there are. */
export const PLANTS: Record<Settings['plants'], number> = { few: 0.3, some: 0.65, all: 1 };

/** Which quality the settings add up to, or null for a mix. */
export function qualityOf(settings: Settings): Quality | null {
  const names = Object.keys(QUALITIES) as Quality[];
  return (
    names.find((name) => {
      const { resolution, shadows, plants, animals } = QUALITIES[name];
      return (
        settings.resolution === resolution &&
        settings.shadows === shadows &&
        settings.plants === plants &&
        settings.animals === animals
      );
    }) ?? null
  );
}

const OPTIONS: { [Key in keyof Settings]: readonly Settings[Key][] } = {
  resolution: ['half', 'most', 'full'],
  shadows: ['off', 'static', 'simple', 'fine'],
  plants: ['few', 'some', 'all'],
  animals: [true, false],
  showFps: [true, false],
};

/** Makes settings of whatever was saved, with the usual ones for what's missing or unknown. */
export function parseSettings(saved: unknown, usual = DEFAULT_SETTINGS): Settings {
  const settings: Settings = { ...usual };
  if (typeof saved !== 'object' || saved === null) return settings;
  const found = Object.entries(saved).filter(([key, value]) => {
    const options: readonly unknown[] | undefined = Object.hasOwn(OPTIONS, key)
      ? OPTIONS[key as keyof Settings]
      : undefined;
    return options?.includes(value);
  });
  return Object.assign(settings, Object.fromEntries(found));
}
