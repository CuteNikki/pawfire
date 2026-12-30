import { DOUBTFUL, HARMLESS, HATEFUL, IN_PARTS } from './hateful-words';

/** `clear` for a hateful word that is one for sure, `unclear` for what may be one, and null for everything else. */
export type Found = 'clear' | 'unclear' | null;

/** What digits and signs stand for. */
const SIGNS: Record<string, string> = {
  '0': 'o',
  '1': 'il',
  '3': 'e',
  '4': 'a',
  '5': 's',
  '6': 'g',
  '7': 't',
  '8': 'b',
  '9': 'g',
  '!': 'il',
  '¡': 'i',
  '|': 'il',
  '@': 'a',
  $: 's',
  '€': 'e',
  '£': 'e',
  '+': 't',
  '®': 'r',
  '©': 'c',
};
/**
 * Letters that look like others, or are other ways to write them, by what they look like. Everything with an accent has lost it before.
 * Most of them are from the list of Unicode: https://www.unicode.org/Public/security/latest/confusables.txt
 */
const LOOKALIKES: Record<string, string> = {
  a: 'ᴀɑꭤɐæαаꭺᗅᗩꓮ𖽀𐊠',
  b: 'ʙƅьβⲃвᏼᗷꕗꓐ𐊂𐊡𐌁',
  c: 'ᴄⲥсςᑕꮯꓚ𐐽𐊢𐌂',
  d: 'ᴅđðԁꮷᑯꭰᗞᗪꓓ',
  e: 'ᴇəǝɛꬲеєҽεⲉⴹꭼꗋᗴᕮꓰ𐊆',
  f: 'ꬵꞙƒʄẝꜰϝᖴꓝ𐊇',
  g: 'qɢɡɠƃᵷᶃƍցԍꮐᏻᘜꓖγ',
  h: 'ʜħһհηⲏнꮋᕼꓧ',
  i: 'ıɪɩɨᴉιⲓіꙇӏւꭵᓰꓲ',
  j: 'ᴊȷϳјյʝꭻᒍꓙ',
  k: 'ᴋκⲕкꮶᛕꓗ',
  l: 'ʟłɩꞁǀιіӏꮮᒪꓡ',
  m: 'ᴍϻⲙмꮇᗰꓟ',
  n: 'ɴŋɲɳոռνηⲛипᑎꓠ',
  o: 'ᴏᴑøοⲟоօᗝꓳ',
  p: 'ᴘþƿρⲣрꮲᑭꓑ',
  r: 'ʀρɹꭇꭈᴦɍⲅгρяꭱꮢᖇꓣꓤ',
  s: 'ꜱƽσѕꮪꮥᔕꕶꓢ',
  t: 'ᴛŧτⲧтꭲꓔ',
  u: 'ᴜꞟꭎꭒʋυսцᑌꓴ',
  y: 'ʏɣᶌỿγⲩуүყꭹꮍꓬ',
  z: 'ᴢⲍꮓꓜ',
};
/** The same for letters that are upside down, which are written from the end to the beginning. */
const UPSIDE_DOWN: Record<string, string> = {
  ɐ: 'a',
  ɔ: 'c',
  p: 'd',
  ǝ: 'e',
  ɟ: 'f',
  ƃ: 'g',
  ᵷ: 'g',
  ɓ: 'g',
  ɥ: 'h',
  ᴉ: 'i',
  ı: 'i',
  ſ: 'j',
  ʞ: 'k',
  ʃ: 'l',
  ɯ: 'm',
  u: 'n',
  d: 'p',
  ɹ: 'r',
  ʇ: 't',
  n: 'u',
  ʎ: 'y',
};
const IS_UPSIDE_DOWN = /[ɐǝɟƃᵷɓɥᴉʞɹʇ]/u;
/** Letters in boxes and circles that aren't taken apart like all others, by where A is. */
const BOXED = [0x1f1e6, 0x1f150, 0x1f170];
/** The B in a box is written for a g. */
const BOXED_B = 0x1f171;
/** Written for a letter that everyone can guess. */
const HIDDEN = '*#';
const GUESSED = 'aeioug';
/** How many letters have to be there at least to guess the others. */
const ENOUGH = 3;
/** As many digits at the end of something are a number, and more anywhere in it. */
const NUMBER = 3;

const A = 'a'.charCodeAt(0);
const MARKS = /\p{M}/gu;
const LETTER = /\p{L}/u;
/** Whole Arabic words in one letter would become very long. Nothing in the lists is written with them. */
const ARABIC_FORMS = /[\ufb50-\ufdff\ufe70-\ufefc]/g;
/** Letters of Korean that can't be seen. */
const FILLERS = /[\u115f\u1160\u3164\uffa0]/g;
const isPlain = (text: string) => !/[^\0-\x7f]/.test(text);

/** A word from the lists. */
interface Wanted {
  letters: string[];
  /** The bit of its last letter. */
  last: number;
  /** Whether it also counts after other letters, and before them. */
  mayBegin: boolean;
  mayGoOn: boolean;
  how: 'clear' | 'unclear' | 'parts';
}

