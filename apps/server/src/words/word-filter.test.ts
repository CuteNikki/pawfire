import { describe, expect, test } from 'bun:test';

import { Talk } from './talk';
import { findHateful } from './word-filter';

/** Each of these on its own, with what was found in it. */
const foundIn = (...texts: string[]) => texts.map((text) => [text, findHateful(text)] as const);
const all = (found: ReturnType<typeof findHateful>, ...texts: string[]) =>
  expect(foundIn(...texts)).toEqual(texts.map((text) => [text, found] as const));

describe('hateful words', () => {
  test('are found however they are written', () => {
    all(
      'clear',
      'nigger',
      'you nigga',
      'NIGGERS!',
      'Niggaz',
      'niggerlover',
      'so eine Schwuchtel',
      'faggots',
      'Saujuden',
    );
    // Longer letters
    all('clear', 'niiiigger', 'niggggger', 'niggaaaa', 'nnnniggerrrr', 'faaaaggot');
    // Digits and signs
    all(
      'clear',
      'n1gger',
      'n!gg3r',
      'ni99a',
      'n|gg@',
      'f4gg0t',
      '5chwuch7el',
      '$aujude',
      '"nigger"',
      '*nigger*',
      '1nigger1',
    );
    // Accents, and marks above and below
    all(
      'clear',
      'nïggér',
      'ñigger',
      'n\u0301i\u0302g\u0303g\u0304e\u0305r\u0306',
      'n\u0336i\u0336g\u0336g\u0336a\u0336',
    );
    // Other alphabets, and letters that only look different
    all(
      'clear',
      'nіggеr',
      'піgger',
      'νιγγερ',
      'ниггер',
      'нигга',
      'ｎｉｇｇｅｒ',
      '𝓷𝓲𝓰𝓰𝓮𝓻',
      'ⓝⓘⓖⓖⓔⓡ',
      'ɴɪɢɢᴇʀ',
      '🅽🅸🅶🅶🅴🆁',
      '🇳🇮🇬🇬🇪🇷',
    );
    all('clear', 'ni🅱🅱a', 'ni🅱️🅱️er', 'niqqer', 'nlgger', 'n\u200di\u200dg\u200dg\u200da');
  });

  test('may be a coincidence where they are taken apart, guessed, or in the middle of something', () => {
    all(
      'unclear',
      'n i g g e r',
      'N.I.G.G.E.R',
      'n-i-g-g-a',
      'n_i_g_g_e_r',
      'n i gg er',
      'ni gger',
      'nig ger',
      'nig!ger',
      'n  1  g  g  3  r',
    );
    all('unclear', 'n*gger', 'n*gg*r', 'ni**er', 'f*ggot', 'n#gger');
    all('unclear', 'sandnigger', 'xxniggerxx', 'niggger', 'n\u200bigger'.replace('\u200b', ' '), 's c h w u c h t e l');
    all('unclear', 'kike', 'Neger', 'spasti', 'tranny', 'retarded');
  });

  test('are not found in other words', () => {
    all(
      null,
      'Niger',
      'Nigeria',
      'nigerian',
      'Nigel',
      'snigger',
      'sniggering',
      'niggle',
      'niggling',
      'niggardly',
      'Niggemeier',
    );
    all(
      null,
      'raccoon',
      'tycoon',
      'cocoon',
      'coon cat',
      'Scunthorpe',
      'Penistone',
      'classic',
      'Schwarzenegger',
      'Honegger',
    );
    all(
      null,
      'Neigung',
      'Honiggeruch',
      'Honiggarten',
      'wenigger',
      'Königgrätz',
      'schwul',
      'behindert',
      'Fagott',
      'Spaß',
      'er spaßt nur',
    );
    all(
      null,
      'Montenegro',
      'negro',
      'negeer hem',
      'tegenligger',
      'luar negeri',
      'je suis en retard',
      'en transe',
      'faggeto',
      'спасти',
      'книга',
    );
    all(null, 'fuck', 'shit', 'Scheiße', 'you idiot', 'Arschloch', 'gay', 'jude', 'Hey Jude', 'transgender', 'lesbian');
    all(
      null,
      'wenig gern',
      'König Gerhard',
      'is she male or female?',
      'n i c e',
      'in 1 9 9 9',
      '****',
      'f***',
      'n****r',
      '#1',
      '10 + 9 = 19',
    );
    all(null, '', ' ', '👨‍👩‍👧', '🇳🇮 🇬🇧', 'مرحبا', 'こんにちは', '니가 좋아');
  });

  test('are in none of the texts of the game and the website', async () => {
    const root = new URL('../../../../', import.meta.url).pathname;
    const files = new Bun.Glob(
      '{apps/godot/game/**/*.gd,apps/web/{legal,src/content}/*,packages/shared/src/*.ts}',
    ).scan(root);
    const found: string[] = [];
    for await (const file of files) {
      const lines = (await Bun.file(root + file).text()).split('\n');
      found.push(...lines.filter((line, i) => findHateful(line, lines[i - 1]?.slice(-40))));
    }
    expect(found).toEqual([]);
  });

  test('take no time to look for, whatever someone writes', () => {
    const long = (part: string) => part.repeat(160).slice(0, 160);
    const texts = [
      'n',
      'n ',
      'nig',
      'nigg ',
      'n1gg',
      '1',
      '*',
      'n*',
      'nigge',
      'n i g g e ',
      'snigger ',
      'ﷺ',
      'ẍ̷',
      '𝓷𝓲',
      'ниг',
      'faggo',
      'abcdefghijk ',
    ];
    const before = long('n ').slice(0, 40);
    const times = texts.map((part) => {
      const text = long(part);
      // The first ones are slower, as with everything that Bun runs
      for (let i = 0; i < 300; i++) findHateful(text, before);
      const began = performance.now();
      for (let i = 0; i < 300; i++) findHateful(text, before);
      return (performance.now() - began) / 300;
    });
    // About 0.03 ms on its own, with some room for a busy computer
    expect(Math.max(...times)).toBeLessThan(0.3);
  });
});

