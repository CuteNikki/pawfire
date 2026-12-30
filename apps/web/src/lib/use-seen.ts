import { useEffect, useState, type RefObject } from 'react';

/** For what only goes on in the middle of the screen: several films at once are too much work, and too much to look at. */
export const MIDDLE = '-35% 0px';

/** Whether an element is on the screen, or undefined until that's known. */
export function useSeen(element: RefObject<Element | null>, margin = '0px') {
  const [seen, setSeen] = useState<boolean>();
  useEffect(() => {
    if (!element.current) return;
    const observer = new IntersectionObserver(([entry]) => setSeen(entry?.isIntersecting), { rootMargin: margin });
    observer.observe(element.current);
    return () => {
      observer.disconnect();
      // Pages someone has left stay around, hidden
      setSeen(undefined);
    };
  }, [element, margin]);
  return seen;
}