const wantedOf = (how: Wanted['how']) => (entry: string) => {
  const letters = [...entry.replaceAll('*', '')];
  const last = 1 << (letters.length - 1);
  return { letters, last, mayBegin: entry.startsWith('*'), mayGoOn: entry.endsWith('*'), how };
};
const WORDS: Wanted[] = [
  ...HATEFUL.map(wantedOf('clear')),
  ...DOUBTFUL.map(wantedOf('unclear')),
  ...IN_PARTS.map(wantedOf('parts')),
];
const harmless = HARMLESS.map((entry) => ({
  text: entry.replaceAll('*', ''),
  begins: entry.startsWith('*'),
  goesOn: entry.endsWith('*'),
}));

/** At which places in each of the words a character can be, as bits. */
type Places = readonly number[];
const NOWHERE: Places = WORDS.map(() => 0);
const placesOf = (meant: string): Places =>
  WORDS.map(({ letters }) =>
    letters.reduce((bits, letter, place) => (meant.includes(letter) ? bits | (1 << place) : bits), 0),
  );
/** What a letter looks like, which can be more than one. */
const LOOKING = new Map<string, string>();
for (const [letter, others] of Object.entries(LOOKALIKES))
  for (const other of others) LOOKING.set(other, (LOOKING.get(other) ?? '') + letter);
const PLACES = new Map([
  ...[...new Set(WORDS.flatMap(({ letters }) => letters))].map((letter) => [letter, placesOf(letter)] as const),
  ...Object.entries(SIGNS).map(([sign, meant]) => [sign, placesOf(meant)] as const),
  ...[...LOOKING].map(([letter, meant]) => [letter, placesOf(letter + meant)] as const),
  ...[...HIDDEN].map((sign) => [sign, placesOf(GUESSED)] as const),
]);
const PLACES_OF_BOXED_B = placesOf('bg');

/** Someone's text, one character after the other. */
interface Written {
  letters: string[];
  places: Places[];
  /** Whether it's a letter, and no digit or sign that may only be meant as one. */
  isLetter: boolean[];
  /** The number of the word it's in, as far as there are spaces or anything else in between. */
  words: number[];
}

/** The letter in a box or a circle, if it's one. */
function unboxed(char: string) {
  const code = char.codePointAt(0) ?? 0;
  const start = BOXED.find((first) => code >= first && code < first + 26);
  return start === undefined ? null : String.fromCharCode(A + code - start);
}

/** Takes a text apart. Without `signs`, those only separate what's around them. */
function read(text: string, signs: boolean): Written {
  const written: Written = { letters: [], places: [], isLetter: [], words: [] };
  const plain = isPlain(text)
    ? text
    : text.replace(ARABIC_FORMS, 'ء').normalize('NFKD').replace(FILLERS, '').replace(MARKS, '').replaceAll('ß', 'ss');
  let word = 0;
  let wasThere = false;
  const add = (letter: string, isLetter: boolean, places = PLACES.get(letter) ?? NOWHERE) => {
    written.letters.push(letter);
    written.places.push(places);
    written.isLetter.push(isLetter);
    written.words.push(word);
    wasThere = true;
  };
  for (const char of plain.toLowerCase()) {
    const box = char.length > 1 ? unboxed(char) : null;
    if ((char >= 'a' && char <= 'z') || (char > '\x7f' && LETTER.test(char))) add(char, true);
    else if (box) add(box, true, char.codePointAt(0) === BOXED_B ? PLACES_OF_BOXED_B : undefined);
    else if ((char >= '0' && char <= '9') || (signs && (char in SIGNS || HIDDEN.includes(char)))) add(char, false);
    // The joiner between emojis can't be seen
    else if (char !== '\u200d' && wasThere) {
      word++;
      wasThere = false;
    }
  }
  return written;
}

/**
 * Which of the words may be there, wherever they begin. That's nearly always none, and takes as long for every text. Each letter can be
 * there more than once, and all the places in a word where it may be by now are followed at the same time.
 */
function mayHave({ places }: Written) {
  const reached = WORDS.map(() => 0);
  const found = new Set<number>();
  for (const here of places) {
    if (here === NOWHERE) {
      reached.fill(0);
      continue;
    }
    for (let i = 0; i < WORDS.length; i++) {
      const before = reached[i] as number;
      const now = ((before << 1) | 1 | before) & (here[i] as number);
      reached[i] = now;
      if (now & (WORDS[i] as Wanted).last) found.add(i);
    }
  }
  return [...found].map((i) => ({ i, wanted: WORDS[i] as Wanted }));
}

/** Where the word with that number ends if it begins at a character, or -1. */
function endOf({ places }: Written, i: number, from: number, isEnd: (at: number) => boolean) {
  const { last } = WORDS[i] as Wanted;
  let reached = 1;
  for (let at = from; at < places.length; at++) {
    reached = (at === from ? 1 : (reached << 1) | reached) & ((places[at] as Places)[i] as number);
    if (!reached) return -1;
    if (reached & last && isEnd(at)) return at;
  }
  return -1;
}

