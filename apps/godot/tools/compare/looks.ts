// Looks, saves, collections, fish, food, camps' codes and details, privacy and text, for tests/looks.gd
import { picker, shared, write } from './write';

const { random, pick } = picker(5);
const JUNK = [null, undefined, 5, 'cat', [], {}, true];

const randomLooks = Array.from(
  { length: 200 },
  (_, seed) => [seed, shared.randomLook(shared.createRandom(seed))] as const,
);
const look = () => shared.randomLook(random);
const old = {
  coat: 'ginger',
  pattern: 'tabby',
  mark: 'cinnamon',
  eyes: 'leaf',
  nose: 'pink',
  cheeks: 'whiskers',
  neck: 'scarf',
  neckColor: 'chalk',
  neckPattern: 'plain',
};
const ownColor = () =>
  `#${Math.floor(random() * 0x1000000)
    .toString(16)
    .padStart(6, '0')}`;
/** With something missing, or something wrong in it. */
const broken = () => {
  const one: any = look();
  const part = pick(Object.keys(one));
  if (random() < 0.5) delete one[part];
  else one[part] = pick([...JUNK, 'whiskers', 'chalk', 'none', '#ff8800', '#FF8800', '#ff880', '#ff8800\n']);
  return one;
};
const parsed = [
  old,
  { ...old, cheeks: 'blush', neckColor: 'cherry' },
  { ...old, floatie: 'sun' },
  ...JUNK,
  ...Array.from({ length: 200 }, broken),
]
  // As it's sent, where what's undefined isn't there at all
  .map((value) => JSON.parse(JSON.stringify(value ?? null)))
  .map((value) => ({
    value,
    look: shared.parseLook(value),
    saved: shared.parseSavedLook(value),
    known: typeof value === 'object' && value && !Array.isArray(value) ? shared.knownLook(value) : null,
  }));

const older = Array.from({ length: 100 }, () => {
  const one = { ...look(), coat: ownColor(), clothesColor: ownColor(), eyes: ownColor() };
  return [one, shared.olderLook(one as ReturnType<typeof look>)];
});

const lyings = [null, ...shared.EMOTES, ...shared.LYING].map((emote) => [
  emote,
  shared.lieDown(emote as any),
  shared.isLying(emote as any),
  shared.isLasting(emote as any),
]);
const catches = Array.from({ length: 300 }, (_, seed) => {
  const caught = shared.pickCatch(shared.createRandom(seed));
  return { seed, caught, find: shared.findOf(caught), name: shared.nameOf(caught), edible: shared.isEdible(caught) };
});
const counters = ['aaaaaaaa', 'bbbbbbbb', 'c1c1c1c1'];
const collect = (many: number) => {
  let all = {};
  for (let i = 0; i < many; i++)
    all = shared.addCatch(all, pick(catches).caught, pick(counters), 1000 + Math.floor(random() * 1e6));
  return all;
};
const collections = Array.from({ length: 60 }, () => {
  const [one, other] = [collect(Math.floor(random() * 30)), collect(Math.floor(random() * 30))];
  return { one, other, joined: shared.joinCollections(one, other), same: shared.sameCollection(one, other) };
});
const added = catches.slice(0, 50).map(({ caught }) => {
  const before = collect(5);
  return { before, caught, after: shared.addCatch(before, caught, 'aaaaaaaa', 77) };
});
const collectionsRead = [
  ...JUNK,
  { minnow: 5 },
  { minnow: { counts: { aaaaaaaa: 2 }, smallest: 5, biggest: 6, first: 9 }, whale: 1 },
  { minnow: { counts: { short: 2 }, smallest: 5, biggest: 6, first: 9 } },
  { minnow: { counts: { aaaaaaaa: 0, bbbbbbbb: 1.5, cccccccc: 3 }, smallest: 5, biggest: 6, first: 9 } },
  { tuna: { counts: { aaaaaaaa: 2 }, smallest: 8, biggest: 6, first: 9 } },
  { tuna: { counts: { aaaaaaaa: 2 }, smallest: 8, biggest: 6000, first: 9 } },
].map((value) => [value ?? null, shared.parseCollection(value ?? null)]);

const saves = Array.from({ length: 60 }, () => {
  const kept = Array.from({ length: Math.floor(random() * 9) }, look);
  const base = { name: 'Base', look: look(), kept, catches: collect(3) };
  const change = () => ({
    name: random() < 0.5 ? base.name : pick(['Ada', 'Ben']),
    look: random() < 0.5 ? base.look : look(),
    kept: [...kept.filter(() => random() < 0.8), ...Array.from({ length: Math.floor(random() * 5) }, look)].slice(
      0,
      12,
    ),
    catches: shared.joinCollections(base.catches, collect(3)),
  });
  const [mine, theirs] = [change(), change()];
  return {
    base,
    mine,
    theirs,
    same: shared.sameSave(mine, theirs),
    kept: shared.joinKept(mine.kept, theirs.kept),
    here: shared.mergeSaves(base, mine, theirs, 'mine'),
    there: shared.mergeSaves(base, mine, theirs, 'theirs'),
  };
});
const doubled = look();
const savesRead = [
  ...JUNK,
  { name: '  A\nb ', look: old, kept: [doubled, doubled, old, 7] },
  { name: 'x', look: 5, kept: [] },
  { name: 'x', look: old },
  { name: 'x'.repeat(50), look: old, kept: Array.from({ length: 20 }, look), catches: collect(9) },
].map((value) => [value ?? null, shared.parseSave(value ?? null)]);