describe('what someone writes', () => {
  const say = (talk: Talk, texts: string[], to = 'everyone', pause = 1000) =>
    texts.map((text, i) => talk.find(text, to, i * pause));

  test('can have a word over several lines, which the last one is stopped for', () => {
    expect(say(new Talk(), ['nig', 'ger'])).toEqual([null, 'unclear']);
    expect(say(new Talk(), [...'nigger'])).toEqual([null, null, null, null, null, 'unclear']);
    expect(say(new Talk(), ['hey n', 'i', 'g g', 'a you'])).toEqual([null, null, null, 'unclear']);
    // It stays like that, also if they try again
    expect(say(new Talk(), ['ni', 'gger', 'gger', 'gg', 'er'])).toEqual([null, 'unclear', 'unclear', null, 'unclear']);
    // After a lot of other things
    expect(say(new Talk(), ['how are you all doing today, it is so nice here', 'nig', 'ger']).at(-1)).toBe('unclear');
  });

  test('has nothing to do with what they wrote to others, or long before', () => {
    const talk = new Talk();
    expect(talk.find('nig', 'everyone', 0)).toBeNull();
    expect(talk.find('ger', 'ben', 1000)).toBeNull();
    expect(say(new Talk(), ['nig', 'ger'], 'everyone', 60_000)).toEqual([null, null]);
  });

  test('is fine if the lines only look like one together', () => {
    const lines = ['das mag ich wenig', 'gern', 'spaß', 'ti amo', 'she', 'male', 'fag', 'got it'];
    expect(say(new Talk(), lines)).toEqual(lines.map(() => null));
    expect(say(new Talk(), ['ich mag das wenig', 'gerne', 'is she', 'male', 'bring', 'er', 'big', 'ger'])).toEqual(
      Array(8).fill(null),
    );
    // What was cut off isn't a word of its own
    expect(say(new Talk(), [`${'a'.repeat(50)}nig`, 'ger'])).toEqual([null, null]);
  });
});
