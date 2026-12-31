import { expect, test } from 'bun:test';

import {
  BACKS,
  BROWS,
  CHEEKS,
  CLOTH_PATTERNS,
  CLOTHES,
  EYE_SHAPES,
  FACES,
  FIRST_LOOKS,
  fitting,
  GLASSES,
  HATS,
  LASHES,
  LIGHTS,
  lookAt,
  LOOKS_VERSION,
  MOUTHS,
  NECKWEAR,
  olderLook,
  parseLook,
  parseSavedLook,
  PATTERNS,
  randomLook,
  readLooks,
  SPECIES,
  WHISKERS,
  withUnknown,
  type Look,
} from './looks';

test('every random look is a valid one, with a pattern that shows', () => {
  for (let i = 0; i < 200; i++) {
    const look = randomLook();
    expect(parseLook(look)).toEqual(look);
    expect(look.mark).not.toBe(look.coat);
  }
});

test('refuses what is no look, and drops anything extra', () => {
  const look = randomLook();
  expect(parseLook({ ...look, wings: true })).toEqual(look);
  expect(parseLook({ ...look, eyes: undefined })).toBeNull();
  expect(parseLook({ ...look, eyes: 5 })).toBeNull();
  expect(parseLook('cat')).toBeNull();
  expect(parseLook(null)).toBeNull();
});

test('a game from before there were glasses can still join', () => {
  const { glasses, glassesColor, ...look } = randomLook();
  expect([glasses, glassesColor]).not.toContain(undefined);
  expect(parseLook(look)).toEqual({ ...look, glasses: 'none', glassesColor: 'coal' });
  expect(parseSavedLook(look)).toEqual({ ...look, glasses: 'none', glassesColor: 'coal' });
});

test('what a newer game made up only leaves out what is not known yet', () => {
  const look = randomLook();
  const newer = {
    ...look,
    species: 'yak',
    hat: 'sombrero',
    glasses: 'monocle',
    clothes: 'kilt',
    neck: 'tie',
    hatPattern: 'plaid',
  };
  const known = {
    ...look,
    species: 'cat',
    hat: 'none',
    glasses: 'none',
    clothes: 'none',
    neck: 'none',
    hatPattern: 'plain',
  };
  expect(parseLook(newer)).toEqual(known as Look);
  // Or the account would be saved over as if it had nothing in it
  expect(parseSavedLook(newer)).toEqual(known as Look);
});

test('every look in what a server says is one that can be drawn', () => {
  const { glasses, glassesColor, ...before } = { ...randomLook(), hat: 'beanie' };
  expect([glasses, glassesColor]).not.toContain(undefined);
  const said = {
    players: [{ look: before }, { look: { ...before, hat: 'sombrero' } }],
    news: { look: null },
    party: { members: [{ name: 'look', look: {} }] },
  };
  const heard = JSON.parse(JSON.stringify(said), readLooks) as typeof said;
  const whole = { ...before, glasses: 'none', glassesColor: 'coal' };
  expect(heard.players).toEqual([{ look: whole }, { look: { ...whole, hat: 'none' } }]);
  expect(heard.news).toEqual({ look: null });
  expect(parseLook(heard.party.members[0]?.look)).not.toBeNull();
});

