import { useEffect, type RefObject } from 'react';

import type { Session } from '@/session';

/** From this share of the screen's width on, a menu is at the bottom instead of next to the cat. */
const FULL_WIDTH = 0.6;

/**
 * Has the cat stand in the space that a menu leaves free, next to it or above. `title` is something at the top of the
 * screen that it stays below, while that is shown.
 */
export function useMenuSpace(
  menu: RefObject<HTMLElement | null>,
  session: Session | null,
  title?: RefObject<HTMLElement | null>,
) {
  useEffect(() => {
    const element = menu.current;
    if (!element || !session) return;
    const measure = () => {
      // Where it is once it has popped up, rather than on the way there
      const { offsetLeft: left, offsetTop: top, offsetWidth: width } = element;
      const beside = width < window.innerWidth * FULL_WIDTH;
      const above = title?.current ? title.current.offsetTop + title.current.offsetHeight : 0;
      if (beside) session.setMenuSize(left + width, 0, 0);
      else session.setMenuSize(0, window.innerHeight - top, above);
    };
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    observer.observe(document.body);
    return () => observer.disconnect();
  }, [menu, session, title]);
}
