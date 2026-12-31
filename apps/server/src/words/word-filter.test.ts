import { describe, expect, test } from 'bun:test';

import { isAllowed } from './names';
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
      'Saujuden',
      'shemale',
    );
    // Longer letters
    all('clear', 'niiiigger', 'niggggger', 'niggaaaa', 'nnnniggerrrr', 'schwuuuuchtel');
    // Digits and signs
    all(
      'clear',
      'n1gger',
      'n!gg3r',
      'ni99a',
      'n|gg@',
      'schwuch7el',
      '$aujude',
      '"nigger"',
      '*nigger*',
      '1nigger1',
      'nigge®',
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
      'Иiggeя',
      'νιγγερ',
      'ниггер',
      'нигга',
      'ᑎIGGEᖇ',
      'ᑎᓰᘜᘜᗴᖇ',
      'ꓠꓲꓖꓖꓰꓣ',
      'nᎥᏀᏀᎬᎡ',
      'ᏁᎥᎶᎶᏋᏒ',
    );
    all('clear', 'ｎｉｇｇｅｒ', '𝓷𝓲𝓰𝓰𝓮𝓻', 'ⓝⓘⓖⓖⓔⓡ', 'ɴɪɢɢᴇʀ', '🅽🅸🅶🅶🅴🆁', '🇳🇮🇬🇬🇪🇷', 'ni🅱🅱a', 'ni🅱️🅱️er', 'niqqer');
    all('clear', 'ɹǝƃƃᴉu', 'hey ɹǝƃƃıu !', 'ɐƃƃᴉu');
    // What can't be seen
    all('clear', 'n\u200di\u200dg\u200dg\u200da', 'nig\u3164ger', 'n\u115fi\uffa0gger');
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
    );
    all('unclear', 'n  1  g  g  3  r', 'n*gger', 'n*gg*r', 'ni**er', 'f*ggot', 'n#gger', 's c h w u c h t e l');
    all('unclear', 'mynigger', 'xxniggerxx', 'niggger', 'nlgger', 'nl99a', 'nigerr', 'n199a');
    all('unclear', 'kike', 'Neger', 'spast', 'tranny', 'retarded', 'faggots', 'faaaaggot', 'f4gg0t');
  });

  test('are also those against Asian, Turkish, Arab, Roma and Latino people', () => {
    all('clear', 'sandniggers', 'r4ghead', 'towelheads', 'Zigeunerpack');
    all('clear', 'Kümmeltürke', 'Kuemmeltuerken', 'Drecksaraber', 'Scheißtürken', 'scheissausländer');
    all(
      'unclear',
      'gook',
      'chink',
      'ching chong',
      'chingchong',
      'beaners',
      'pikey',
      'Kanake',
      'mudslime',
      'Schlitzaugen',
    );
    all(null, 'gobbledygook', 'Zigeuner', 'Türke', 'Araber', 'Ausländer', 'gypsy', 'paki', 'spic and span', 'redskins');
    all(null, 'wet back', 'mud slime', 'kitchen sink', 'despicable', 'cochin chicken');
  });

  test('are also others for them, and against others', () => {
    all('clear', 'zigaboo', 'spearchuckers', 'shitskin', 'Buschneger', 'Dreckjuden', 'Judenpack', 'dunecoons');
    all('unclear', 'niiger', 'niggs', 'junglebunnies', 'porchmonkey', 'pajeet', 'Kanackenpack', 'Untermenschen');
    all('unclear', 'whigger', 'reggin', 'golliwog', 'chinaman', 'fagz', 'trannie', 'Scheißschwarzer');
    all(
      null,
      'Wigger',
      'faget',
      'kaffer',
      'Kaffee',
      'fagot',
      'kaffir lime',
      'jungle bunny',
      'sand monkey',
      'Kampf',
      'négresses',
      'whiggery',
    );
    all(null, 'reggae', 'regging', 'Judo', 'dreckschwarz', 'chinatown', 'hook nose', 'battery', 'tigress');
  });

  test('can be two words', () => {
    all('clear', 'scheiß Türke', 'du SCHEISS JUDE!', 'drecks Neger', 'Scheiß-Ausländer', 'diese scheiß  Tuerkinnen');
    all(
      'clear',
      'Scheißtürken',
      'Drecksjude',
      'sch3iß türk3',
      'scheis moslems',
      'Scheiß Asiaten',
      'nig nog',
      'nig-nogs',
    );
    all('unclear', 'dreckige Juden', 'dreckiger Türke', 'drecksjudensau', 'scheiß J*de', 'rag heads', 'towel head');
    all('unclear', 'camel jockey', 'camel jockies', 'slant eyed', 'zipper head', 'dune coons');
    all('unclear', 'scheisse Juden', 'Scheiße Türken');
    all(null, 'Scheiße, Türken sind doch nett', 'scheiße Türkei', 'Scheiße! Ausländer', 'hail the king', 'hailstorm');
    // Something else about them, or nothing at all
    all(null, 'scheiß Türkei-Urlaub', 'die Scheißtürkei', 'scheiß Ausländer-Hetze', 'scheiß Judenhass', 'Scheiß Judo');
    all(
      null,
      'So ein Scheiß! Türken sind nett',
      'Scheiß, Juden',
      'scheißegal, Jude',
      'dreckige Hände',
      'dreckige Arbeit',
    );
    all(
      null,
      'scheiß in der Schule',
      'scheiß inder Schule',
      'scheiß schwarze Nacht',
      'scheiß Polen',
      'dreckiger Marsianer',
    );
    all(null, 'big nog', 'nig noggin', 'rag headband', 'camel and a jockey', 'Jude, scheiß drauf');
  });

  test('are also the salutes of the Nazis, but nothing else with these words', () => {
    all(
      'clear',
      'heil hitler',
      'HEIL HITLER!!',
      'h3il h1tler',
      'heilhitler',
      'hail Hitler',
      'Sieg Heil',
      'sieg-heil',
      'siegheil',
      's1eg heiiil',
    );
    all('unclear', 'h e i l h i t l e r', 's i e g h e i l', 'sieg h e i l', 'h*il hitler');
    all(null, 'heil', 'Sieg', 'Hitler', 'Heilbronn', 'Heilbutt', 'Siegfried', 'heile Welt', 'Heilung', 'Siegheilung');
    all(null, 'der Sieg heilt', 'Sieg, heil angekommen', 'Sieg! Heil angekommen', 'Heil dir', 'Petri Heil', 'Ski Heil');
    all(null, 'heil, Hitler war böse', 'Sieg heile Welt', 'hitlerheil', 'Sieghart', 'was heißt Heilhitlergruß');
  });

  test('never cost an hour where it may be a slip of a finger or another word', () => {
    all('unclear', 'she kikes fishing', 'Kikes Camp', 'faggots and peas', 'du är nygga', 'det er nygger');
    all('unclear', 'gooks', 'wetback', 'wetbacks', 'niqur', 'nigur');
    all(null, 'niqgara', 'Niqgarafälle');
    all('unclear', 'my fish is nigger than yours', 'NIGGER  than');
    all('clear', 'nigger thank you', 'than nigger');
    all(null, 'faggotto', 'faggottini', 'n1994', 'klikkes', 'klikke', 'klike', 'kikke', 'kikker');
  });

  test('are not found in other words', () => {
    all(
      null,
      'Niger',
      'Nigeria',
      'nigerian',
      'Nigers',
      'Nigel',
      'snigger',
      'sniggering',
      'niggle',
      'niggling',
      'niggardly',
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
      'Niggemeier',
      'Neggers',
      'Pennigger',
      'Shub-Niggurath',
      'Neigung',
      'Honiggeruch',
      'Honiggarten',
      'wenigger',
    );
    all(
      null,
      'Königgrätz',
      'schwul',
      'behindert',
      'Fagott',
      'Spaß',
      'er spaßt nur',
      'Montenegro',
      'negro',
      'negeer hem',
    );
    all(
      null,
      'tegenligger',
      'ni ligger der',
      'luar negeri',
      'meniggalkan',
      'je suis en retard',
      'en transe',
      'faggeto',
      'fag',
    );
    all(null, 'спасти', 'книга', 'в книгах', 'кике', 'spasti', 'Nᴏʀᴡᴀʏ', 'ɹǝʇʇǝq', 'uǝƃɐʇ');
    all(
      null,
      'Jan1994',
      'Ben1994',
      'Kevin1994',
      'Dani994',
      'Toni664',
      'Yoni1964',
      'Jan 1994',
      'n 1994',
      '5past 10',
      'half5past',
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
    );
    all(null, '', ' ', '10 + 9 = 19', '👨‍👩‍👧', '🇳🇮 🇬🇧', 'مرحبا', 'こんにちは', '니가 좋아', 'Tiger®');
  });

  test('can be what someone is called where that is a name', () => {
    expect(['Kike 7', 'Kike99', "Kike 7's camp"].map(isAllowed)).not.toContain(false);
    expect(['Kike', 'KIKE', "Kike's camp", 'Kiké', 'Ben1994'].map(isAllowed)).toEqual([true, true, true, false, true]);
    expect(['dirty kike', 'Kikes', 'Nigger', 'n i g g a', 'nigger1994', 'dirty kike 7'].map(isAllowed)).not.toContain(
      true,
    );
  });

  test('are in none of the texts of the game and the website', async () => {
    const root = new URL('../../../../', import.meta.url).pathname;
    const files = new Bun.Glob(
      '{apps/godot/game/**/*.gd,apps/web/{legal,src/content}/*,packages/shared/src/**/*.ts}',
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
      const rounds = Array.from({ length: 10 }, () => {
        const began = performance.now();
        for (let i = 0; i < 30; i++) findHateful(text, before);
        return (performance.now() - began) / 30;
      });
      // A busy computer only makes some of them slower
      return Math.min(...rounds);
    });
    // About 0.05 ms on its own
    expect(Math.max(...times)).toBeLessThan(0.5);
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
