import { Button } from '@/components/ui/button';
import { GAME_URL } from '@/lib/site';

import { Arrives } from './arrives';
import { Clip } from './clip';
import { Hills } from './hills';

/** The layers in which the water gets lost: how far below the first one each lies, and how much of it is seen. */
const DEPTHS = [
  [0, 0.3],
  [9, 0.4],
  [18, 0.6],
  [27, 1],
] as const;

/** The water gets lost in the color of the footer, along a soft curve. */
const Depths = () => (
  <svg
    viewBox='0 0 1440 140'
    preserveAspectRatio='none'
    aria-hidden
    className='absolute inset-x-0 -bottom-px h-[clamp(5rem,8.5vw,11rem)] w-full fill-card'
  >
    <filter id='murky' x='-10%' y='-40%' width='120%' height='180%'>
      <feGaussianBlur stdDeviation='12 7' />
    </filter>
    <g filter='url(#murky)'>
      {DEPTHS.map(([down, opacity]) => (
        <path
          key={down}
          opacity={opacity}
          d={`M-120 ${70 + down}C90 ${36 + down} 330 ${100 + down} 610 ${74 + down}S1010 ${40 + down} 1210 ${70 + down}S1470 ${88 + down} 1560 ${56 + down}V280H-120Z`}
        />
      ))}
    </g>
  </svg>
);

/** The day ends: a spot at the dock, under northern lights. */
export const Ending = () => (
  <section data-night className='relative grid bg-night text-center text-night-foreground'>
    <Clip
      // At its bottom the water stands against glass
      name='pier'
      // On phones it's as high as it has to be, with much of it cut off
      className='h-[clamp(33rem,48.7vw,64rem)] w-full object-cover object-bottom'
    />
    {/* A bit of night behind the words */}
    <div className='absolute inset-x-0 top-0 h-1/2 bg-linear-to-b from-night-deep/75 from-30% to-transparent' />
    <Hills className='-top-px bottom-auto h-(--hills) -scale-y-100' />
    <Depths />
    <Arrives className='absolute inset-x-0 top-[calc(var(--hills)+1.5vw)] shell grid justify-items-center gap-5'>
      <h2 className='text-title leading-[1.1] tracking-tight'>There&apos;s a spot left for you.</h2>
      <Button asChild>
        <a href={GAME_URL}>Play now</a>
      </Button>
    </Arrives>
  </section>
);
