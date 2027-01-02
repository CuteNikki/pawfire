import type { ReactNode } from 'react';

import { Arrives } from './arrives';

/** The heading of a part of a page that has several of them below each other. */
export const PartTitle = ({ title, children }: { title: string; children?: ReactNode }) => (
  <Arrives className='grid gap-4'>
    <h2 className='text-[1.75rem] leading-tight tracking-tight'>{title}</h2>
    {children && <p className='max-w-2xl text-muted-foreground'>{children}</p>}
  </Arrives>
);
