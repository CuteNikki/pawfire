'use client';

import { cn } from 'cn';
import { useEffect, useRef, useState, type CSSProperties, type HTMLAttributes, type ReactNode } from 'react';

interface Props extends HTMLAttributes<HTMLElement> {
  as?: 'div' | 'section' | 'article' | 'nav' | 'ul' | 'li';
  children: ReactNode;
  /** Those with a higher one come a little later. */
  turn?: number;
}

/** Above the screen counts as on it: nothing comes in from below for whoever scrolls back up. */
const SEEN = '1000000px 0px -12% 0px';

/**
 * A part of the page that comes in from below once it's scrolled to, and then stays. It's the same on every page: a title with its text comes
 * first, then what belongs to it, and cards come one after the other.
 */
export function Arrives({ as: Tag = 'div', turn = 0, className, children, ...props }: Props) {
  const [there, setThere] = useState(false);
  const element = useRef<HTMLElement>(null);

  useEffect(() => {
    if (!element.current) return;
    const observer = new IntersectionObserver(
      ([entry]) => {
        if (!entry?.isIntersecting) return;
        setThere(true);
        observer.disconnect();
      },
      { rootMargin: SEEN },
    );
    observer.observe(element.current);
    return () => observer.disconnect();
  }, []);

  return (
    <Tag
      {...props}
      ref={(now: HTMLElement | null) => {
        element.current = now;
      }}
      data-there={there || undefined}
      className={cn('arrives', className)}
      style={{ '--turn': turn } as CSSProperties}
    >
      {children}
    </Tag>
  );
}
