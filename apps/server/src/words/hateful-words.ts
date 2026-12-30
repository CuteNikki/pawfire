/**
 * The few words that nobody can write in Pawfire. Change the lists here, and run `bun test apps/server/src/words` after that.
 *
 * What belongs in here: hate words against groups of people, in English and German, that nobody needs for anything else, and the two
 * salutes of the Nazis.
 * What doesn't: ordinary swearing, words that are only rude, and words that are something harmless as well, also in another language.
 * If in doubt, leave it out, as a wrong one costs someone an hour. That's why some are missing:
 * - names: "dyke", "Mongo", "wigger"
 * - harmless in another language: "retard" (being late in French), "fagot" (firewood in French), "transe" (trance in French), "faget" (the
 *   subject in Danish), "kaffer" (coffees in Norwegian), "spasti" (rescuing in Croatian), "paki" (parcels in Polish)
 * - something else: "coon" (short for raccoon), "spic" (spic and span), "redskin" (a team), "kaffir" (a lime)
 * - ordinary words: "homo", "schwul", "behindert"
 *
 * Everything is in small letters, without accents. Capitals, longer letters (niiigger), digits and signs for letters (n1gg3r),
 * accents, lookalikes from other alphabets and spaces between the letters are found by themselves, see word-filter.ts.
 * A star at the end stands for more letters. With one at both ends, the word also counts in the middle of a longer one. With a space, it's
 * two words after each other, also with a hyphen in between, or for more than one of them ("rag heads").
 */

/** These only ever mean hate. Nobody gets the line, and whoever wrote it can't write for an hour. */
export const HATEFUL = [
  // Against Black people
  '*nigger*',
  '*nigga*',
  'niggr*',
  'nigguh*',
  'niggur',
  'niggurs',
  'nigguz',
  'niglet*',
  'nignog*',
  'nig nog',
  'jigaboo*',
  'zigaboo*',
  'jiggerboo*',
  'spearchucker*',
  'shitskin*',
  'niigr',
  'buschneger*',
  'negersau*',
  'ниггер*',
  'нигга*',
  // Against Jewish people
  'judensau*',
  'judenschwein*',
  'saujude*',
  'judenpack*',
  'judenfotze*',
  'judenhure*',
  'dreckjude*',
  // Against gay people
  '*schwuchtel*',
  // Against trans people
  'shemale*',
  // Against Asian people
  'slanteye*',
  'reisfresser*',
  // Against Turkish and Arab people, and Muslims
  'sandnigger*',
  'dunecoon*',
  'raghead*',
  'towelhead*',
  'cameljockey*',
  'kummelturk*',
  'kuemmeltuerk*',
  // Against Roma
  'zigeunerpack*',
  // Nazi salutes, only as whole words
  'heil hitler',
  'heilhitler',
  'hail hitler',
  'hailhitler',
  'sieg heil',
  'siegheil',
];

/**
 * These are hate words too, but some have another meaning, and others are said without thinking. The line is only not sent. It's the
 * same for everything that may be a coincidence: a word from above in the middle of a longer one, with one letter too many, with spaces
 * between its letters, or with stars for some of them (n*gger).
 */
