import { useLayoutEffect, useRef } from 'react';

/** Bubbles that are less than this apart in width end at about the same place, in pixels: as much as a round corner takes. */
const ALIKE = 20;

/** For each of some bubbles below one another, whether those above and below it reach as far as it does, or further. */
export const joinsOf = (widths: readonly number[]) =>
  widths.map((width, i) => {
    const reaches = (other: number | undefined) => other !== undefined && other > width - ALIKE;
    return { above: reaches(widths[i - 1]), below: reaches(widths[i + 1]) };
  });

/**
 * Marks the bubbles in an element with `data-joins-above` and `data-joins-below`, for the corners there to fit those of
 * their neighbors. It goes by how wide they are on the screen, as words wrap and names can be longer than what's said.
 */
export function useJoined(count: number) {
  const element = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    if (!element.current) return;
    const bubbles = [...element.current.children].filter((child) => child instanceof HTMLElement);
    // Told before anything is drawn, the first time as well
    const observer = new ResizeObserver(() => {
      const joins = joinsOf(bubbles.map(({ offsetWidth }) => offsetWidth));
      bubbles.forEach((bubble, i) => {
        bubble.toggleAttribute('data-joins-above', joins[i]?.above);
        bubble.toggleAttribute('data-joins-below', joins[i]?.below);
      });
    });
    for (const bubble of bubbles) observer.observe(bubble);
    return () => observer.disconnect();
  }, [count]);
  return element;
}
