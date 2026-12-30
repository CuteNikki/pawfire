import type { ReactNode } from 'react';

import { Hills } from './hills';
import { Scene } from './scene';

/** How a page begins: its title in the sky above the camp, with someone from the game beside it. */
export const PageHeader = ({ title, picture, children }: { title: string; picture: string; children: ReactNode }) => (
  <header data-sky className='relative h-[clamp(27rem,38vw,44rem)] overflow-clip bg-(--sky-behind) text-sky'>
    <Scene
      name={picture}
      alt=''
      sizes='max(100vw, 65rem)'
      fetchPriority='high'
      className='absolute inset-0 size-full object-[71%_60%]'
    />
    <div className='greets relative shell grid gap-3 pt-[calc(var(--header)+clamp(2rem,3.4vw,3.5rem))]'>
      <h1 className='text-page leading-[1.05] tracking-tight'>{title}</h1>
      <p className='max-w-lg text-[1.1875rem] leading-normal font-semibold text-balance'>{children}</p>
    </div>
    <Hills className='h-[clamp(2rem,4.5vw,4rem)]' />
  </header>
);
