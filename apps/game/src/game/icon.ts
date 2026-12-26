/** Lucide's icons, as in the interface, which what's drawn in the world isn't a part of. They are this wide and high. */
export const ICON_SIZE = 24;

export const drawIcon = (attributes: string, shapes: string) =>
  `<svg viewBox="0 0 ${ICON_SIZE} ${ICON_SIZE}" ${attributes} aria-hidden="true">${shapes}</svg>`;

/** One of lines, in the color of the text. */
export const drawLines = (shapes: string) =>
  drawIcon('fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"', shapes);
