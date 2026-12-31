import { CATCH_INFO, type Catch, type CatchKind } from './fish';

/** Everything there is to collect, as it's listed. Each kind of shoe counts for itself. */
export const FINDS = [
  'minnow',
  'perch',
  'mackerel',
  'clownfish',
  'pufferfish',
  'starfish',
  'tuna',
  'goldfish',
  'oldBoot',
  'rainBoot',
  'sneaker',
  'blahaj',
] as const;
export type Find = (typeof FINDS)[number];

/** In the order of their styles. */
export const SHOES = ['oldBoot', 'rainBoot', 'sneaker'] as const;
const SHOE_NAMES: Record<(typeof SHOES)[number], string> = {
  oldBoot: 'Old boot',
  rainBoot: 'Rain boot',
  sneaker: 'Sneaker',
};

/** What someone has caught of one kind. */
export interface Caught {
  /**
   * How many, by counter. Every browser counts for itself and only ever up, so two saves can be brought together any number of
   * times without counting anything twice.
   */
  counts: Record<string, number>;
  /** In centimetres. */
  smallest: number;
  biggest: number;
  /** When the first one was caught, in ms since 1970. */
  first: number;
}
export type Collection = Partial<Record<Find, Caught>>;

/** What a counter is called. */
export const COUNTER_LENGTH = 8;
const COUNTER = new RegExp(`^[a-z0-9]{${COUNTER_LENGTH}}$`);
/** Far more than anyone needs, so that saves stay small. */
const MOST_COUNTERS = 50;
const LARGEST = 1000;

const isShoe = (find: Find | CatchKind): find is (typeof SHOES)[number] => find in SHOE_NAMES;
export const findOf = ({ kind, style }: Catch): Find =>
  kind === 'boot' ? (SHOES[style % SHOES.length] ?? SHOES[0]) : kind;
export const nameOfFind = (find: Find) => (isShoe(find) ? SHOE_NAMES[find] : CATCH_INFO[find].name);
export const nameOf = (caught: Catch) => nameOfFind(findOf(caught));

export const totalOf = ({ counts }: Caught) => Object.values(counts).reduce((sum, count) => sum + count, 0);

/** With one more in it. */
export function addCatch(collection: Collection, caught: Catch, counter: string, now: number): Collection {
  const find = findOf(caught);
  const before = collection[find];
  const { size } = caught;
  return {
    ...collection,
    [find]: {
      counts: { ...before?.counts, [counter]: (before?.counts[counter] ?? 0) + 1 },
      smallest: Math.min(before?.smallest ?? size, size),
      biggest: Math.max(before?.biggest ?? size, size),
      first: before?.first ?? now,
    } satisfies Caught,
  };
}

function joinCaught(one: Caught, other: Caught): Caught {
  const counts = { ...one.counts };
  for (const [counter, count] of Object.entries(other.counts)) counts[counter] = Math.max(counts[counter] ?? 0, count);
  return {
    counts,
    smallest: Math.min(one.smallest, other.smallest),
    biggest: Math.max(one.biggest, other.biggest),
    first: Math.min(one.first, other.first),
  };
}

/** Everything that's in either of them. */
export function joinCollections(one: Collection, other: Collection): Collection {
  const all: Collection = {};
  for (const find of FINDS) {
    const [here, there] = [one[find], other[find]];
    const both = here && there ? joinCaught(here, there) : (here ?? there);
    if (both) all[find] = both;
  }
  return all;
}

function sameCaught(one: Caught | undefined, other: Caught | undefined) {
  if (!one || !other) return one === other;
  const counters = Object.keys(one.counts);
  return (
    one.smallest === other.smallest &&
    one.biggest === other.biggest &&
    one.first === other.first &&
    counters.length === Object.keys(other.counts).length &&
    counters.every((counter) => one.counts[counter] === other.counts[counter])
  );
}
export const sameCollection = (one: Collection, other: Collection) =>
  one === other || FINDS.every((find) => sameCaught(one[find], other[find]));

const isObject = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null;
const isCount = (value: unknown): value is number => Number.isSafeInteger(value) && (value as number) > 0;

function parseCaught(value: unknown): Caught | null {
  if (!isObject(value) || !isObject(value['counts'])) return null;
  const { counts, smallest, biggest, first } = value;
  if (!isCount(smallest) || !isCount(biggest) || !isCount(first) || smallest > biggest || biggest > LARGEST)
    return null;
  const valid = Object.entries(counts as object).filter(
    (entry): entry is [string, number] => COUNTER.test(entry[0]) && isCount(entry[1]),
  );
  if (!valid.length) return null;
  return { counts: Object.fromEntries(valid.slice(0, MOST_COUNTERS)), smallest, biggest, first };
}

/** Leaves out whatever makes no sense. */
export function parseCollection(value: unknown): Collection {
  const collection: Collection = {};
  if (!isObject(value)) return collection;
  for (const find of FINDS) {
    const caught = parseCaught(value[find]);
    if (caught) collection[find] = caught;
  }
  return collection;
}
