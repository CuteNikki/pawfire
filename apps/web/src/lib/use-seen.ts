import { useEffect, useState, type RefObject } from 'react';

/** Whether an element is on the screen, or undefined until that's known. */
export function useSeen(element: RefObject<Element | null>, margin = '0px') {
  const [seen, setSeen] = useState<boolean>();
  useEffect(() => {
    if (!element.current) return;
    const observer = new IntersectionObserver(([entry]) => setSeen(entry?.isIntersecting), { rootMargin: margin });
    observer.observe(element.current);
    return () => observer.disconnect();
  }, [element, margin]);
  return seen;
}
