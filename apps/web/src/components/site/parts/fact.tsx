import { cn } from 'cn';
import type { ReactNode } from 'react';

import type { Icon as Name } from '@/content/facts';

import { Arrives } from './arrives';
import { Icon } from './icon';

/** Something short to know, with an icon beside it. */
export const Fact = ({
  icon,
  title,
  turn,
  children,
}: {
  icon?: Name;
  title: string;
  turn: number;
  children: ReactNode;
}) => (
  <Arrives
    as='li'
    turn={turn}
    className={cn(
      'grid content-start gap-x-3.5 rounded-xl border bg-card p-5 last:odd:sm:col-span-full',
      icon && 'grid-cols-[auto_1fr]',
    )}
  >
    {icon && <Icon name={icon} className='row-span-2 mt-0.5 size-5.5' />}
    <b className='font-display text-lg leading-snug font-semibold'>{title}</b>
    <span className='mt-0.5 text-base leading-normal text-muted-foreground'>{children}</span>
  </Arrives>
);
