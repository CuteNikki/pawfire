import { nameOf } from './collection';
import type { Catch, CatchKind } from './fish';

/** What there is to put on a stick, for everyone and as often as they like. */
export const FOODS = ['marshmallow', 'bread', 'sausage', 'corn', 'mushroom'] as const;
export type Food = (typeof FOODS)[number];

/** Something on a stick. */
export interface Snack {
  /** Or something they caught. */
  food: Food | Catch;
  /** When it went over the fire, and when it was taken off, on the server's clock in ms. */
  since: number;
  taken: number | null;
}

/** What happens to it over a fire, one after the other. */
export const STAGES = ['raw', 'warm', 'golden', 'dark', 'burning'] as const;
export type Stage = (typeof STAGES)[number];
/** When each begins, where 1 is just right. */
export const STAGE_STARTS: Record<Stage, number> = { raw: 0, warm: 0.5, golden: 0.85, dark: 1.4, burning: 1.85 };

/** How many seconds it takes to be just right. */
const SECONDS: Record<Food | 'fish', number> = {
  marshmallow: 9,
  bread: 15,
  sausage: 13,
  corn: 14,
  mushroom: 11,
  fish: 14,
};

const EDIBLE: readonly CatchKind[] = ['minnow', 'perch', 'mackerel', 'tuna'];

/** Nobody eats a boot, or their Blåhaj. */
export const isEdible = ({ kind }: Catch) => EDIBLE.includes(kind);

/** How far it is at a moment, where 1 is just right. Off the fire it stays the way it is. */
export function doneness({ food, since, taken }: Snack, now: number) {
  const seconds = SECONDS[typeof food === 'string' ? food : 'fish'];
  return Math.max(0, (taken ?? now) - since) / 1000 / seconds;
}

export function stageAt(done: number): Stage {
  return STAGES.findLast((stage) => done >= STAGE_STARTS[stage]) ?? 'raw';
}

export const stageOf = (snack: Snack, now: number) => stageAt(doneness(snack, now));

export const isFood = (value: unknown): value is Food => (FOODS as readonly unknown[]).includes(value);

/** How close to the middle of the fire someone has to be to cook on it, in metres. */
export const COOK_REACH = 2;
/** How close someone has to be to light a fire, in metres. */
export const KINDLE_REACH = 3.5;

/** How long someone can take what's offered to them, in ms. */
export const OFFER_TIME = 30_000;

const LOOKS: Record<Stage, string> = { raw: 'raw', warm: 'warm', golden: 'golden', dark: 'dark', burning: 'burnt' };
/** What it is and how it turned out, such as "golden marshmallow". */
export const describeSnack = (snack: Snack, now: number) =>
  `${LOOKS[stageOf(snack, now)]} ${typeof snack.food === 'string' ? snack.food : nameOf(snack.food).toLowerCase()}`;
