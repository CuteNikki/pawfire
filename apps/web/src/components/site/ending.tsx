import { Button } from '@/components/ui/button';
import { GAME_URL } from '@/lib/site';

import { Arrives } from './arrives';
import { Clip } from './clip';
import { Hills } from './hills';

/** The water slowly gets lost in the color of the footer, along a soft curve. */
const Depths = () => (
  <svg
    viewBox='0 0 1440 200'
    preserveAspectRatio='none'
    aria-hidden
    className='absolute inset-x-0 -bottom-px h-[clamp(7.25rem,10.7vw,14rem)] w-full fill-card'
  >
    {/* In any other color space, dark colors get stripes */}
    <filter id='murky' x='-10%' y='-60%' width='120%' height='200%' colorInterpolationFilters='sRGB'>
      <feGaussianBlur stdDeviation='14 33' />
    </filter>
    <path filter='url(#murky)' d='M-120 107C90 73 330 135 610 110S1010 76 1210 106S1470 124 1560 93V500H-120Z' />
  </svg>
);

/** The day ends: a spot at the dock, under northern lights. */
export const Ending = () => (
  <section data-night className='relative grid bg-night text-center text-night-foreground'>
    <Clip
      // At its bottom the water stands against glass
      name='pier'
      // On phones it's as high as it has to be, with much of it cut off
      className='h-[clamp(34.5rem,51.4vw,67.5rem)] w-full object-cover object-bottom'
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