export const DOUBTFUL = [
  'niga',
  'nigas',
  'nigaz',
  'nigerr',
  // Close to Niger, and a nickname
  'niiger',
  // With a q, one key from a French word
  'nigur',
  'niggs',
  // An l for an i, which no other word has there. Elsewhere, an l is always one.
  'nlgger*',
  'nlgga*',
  // Close to Swedish and Danish words
  'nygger*',
  'nygga*',
  // Older people and other languages also said it without hate
  'neger',
  'negers',
  'negern',
  'negerin',
  'negerinnen',
  // Also a short form of the name Enrique, and "likes" with a slip of a finger
  'kike',
  'kikes',
  // Also food, and close to an instrument
  '*faggot*',
  'fagget',
  'faggets',
  'faggit',
  'faggits',
  'fagit',
  'fagits',
  'fagz',
  'battyboy*',
  'battyboi*',
  'fudgepacker*',
  'kampflesbe*',
  // Also a part of a car
  'tranny',
  'trannys',
  'trannies',
  'trannie',
  'retarded',
  'spast',
  'spasten',
  'spastis',
  // Against others. Some are also something sticky, a crack, a zipper, slime, a towel, how
  // eyes look, or people who like beans or are good with camels.
  'gook',
  // One key from "books" and "setback"
  'gooks',
  'wetback*',
  'camel jockey',
  'camel jockies',
  'rag head',
  'towel head',
  'slant eye',
  'slant eyed',
  'zipper head',
  'dune coon',
  'schlitzauge*',
  'chink',
  'chinks',
  'chinky',
  'chingchong*',
  'zipperhead*',
  'mudslime*',
  'gyppo*',
  'pikey',
  'pikeys',
  'spics',
  'beaner',
  'beaners',
  'kanake',
  'kanaken',
  'kameltreiber*',
  'ziegenficker*',
  'kanacke',
  'kanacken',
  'kanackenpack*',
  'kaffern',
  'scheissschwarze*',
  'drecksschwarze*',
  'untermensch*',
  'junglebunny',
  'junglebunnies',
  'porchmonkey*',
  'sandmonkey*',
  'negress',
  'nigress*',
  'pickaninny',
  'pickaninnies',
  'golliwog*',
  'whigger',
  'whiggers',
  'wigga',
  'wiggas',
  'reggin',
  'reggins',
  'pajeet*',
  'currymuncher*',
  'hooknose*',
  'chinaman',
  'chinamen',
  'itaker',
];

/** These also count in two parts, such as "nig ger", as nobody writes such parts for anything else. */
export const IN_PARTS = ['nigger', 'niggers', 'nigga', 'niggas', 'chingchong'];

/**
 * Groups of people that nobody means well after one of the German words in `INSULTS`. That costs an hour, whether it's one word or two:
 * "Scheißtürke", "scheiß Türken". It has to be the whole word, so "scheiß Türkei-Urlaub" and "scheiß Ausländer-Hetze" are fine.
 * Not in here: those that are also a country or a team ("Polen", "Russen"), "Schwarze" ("scheiß schwarze Nacht") and "Inder" ("in der"
 * without the space).
 */
export const INSULTS = ['scheis', 'drecks'];
/** After these, it's only not sent, as there are also horses that are called Araber, and "Scheiße" can be a sentence of its own. */
export const DOUBTFUL_INSULTS = ['scheise', 'dreckige', 'dreckiger', 'dreckigen'];
export const INSULTED = [
  'neger',
  'jude',
  'judin',
  'juedin',
  'turke',
  'turkin',
  'tuerke',
  'tuerkin',
  'araber',
  'moslem',
  'muslim',
  'kanake',
  'kanacke',
  'asiate',
  'asiatin',
  'polacke',
  'zigeuner',
  'auslander',
  'auslaender',
];

/** Words that look like one from above and are none. A star stands for more letters here, too. */
export const HARMLESS = [
  // English
  'snigger*',
  // Niagara with a slip of a finger
  'niqgara*',
  'niggard*',
  'faggoting',
  // Italian: little bundles
  'faggotto',
  'faggottino',
  'faggottini',
  // A surname
  'pennigger*',
  // German: honey smells and honey gardens, "less" and others with a letter too many, and someone who joked
  '*honigge*',
  '*honigga*',
  '*koenigge*',
  '*konigge*',
  '*koenigga*',
  '*konigga*',
  'wenigge*',
  'spasst',
  'spassten',
  // Dutch: to ignore. Swedish: nice. Danish and Norwegian: to look. Indonesian: to leave.
  'negeer',
  'snigga',
  'kikke',
  'kikkes',
  'meniggal*',
  // A surname
  'neggers',
];

/** These can be what someone is called, also with a number, and their camp "...'s camp", though nobody can write them. */
export const NAMES = ['kike'];
