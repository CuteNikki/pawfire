import { cn } from 'cn';
import type { ReactNode } from 'react';

import { Arrives } from '../parts/arrives';

/** What a film in a card looks like. */
export const PICTURE = 'aspect-4/3 w-full object-cover md:aspect-auto md:h-88';
/** How much of a row a card takes, out of 12 columns. */
const WIDTHS = { narrow: 'lg:col-span-5', wide: 'lg:col-span-7', full: 'lg:col-span-12' };

/** A film with a title and a few words, next to others. */
export function Card({
  title,
  about,
  width = 'narrow',
  turn,
  children,
}: {
  title: string;
  about: string;
  width?: keyof typeof WIDTHS;
  turn: number;
  children: ReactNode;
}) {
  return (
    <Arrives
      as='article'
      turn={turn}
      className={cn('flex flex-col overflow-hidden rounded-xl border bg-card', WIDTHS[width])}
    >
      <h3 className='px-5.5 pt-5.5 text-[1.4rem] leading-tight md:px-7 md:pt-7'>{title}</h3>
      <p className='px-5.5 pt-1.5 pb-5 text-muted-foreground md:px-7 md:pt-2 md:pb-6'>{about}</p>
      <div className='mt-auto'>{children}</div>
    </Arrives>
  );
}
