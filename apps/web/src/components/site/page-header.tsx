import type { ReactNode } from 'react';

import { Hills } from './hills';
import { Scene } from './scene';
import { SceneFilm } from './scene-film';

// The films for phones are cut to this as well: film.ts
const FILLS = 'absolute inset-0 size-full object-cover object-[71%_60%]';

/** How a page begins: its title in the sky above the camp, with someone from the game beside it. */
export const PageHeader = ({ title, picture, children }: { title: string; picture: string; children: ReactNode }) => (
  <header data-sky className='relative h-[clamp(27rem,38vw,44rem)] overflow-clip bg-(--sky-behind) text-sky'>
    <Scene name={`page-${picture}`} alt='' sizes='max(100vw, 65rem)' fetchPriority='high' className={FILLS} />
    <SceneFilm name={`page-${picture}`} hasNarrow className={FILLS} />
    <div className='greets relative shell grid gap-3 pt-[calc(var(--header)+clamp(2rem,3.4vw,3.5rem))]'>
      <h1 className='text-page leading-[1.05] tracking-tight'>{title}</h1>
      <p className='max-w-lg text-[1.1875rem] leading-normal font-semibold text-balance glows'>{children}</p>
    </div>
    <Hills className='h-[clamp(2rem,4.5vw,4rem)]' />
  </header>
);
