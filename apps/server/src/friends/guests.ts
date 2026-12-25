const PREFIX = 'guest-';

/**
 * What guests go by where others go by their account. Only the server and their browser know its id, so nobody else can act
 * as them.
 */
export const guestOf = (browser: string | null) => browser && PREFIX + browser;
export const isGuest = (who: string) => who.startsWith(PREFIX);
