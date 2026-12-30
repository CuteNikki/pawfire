/**
 * The few words that nobody can write in Pawfire. Change the lists here, and run `bun test apps/server/src/words` after that.
 *
 * What belongs in here: hate words against groups of people, in English and German, that nobody needs for anything else.
 * What doesn't: ordinary swearing, words that are only rude, and words that are something harmless as well, also in another language.
 * If in doubt, leave it out, as a wrong one costs someone an hour. That's why some are missing: "coon" (short for raccoon), "retard"
 * (French for being late), "transe" (French for trance), "spasti" (Croatian for rescuing), "paki" (parcels in Polish), "spic" (spic and
 * span), "redskin" (a team), "dyke" and "Mongo" (names), "homo", "schwul" and "behindert" (ordinary words).
 *
 * Everything is in small letters, without accents. Capitals, longer letters (niiigger), digits and signs for letters (n1gg3r),
 * accents, lookalikes from other alphabets and spaces between the letters are found by themselves, see word-filter.ts.
 * A star at the end stands for more letters. With one at both ends, the word also counts in the middle of a longer one.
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
  'scheissneger*',
  'drecksneger*',
  'jigaboo*',
  'ниггер*',
  'нигга*',
  // Against Jewish people
  'judensau*',
  'judenschwein*',
  'saujude*',
  'drecksjude*',
  'scheissjude*',
  // Against gay people
  '*schwuchtel*',
  // Against trans people
  'shemale*',
  // Against Asian people
  'gooks',
  'slanteye*',
  'reisfresser*',
  // Against Turkish and Arab people, and Muslims
  'sandnigger*',
  'raghead*',
  'towelhead*',
  'cameljockey*',
  'kummelturk*',
  'kuemmeltuerk*',
  'drecksturk*',
  'dreckstuerk*',
  'scheissturk*',
  'scheisstuerk*',
  'drecksaraber*',
  'scheissaraber*',
  'drecksmoslem*',
  'scheissmoslem*',
  // Against Roma
  'zigeunerpack*',
  'dreckszigeuner*',
  'scheisszigeuner*',
  // Against Latino people
  'wetback*',
  // Against everyone from somewhere else
  'drecksauslander*',
  'drecksauslaender*',
  'scheissauslander*',
  'scheissauslaender*',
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
  // Also a part of a car
  'tranny',
  'trannys',
  'trannies',
  'retarded',
  'spast',
  'spasten',
  'spastis',
  // Against others. Some are also something sticky, a crack, a zipper, slime, people who like beans or lead camels, or how eyes look.
  'gook',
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
  'itaker',
];

/** These also count in two parts, such as "nig ger", as nobody writes such parts for anything else. */
export const IN_PARTS = ['nigger', 'niggers', 'nigga', 'niggas', 'chingchong'];

/** Words that look like one from above and are none. A star stands for more letters here, too. */
export const HARMLESS = [
  // English
  'snigger*',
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

/** These can be what someone is called, and their camp "...'s camp", though nobody can write them. */
export const NAMES = ['kike'];
