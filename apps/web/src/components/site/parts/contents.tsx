'use client';

import { useEffect, useState, type ReactNode } from 'react';

import { Arrives } from './arrives';

export interface Part {
  id: string;
  title: string;
}

/** The part someone reads, which is the last one that has come past the upper third of the screen. */
function useReading(parts: Part[]) {
  const [reading, setReading] = useState<string>();
  useEffect(() => {
    const observer = new IntersectionObserver(
      () => {
        const past = parts.filter(({ id }) => {
          const top = document.getElementById(id)?.getBoundingClientRect().top;
          return top !== undefined && top < innerHeight / 3;
        });
        setReading(past.at(-1)?.id);
      },
      { rootMargin: '0px 0px -66% 0px', threshold: [0, 1] },
    );
    for (const { id } of parts) {
      const part = document.getElementById(id);
      if (part) observer.observe(part);
    }
    return () => observer.disconnect();
  }, [parts]);
  return reading ?? parts[0]?.id;
}

/** A long page, with its parts listed beside it, or above it where it's narrow. */
export function WithContents({ parts, children }: { parts: Part[]; children: ReactNode }) {
  const reading = useReading(parts);
  return (
    <div className='shell grid grid-cols-1 gap-x-16 gap-y-10 pt-10 pb-24 lg:grid-cols-[13rem_1fr] lg:pt-14'>
      <Arrives as='nav' aria-label='On this page' className='print:hidden'>
        <ul className='flex flex-wrap gap-2 lg:sticky lg:top-[calc(var(--header)+3rem)] lg:grid lg:gap-0.5'>
          {parts.map(({ id, title }) => (
            <li key={id}>
              <a
                href={`#${id}`}
                aria-current={reading === id || undefined}
                className='block rounded-lg px-3.5 py-2 text-base leading-snug font-bold text-muted-foreground transition-colors duration-200 ease-out hover:text-foreground max-lg:bg-accent lg:-ml-3.5 lg:aria-[current]:bg-accent lg:aria-[current]:text-foreground'
              >
                {title}
              </a>
            </li>
          ))}
        </ul>
      </Arrives>
      <div className='min-w-0'>{children}</div>
    </div>
  );
}
