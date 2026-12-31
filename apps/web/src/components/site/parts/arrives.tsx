'use client';

import { cn } from 'cn';
import { useEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react';

interface Props {
  as?: 'div' | 'ul' | 'li' | 'article';
  className?: string;
  children: ReactNode;
  /** Those with a higher one come a little later. */
  turn?: number;
}

/** A part of the page that comes in from below once it's scrolled to, and then stays. */
export function Arrives({ as: Tag = 'div', turn = 0, className, children }: Props) {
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
      { rootMargin: '0px 0px -12% 0px' },
    );
    observer.observe(element.current);
    return () => observer.disconnect();
  }, []);

  return (
    <Tag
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
