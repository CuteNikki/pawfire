/** Real sounds, for what's hard to make. Where they are from is in recordings/README.md. */
const fileOf = (name: string) => new URL(`./recordings/${name}.ogg`, import.meta.url).href;

/** Several of the same kind are numbered, from 1 on. */
export const recordings = (name: string, count = 1): readonly string[] =>
  count === 1 ? [fileOf(name)] : Array.from({ length: count }, (_, i) => fileOf(`${name}-${i + 1}`));

/** What there is too much of at both ends of those that go on, in seconds. */
export const PADDING = 0.1;
