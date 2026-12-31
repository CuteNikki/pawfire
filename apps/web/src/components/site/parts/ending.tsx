import { cn } from 'cn';

import { Button } from '@/components/ui/button';
import { FINE_PHONES } from '@/lib/pictures';
import { GAME_URL } from '@/lib/site';

import { Clip } from '../media/clip';
import { Arrives } from './arrives';
import { Hills } from './hills';

/** The edge of a wave, twice next to each other, for it to go on and on. */
const EDGE = [0, 1440]
  .map(
    (x) =>
      `C${x + 120} 6 ${x + 240} 4 ${x + 360} 18S${x + 600} 35 ${x + 760} 25S${x + 980} 7 ${x + 1120} 14S${x + 1320} 34 ${x + 1440} 20`,
  )
  .join('');

/** Where the footer begins: the water stands against it as if against glass. */
const Waterline = () => (
  <div aria-hidden className='absolute inset-x-0 -bottom-px h-[clamp(1.5rem,2.6vw,3rem)]'>
    {[
      'bottom-[22%] opacity-45 motion-safe:animate-[drift_34s_linear_infinite_reverse]',
      'bottom-0 motion-safe:animate-[drift_26s_linear_infinite]',
    ].map((className) => (
      <svg
        key={className}
        viewBox='0 0 2880 44'
        preserveAspectRatio='none'
        className={cn('absolute left-0 h-full w-[max(200%,120rem)] fill-card', className)}
      >
        <path d={`M0 20${EDGE}V80H0Z`} />
      </svg>
    ))}
  </div>
);

/** The day ends: a spot at the dock, under northern lights. */
export const Ending = () => (
  <section data-night className='relative grid overflow-clip bg-night text-center text-night-foreground'>
    <Clip
      name='pier'
      sizes={`${FINE_PHONES} 40rem, max(100vw, 70rem)`}
      // On phones it's as high as it has to be, with much of it cut off
      className='h-[clamp(29rem,41.8vw,55rem)] w-full object-cover object-bottom'
    />
    {/* A bit of night behind the words */}
    <div className='absolute inset-x-0 top-0 h-1/2 bg-linear-to-b from-night-deep/75 from-30% to-transparent' />
    <Hills className='-top-px bottom-auto h-(--hills) -scale-y-100' />
    <Waterline />
    {/* In the middle between the edge of the hills and the ears, which are at the same spot of the film at every size */}
    <Arrives className='absolute inset-x-0 top-[calc(var(--hills)*0.6)] bottom-[max(52%,21.7vw)] shell grid content-center justify-items-center gap-5'>
      <h2 className='text-title leading-[1.1] tracking-tight'>There&apos;s a spot left for you.</h2>
      <Button asChild>
        <a href={GAME_URL}>Play now</a>
      </Button>
    </Arrives>
  </section>
);