test('older servers hear of nothing that they do not know', () => {
  const look: Look = { ...lookAt(FIRST_LOOKS, randomLook()), hat: 'santa', mouth: 'tongue', clothes: 'shirt' };
  expect(olderLook(look)).toBe(look);
  expect(olderLook({ ...look, hat: 'witch' })).toEqual({ ...look, hat: 'none' });
  expect(olderLook({ ...look, hat: 'tiara', mouth: 'fangs' })).toEqual({ ...look, hat: 'none', mouth: 'fang' });
  // What those from before the first new hat know
  const known = {
    eyeShape: ['round', 'almond', 'dreamy', 'button', 'slit', 'sparkly'],
    whiskers: ['none', 'short', 'long', 'curly', 'droopy', 'dots'],
    lashes: ['none', 'short', 'long'],
    brows: ['none', 'dots', 'lines'],
    hat: ['none', 'beanie', 'straw', 'frog', 'mushroom', 'flowers', 'santa'],
    mouth: ['cat', 'smile', 'fang', 'smirk', 'tiny', 'tongue'],
    clothes: ['none', 'shirt', 'sweater', 'raincoat', 'overalls'],
  };
  for (const eyeShape of EYE_SHAPES) expect(known.eyeShape).toContain(olderLook({ ...look, eyeShape }).eyeShape);
  for (const whiskers of WHISKERS) expect(known.whiskers).toContain(olderLook({ ...look, whiskers }).whiskers);
  for (const lashes of LASHES) expect(known.lashes).toContain(olderLook({ ...look, lashes }).lashes);
  for (const brows of BROWS) expect(known.brows).toContain(olderLook({ ...look, brows }).brows);
  for (const hat of HATS) expect(known.hat).toContain(olderLook({ ...look, hat }).hat);
  for (const mouth of MOUTHS) expect(known.mouth).toContain(olderLook({ ...look, mouth }).mouth);
  for (const clothes of CLOTHES) expect(known.clothes).toContain(olderLook({ ...look, clothes }).clothes);
});

/**
 * All there was to pick in version 4, which games that people have know. Whatever is new isn't added here: it goes into `SINCE` along
 * with a higher `LOOKS_VERSION`. Without that, an older game takes it off a character for good when it saves something else about it.
 */
const IN_VERSION_4: Partial<Record<keyof Look, string>> = {
  species: 'cat dog fox bunny bear redPanda raccoon monkey mouse otter deer sheep axolotl',
  pattern: 'plain socks tabby flame patches points mittens mask',
  eyeShape: 'round almond dreamy button slit sparkly shiny tilted droopy tired fierce cartoon tiny heart star swirl',
  lashes: 'none short long winged curled full lower doll',
  brows: 'none dots lines thick bushy arched worried cross raised notched wavy',
  mouth: 'cat smile fang smirk tiny tongue fangs grin underbite blep wobbly pout',
  cheeks: 'none blush rosy freckles hearts lines',
  whiskers: 'none short long curly droopy dots wide wavy bent single bushy moustache walrus',
  neck: 'none collar bandana scarf bow',
  neckPattern: 'plain stripes dots',
  hat: 'none beanie santa straw flowers frog mushroom party crown witch antennae sprout ribbon tiara bucket headphones earmuffs chef',
  glasses: 'none round square hearts stars shades',
  face: 'none sleepmask foxmask eyepatch snorkel plaster blossom bandit',
  clothes: 'none shirt sweater raincoat overalls pinafore hoodie pyjamas vest robe dragon sailor coat',
  back: 'none backpack wings cape',
  light: 'lantern torch',
};
test('whatever is newer than version 4 says so, for older games to leave it on', () => {
  const options: Partial<Record<keyof Look, readonly string[]>> = {
    species: SPECIES,
    pattern: PATTERNS,
    eyeShape: EYE_SHAPES,
    lashes: LASHES,
    brows: BROWS,
    mouth: MOUTHS,
    cheeks: CHEEKS,
    whiskers: WHISKERS,
    neck: NECKWEAR,
    neckPattern: CLOTH_PATTERNS,
    hat: HATS,
    glasses: GLASSES,
    face: FACES,
    clothes: CLOTHES,
    back: BACKS,
    light: LIGHTS,
  };
  const look = randomLook();
  for (const [part, all] of Object.entries(options) as [keyof Look, readonly string[]][]) {
    const known = IN_VERSION_4[part]?.split(' ') ?? [];
    for (const option of all) {
      const seen = lookAt(4, { ...look, [part]: option } as Look)[part];
      expect([part, option, seen === option]).toEqual([part, option, known.includes(option)]);
    }
  }
});

