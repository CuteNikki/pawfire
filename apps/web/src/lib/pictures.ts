/** What a length in `rem` is on a page, for `sizes`: those don't know that everything grows on large screens. */
export const rems = (count: number) => `calc(${count} * clamp(1rem, 0.55rem + 0.5vw, 1.5rem))`;
