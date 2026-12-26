import { useLayoutEffect, useRef } from 'react';

/** How far to the right the text in an element goes. */
function endOfText(element: HTMLElement) {
  const texts = document.createTreeWalker(element, NodeFilter.SHOW_TEXT);
  const range = document.createRange();
  let end = -Infinity;
  while (texts.nextNode()) {
    range.selectNodeContents(texts.currentNode);
    end = Math.max(end, range.getBoundingClientRect().right);
  }
  return end;
}

/**
 * Makes an element only as wide as its longest line, for text of several lines that are about as long as each other. By
 * itself, it would stay as wide as it can be, with a gap next to them.
 */
export function useSnug<T extends HTMLElement>() {
  const element = useRef<T>(null);
  useLayoutEffect(() => {
    const { current } = element;
    const around = current?.parentElement;
    if (!current || !around) return;
    // Told before anything is drawn, the first time as well
    const observer = new ResizeObserver(() => {
      current.style.width = '';
      const { right, width } = current.getBoundingClientRect();
      const { paddingRight, borderRightWidth } = getComputedStyle(current);
      const gap = right - parseFloat(paddingRight) - parseFloat(borderRightWidth) - endOfText(current);
      // Not if it's hidden, and has no text anywhere. A whole pixel is left, as less room could break the lines again.
      if (width > 0 && gap > 1) current.style.width = `${Math.ceil(width - gap)}px`;
    });
    observer.observe(around);
    return () => observer.disconnect();
  }, []);
  return element;
}