test('any color goes for whatever has one, and what is closest for older servers', () => {
  const look: Look = { ...lookAt(FIRST_LOOKS, randomLook()), hat: 'none' };
  const own: Look = { ...look, coat: '#ff8800', clothesColor: '#101010', otherEye: '#4090c8' };
  expect(parseLook(own)).toEqual(own);
  expect(parseSavedLook(own)).toEqual(own);
  expect(olderLook(own)).toEqual({ ...look, coat: 'ginger', clothesColor: 'coal', otherEye: 'sea' });
  for (const wrong of ['#FF8800', '#f80', 'ff8800', '#ff880011', '#ff880g', 'red', '#ff8800\n'])
    expect(parseLook({ ...look, coat: wrong })?.coat).toBe('snow');
  // Only for those
  expect(parseLook({ ...look, hat: '#ff8800', pattern: '#ff8800' })).toMatchObject({ hat: 'none', pattern: 'plain' });
  // A game that knows none of them changes something else, and all of them stay
  const seen = lookAt(LOOKS_VERSION - 1, own);
  expect(seen).toMatchObject({ coat: 'snow', clothesColor: 'cherry', otherEye: 'ink' });
  expect(withUnknown(LOOKS_VERSION - 1, own, { ...seen, hat: 'frog' })).toEqual({ ...own, hat: 'frog' });
});

test('a look saved before there were hats and clothes stays the same cat', () => {
  const old = {
    coat: 'honey',
    pattern: 'tabby',
    mark: 'cocoa',
    eyes: 'leaf',
    nose: 'pink',
    cheeks: 'blush',
    neck: 'scarf',
    neckColor: 'plum',
    neckPattern: 'dots',
  };
  expect(parseLook(old)).toBeNull();
  expect(parseSavedLook(old)).toMatchObject({
    ...old,
    species: 'cat',
    hat: 'none',
    clothes: 'none',
    floatie: 'plum',
    beans: 'pink',
  });
  expect(parseSavedLook({ ...old, cheeks: 'whiskers' })).toMatchObject({
    cheeks: 'blush',
    whiskers: 'short',
    mouth: 'cat',
  });
  expect(parseSavedLook(old)).toMatchObject({ otherEye: 'leaf', eyeShape: 'round', whiskers: 'none' });
  const now = randomLook();
  expect(parseSavedLook(now)).toEqual(now);
  expect(parseSavedLook(null)).toBeNull();
  expect(parseSavedLook('cat')).toBeNull();
});

test('a game from before there was anything for the face and the back keeps what others picked', () => {
  const worn: Look = {
    ...randomLook(),
    hat: 'chef',
    clothes: 'robe',
    face: 'snorkel',
    faceColor: 'sun',
    back: 'cape',
    backColor: 'plum',
    backPattern: 'dots',
    backMark: 'coal',
  };
  const seen = lookAt(2, worn);
  expect(seen).toMatchObject({ hat: 'none', clothes: 'none', face: 'none', back: 'none' });
  expect(lookAt(LOOKS_VERSION, worn)).toEqual(worn);
  // It only changes the eyes, and says nothing of what it doesn't know
  const { face, faceColor, back, backColor, backPattern, backMark, ...known } = seen;
  expect([face, faceColor, back, backColor, backPattern, backMark]).not.toContain(undefined);
  const sent = parseLook({ ...known, eyes: 'sea' }) as Look;
  expect(withUnknown(2, worn, sent)).toEqual({ ...worn, eyes: 'sea' });
  // What it does take off stays off
  for (const [part, options] of [
    ['face', FACES],
    ['back', BACKS],
  ] as const)
    for (const one of options) expect(parseLook({ ...worn, [part]: one })?.[part]).toBe(one);
});

test('what has no room next to something on the face comes off, whichever was put on first', () => {
  const look: Look = { ...randomLook(), face: 'snorkel', glasses: 'round', hat: 'straw' };
  expect(fitting(look)).toEqual({ ...look, glasses: 'none', hat: 'none' });
  expect(fitting(look, 'glasses')).toEqual({ ...look, face: 'none' });
  expect(fitting(look, 'hat')).toEqual({ ...look, face: 'none' });
  const fine: Look = { ...look, face: 'plaster' };
  expect(fitting(fine)).toEqual(fine);
  expect(fitting({ ...look, face: 'foxmask', hat: 'beanie' })).toMatchObject({ glasses: 'round', hat: 'beanie' });
  for (let i = 0; i < 300; i++) {
    const random = randomLook();
    expect(fitting(random)).toEqual(random);
  }
});
