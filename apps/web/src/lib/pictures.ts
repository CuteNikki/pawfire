/** What a length in `rem` is on a page, for `sizes`: those don't know that everything grows on large screens. */
export const rems = (count: number) => `calc(${count} * clamp(1rem, 0.55rem + 0.5vw, 1.5rem))`;

/**
 * Phones with three points to a pixel, for `sizes` of what's much wider than they are: nobody sees more than two of them
 * there, and the films that come after have no more either.
 */
export const FINE_PHONES = '(max-width: 40rem) and (min-resolution: 2.5dppx)';

/**
 * The address of a film or its picture, which is another one after they change: browsers keep what they have for a year,
 * and reloading the page doesn't make them ask for films again. The server keeps the smaller pictures it makes, too.
 */
export const newest = (path: string) => `${path}?v=${process.env.PICTURES_VERSION}`;