const snacks = Array.from({ length: 200 }, () => {
  const snack = {
    food: random() < 0.6 ? pick(shared.FOODS) : pick(catches).caught,
    since: 1000,
    taken: random() < 0.5 ? null : 1000 + random() * 30_000,
  };
  const now = 1000 + random() * 40_000;
  return {
    snack,
    now,
    done: shared.doneness(snack as any, now),
    stage: shared.stageOf(snack as any, now),
    words: shared.describeSnack(snack as any, now),
  };
});

const codes = [
  'bcdfgh',
  'BCD-FGH',
  ' b c d f g h ',
  'ABCDEF',
  'BCDFG',
  'BCDFGHJ',
  '234679',
  'B C-D F-G H',
  'B'.repeat(30),
  'bcdfg1',
  '',
  ...JUNK,
].map((value) => [value ?? null, shared.parseCode(value ?? null)]);
const details = {
  name: ' My  camp ',
  isPublic: true,
  accountsOnly: false,
  voice: true,
  size: 12,
  tags: ['quiet', 'chill'],
  island: 'small',
  seed: 5,
};
const changes = [
  {},
  { name: '' },
  { name: 5 },
  { size: 13 },
  { size: '12' },
  { tags: ['quiet', 'quiet'] },
  { tags: ['nope'] },
  { tags: shared.TAGS },
  { tags: 'chill' },
  { island: 'tiny' },
  { seed: 2 ** 32 },
  { seed: -1 },
  { seed: 1.5 },
  { isPublic: 1 },
  { accountsOnly: 'no' },
  { voice: null },
  { name: 'x'.repeat(40) },
  { accountsOnly: undefined, voice: undefined },
];
const camps = changes.map((change) => {
  const value = { ...details, ...change };
  return [value, shared.parseDetails(value)];
});

const privacy = [
  ...JUNK,
  { seen: 'camp' },
  { seen: 'all', whispers: 'nobody' },
  { friendRequests: false, campInvites: 1, partyInvites: 'friends' },
].map((value) => [value ?? null, shared.parsePrivacyChanges(value ?? null), shared.parsePrivacy(value ?? null)]);

const texts = [
  ' hello  world ',
  'a\tb\nc',
  'zero\u200bwidth',
  '\u202eturned',
  'family 👨‍👩‍👧 here',
  'Blåhaj ü 漢字',
  '\u00a0nbsp\u00a0',
  'soft\u00adhyphen',
  '\ufeffbom',
  'x\u2028y',
  'a'.repeat(30),
  '👍'.repeat(30),
  'cut here   and more',
  '\u3000wide\u3000',
  'bell\u0007!',
  '',
].flatMap((text) => [5, 9, 20, 160].map((length) => [text, length, shared.cleanText(text, length)]));

const aims = Array.from({ length: 80 }, () => {
  const at = () => ({ x: (random() - 0.5) * 14, y: random() * 3, z: (random() - 0.5) * 14 });
  const [from, to] = [at(), at()];
  return { from, to, aim: shared.aimAt(from, to) };
});
const flights = aims.flatMap(({ from, to, aim }) =>
  aim
    ? [0.1, 0.5, 1.3].map((since) => ({
        from,
        velocity: aim,
        since,
        to,
        at: shared.flightAt({ from, velocity: aim }, since),
        may: shared.mayHit({ from, velocity: aim }, since, to),
        can: shared.canThrow({ from, velocity: aim }, { ...from, y: from.y - 0.95 + since }),
      }))
    : [],
);

await write('looks', {
  randomLooks,
  parsed,
  older,
  lyings,
  catches,
  collections,
  added,
  collectionsRead,
  saves,
  savesRead,
  snacks,
  codes,
  camps,
  privacy,
  texts,
  aims,
  flights,
  constants: {
    LOOKS_VERSION: shared.LOOKS_VERSION,
    COAT_COLORS: shared.COAT_COLORS,
    EYE_COLORS: shared.EYE_COLORS,
    NOSE_COLORS: shared.NOSE_COLORS,
    BLUSH_COLORS: shared.BLUSH_COLORS,
    CLOTH_COLORS: shared.CLOTH_COLORS,
    EMOTES: shared.EMOTES,
    EMOTE_SECONDS: shared.EMOTE_SECONDS,
    SPECIES_COATS: shared.SPECIES_COATS,
    HAT_COLORS: shared.HAT_COLORS,
    GLASSES_COLORS: shared.GLASSES_COLORS,
    FACE_COLORS: shared.FACE_COLORS,
    CLOTHES_COLORS: shared.CLOTHES_COLORS,
    BACK_COLORS: shared.BACK_COLORS,
    CATCH_INFO: Object.fromEntries(
      Object.entries(shared.CATCH_INFO).map(([kind, info]) => [kind, { rare: false, ...info }]),
    ),
    FINDS: shared.FINDS,
    TABLES: shared.TABLES,
    TABLE: shared.TABLE,
    EVERYONES_CAMP: shared.EVERYONES_CAMP,
    LIMITS: shared.LIMITS,
    REASONS: shared.REASONS,
    BAN_HOURS: shared.BAN_HOURS,
    MEASURES: shared.MEASURES,
    GAME_NAMES: shared.GAME_NAMES,
    DANCE_MOVES: shared.DANCE_MOVES,
    CHATS: shared.CHATS,
    HOLIDAYS: Object.fromEntries(shared.SEASONS.map((season) => [season, shared.natureOf(season)])),
  },
});
