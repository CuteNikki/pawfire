import type { ReactNode } from 'react';

import { rems } from '@/lib/pictures';

import { Moving, type Who } from './moving';

/** How a page begins: its title in the sky above a meadow, where someone stands. */
export const PageHeader = ({ title, host, children }: { title: string; host: Who; children: ReactNode }) => (
  <header className='relative overflow-clip bg-linear-to-b from-sky-from to-sky-to to-85% [--meadow:clamp(7rem,12vw,11rem)]'>
    <svg
      viewBox='0 0 1440 200'
      preserveAspectRatio='none'
      aria-hidden
      className='absolute inset-x-0 -bottom-px h-(--meadow) w-full'
    >
      <path fill='var(--meadow-far)' d='M0 74c240-66 470-58 740-14s470 36 700-38v178H0Z' />
      <path fill='var(--meadow-near)' d='M0 128c300-52 560-50 820-20s430 16 620-22v114H0Z' />
      <path fill='var(--background)' d='M0 182c260-34 500-28 760-8s470 14 680-14v40H0Z' />
    </svg>
    <div className='greets relative shell grid gap-x-10 pt-12 md:grid-cols-[1fr_auto] md:pt-14'>
      <div className='grid content-start gap-4 md:pb-(--meadow)'>
        <h1 className='text-page leading-[1.05] tracking-tight'>{title}</h1>
        <p className='max-w-136 text-[1.1875rem] leading-relaxed text-pretty'>{children}</p>
      </div>
      <div className='relative mr-2 mb-7 w-36 self-end justify-self-end md:mr-10 md:mb-8 md:w-60'>
        <Moving {...host} sizes={rems(15)} />
      </div>
    </div>
  </header>
);