/** Where a word may begin, but not at the second of the same letters. */
function* beginnings({ places, words }: Written, i: number) {
  const mayBeAt = (at: number) => (places[at]?.[i] ?? 0) & 1;
  for (let at = 0; at < places.length; at++)
    if (mayBeAt(at) && !(words[at - 1] === words[at] && mayBeAt(at - 1))) yield at;
}

function isHarmless({ letters, isLetter, words }: Written, at: number) {
  const isIn = (one: number) => words[one] === words[at] && isLetter[one];
  let from = at;
  while (isIn(from - 1)) from--;
  let to = at;
  while (isIn(to)) to++;
  const word = letters.slice(from, to).join('');
  return harmless.some(({ text, begins, goesOn }) => {
    if (begins) return goesOn ? word.includes(text) : word.endsWith(text);
    return goesOn ? word.startsWith(text) : word === text;
  });
}

const isDigit = (char: string) => char >= '0' && char <= '9';

/** Whether what looks like a word is a number for the most part, such as the year in Jan1994, which could be "nigga". */
function isNumber({ letters, words }: Written, from: number, end: number) {
  let longest = 0;
  let run = 0;
  for (let at = from; at <= end; at++) {
    const goesOn = words[at] === words[at - 1] ? run : 0;
    run = isDigit(letters[at] as string) ? goesOn + 1 : 0;
    longest = Math.max(longest, run);
  }
  return run >= NUMBER || longest > NUMBER;
}

/** Whether the next word is "than". Then it's probably "bigger" with a slip of a finger, as those keys are next to each other. */
function isCompared({ letters, words }: Written, end: number) {
  const next = words.indexOf((words[end] as number) + 1, end);
  return next >= 0 && letters.slice(next, words.lastIndexOf(words[next] as number) + 1).join('') === 'than';
}

type Candidates = ReturnType<typeof mayHave>;

/** Looks through whole words, and what's in them. */
function inWords(written: Written, candidates: Candidates): Found {
  const { letters, isLetter, words } = written;
  const isTogether = (one: number, next: number) => words[one] === words[next] && isLetter[one] && isLetter[next];
  let found: Found = null;
  for (const { i, wanted } of candidates) {
    if (wanted.how === 'parts') continue;
    for (const at of beginnings(written, i)) {
      const isInside = isTogether(at - 1, at);
      if (isInside && !wanted.mayBegin) continue;
      // Rather "5past" than a word
      if (wanted.how === 'unclear' && isDigit(letters[at] as string)) continue;
      const isEnd = (one: number) => words[one] === words[at] && (wanted.mayGoOn || !isTogether(one, one + 1));
      const end = endOf(written, i, at, isEnd);
      if (end < 0 || isHarmless(written, at)) continue;
      const size = end + 1 - at;
      const guessed = letters.slice(at, end + 1).filter((letter) => HIDDEN.includes(letter)).length;
      if (guessed && size - guessed < ENOUGH) continue;
      if (isNumber(written, at, end)) continue;
      // One letter too many may be another word, such as a name, but not two
      const isExact = !isInside && !guessed && size !== wanted.letters.length + 1;
      const hasLetters = isLetter.slice(at, end + 1).filter(Boolean).length * 2 >= size;
      if (wanted.how === 'clear' && isExact && hasLetters && !isCompared(written, end)) return 'clear';
      found = 'unclear';
    }
  }
  return found;
}

/**
 * Looks for words that were taken apart, such as "n i g g e r". They have to begin and end where something someone wrote does, and
 * mostly be single letters, as two ordinary words after each other can look like one as well. `since` is where the new part begins, which
 * has to be in it.
 */
function inPieces(written: Written, candidates: Candidates, since: number) {
  const { words } = written;
  for (const { i, wanted } of candidates) {
    if (wanted.how === 'unclear') continue;
    for (const at of beginnings(written, i)) {
      if (words[at] === words[at - 1]) continue;
      const isEnd = (end: number) => {
        if (end < since || words[end] === words[end + 1]) return false;
        const pieces = (words[end] as number) - (words[at] as number) + 1;
        return pieces > 1 && !isNumber(written, at, end) && (wanted.how === 'parts' || pieces * 2 >= end + 1 - at);
      };
      if (endOf(written, i, at, isEnd) >= 0) return true;
    }
  }
  return false;
}

/** What a text says that was turned upside down. */
const turn = (text: string) =>
  [...text.toLowerCase()]
    .reverse()
    .map((char) => UPSIDE_DOWN[char] ?? char)
    .join('');

/** Looks for hateful words in what someone wrote. `before` is what they wrote right before that, as a word can go on from there. */
export function findHateful(text: string, before = ''): Found {
  const written = read(text, true);
  const candidates = mayHave(written);
  if (candidates.length) {
    const found = inWords(written, candidates);
    if (found) return found;
    if (inPieces(written, candidates, 0)) return 'unclear';
  }
  // Once more without the signs, which may only be between the letters
  const all = read(before ? `${before} ${text}` : text, false);
  const since = before ? read(before, false).letters.length : 0;
  if (inPieces(all, mayHave(all), since)) return 'unclear';
  return IS_UPSIDE_DOWN.test(text) ? findHateful(turn(text)) : null;
}
