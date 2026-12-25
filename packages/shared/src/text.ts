// Control characters, and the marks that turn text around or can't be seen
const INVISIBLE = /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/gu;

/** One line of plain text, cut to `length` characters. An emoji's joiner is kept, so families stay together. */
export function cleanText(text: string, length: number) {
  const plain = text
    .replace(INVISIBLE, (mark) => (mark === '\u200d' ? mark : ' '))
    .replace(/\s+/g, ' ')
    .trim();
  return [...plain].slice(0, length).join('').trim();
}
