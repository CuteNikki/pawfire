import { cn } from 'cn';
import type { ReactNode } from 'react';

import { FINE_PHONES } from '@/lib/pictures';

import { Scene } from '../media/scene';
import { SceneFilm } from '../media/scene-film';
import { Hills } from './hills';

// The films for phones are cut to this as well: film.ts
const FILLS = 'absolute inset-0 size-full object-cover object-[71%_75%]';

// As much closer as it takes for the first 5 % of the picture to be past the left edge
const CLOSER = 'min-[60rem]:origin-[100%_75%] min-[60rem]:scale-106';

interface Props {
  title: string;
  picture: string;
  /** Leaves out what's at the left edge of the picture, where the words are on wide screens. */
  isCloser?: boolean;
  children: ReactNode;
}

/** How a page begins: its title in the sky above the camp, with someone from the game beside it. */
export const PageHeader = ({ title, picture, isCloser, children }: Props) => (
  <header data-sky className='relative h-[clamp(33rem,46vw,48rem)] overflow-clip bg-(--sky-behind) text-sky'>
    <Scene
      name={`page-${picture}`}
      alt=''
      sizes={`${FINE_PHONES} 40rem, max(100vw, 65rem)`}
      fetchPriority='high'
      className={cn(FILLS, isCloser && CLOSER)}
    />
    <SceneFilm name={`page-${picture}`} hasNarrow className={cn(FILLS, isCloser && CLOSER)} />
    <div className='greets relative shell grid gap-3 pt-[calc(var(--header)+clamp(2rem,3.4vw,3.5rem))]'>
      <h1 className='text-page leading-[1.05] tracking-tight'>{title}</h1>
      <p className='max-w-lg text-[1.1875rem] leading-normal font-bold text-balance'>{children}</p>
    </div>
    <Hills className='h-[clamp(2rem,4.5vw,4rem)]' />
  </header>
);
